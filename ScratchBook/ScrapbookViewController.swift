//
//  ScrapbookViewController.swift
//  ScratchBook
//
//  Created by Jason Tran on 4/3/26.
//

import UIKit
import FirebaseCore
import FirebaseFirestore
import FirebaseAuth // Required to get the current user's ID

// Loading images from a URL in iOS can freeze the app if not done carefully.
// extension to allow UIImages to securely load from Firebase Storage URLs in the background:
extension UIImageView {
    func load(url: URL) {
        DispatchQueue.global().async { [weak self] in
            if let data = try? Data(contentsOf: url) {
                if let image = UIImage(data: data) {
                    DispatchQueue.main.async {
                        self?.image = image
                    }
                }
            }
        }
    }
}

class ScrapbookViewController: UIViewController, UICollectionViewDataSource, UICollectionViewDelegate {
    
    @IBOutlet weak var collectionView: UICollectionView!
    
    var entries: [ScrapbookEntry] = []
    let db = Firestore.firestore()
    
    

    override func viewDidLoad() {
        super.viewDidLoad()
        collectionView.dataSource = self
        collectionView.delegate = self

        // Do any additional setup after loading the view.
        setupCollectionLayout()
        fetchScrapbookEntries()
    }
    
    // Grace Choi did this, I just moved it to a new helper method
    // sets up collection layout
    func setupCollectionLayout() {
        let layout = UICollectionViewFlowLayout()
        
        // GC: Define padding
        let leftAndRightPadding: CGFloat = 40 // GC: 20 on each side
        let gapBetweenCards: CGFloat = 15
        
        // GC: Subtract the padding from the total screen width
        let totalAvailableWidth = UIScreen.main.bounds.width - leftAndRightPadding - gapBetweenCards
        
        // GC: Divide by 2 to get the card size
        let cardSize = totalAvailableWidth / 2
        
        // GC: Apply the new layout
        layout.itemSize = CGSize(width: cardSize, height: cardSize)
        layout.minimumInteritemSpacing = gapBetweenCards
        layout.minimumLineSpacing = gapBetweenCards
        layout.sectionInset = UIEdgeInsets(top: 20, left: 20, bottom: 20, right: 20)
        
        collectionView.collectionViewLayout = layout
    }
    
    func fetchScrapbookEntries() {
            // Ensure someone is logged in
            guard let currentUserId = Auth.auth().currentUser?.uid else { return }
            
            // Query the database for ONLY this user's entries, ordered by newest first
            db.collection("Scrapbook_Entries")
              .whereField("user_id", isEqualTo: currentUserId)
              // .order(by: "timestamp", descending: false) // unnecessary, just makes querying slower
              .getDocuments { (querySnapshot, error) in
                  
                if let error = error {
                    print("Error getting scrapbook entries: \(error.localizedDescription)")
                    return
                }
                
                self.entries = []
                  
                // Get the total number of items we are about to process
                let totalItems = querySnapshot!.documents.count
                
                for document in querySnapshot!.documents {
                    let data = document.data()
                    
                    let activityId = data["activity_id"] as? String ?? ""
                    let photoUrl = data["photo_url"] as? String ?? ""
                    let caption = data["caption"] as? String ?? ""
                    let rating = data["rating"] as? Int ?? 0
                    
                    // Firestore stores dates as Timestamps, so we convert it to a Swift Date
                    let timestamp = (data["timestamp"] as? Timestamp)?.dateValue() ?? Date()
                    
                    var entry = ScrapbookEntry(documentID: document.documentID, userId: currentUserId, activityId: activityId, photoUrl: photoUrl, caption: caption, rating: rating, timestamp: timestamp)
                    
                    // Fetch the actual Activity Name using the activityId
                    self.fetchActivityTitle(for: entry, totalExpected: totalItems)
                    print(entry)
                }
            }
        }
    
    // Helper function to get the activity name so we can pass it to the Detail screen
    func fetchActivityTitle(for entry: ScrapbookEntry, totalExpected: Int) {
        
        // Make a local, mutable copy of the entry
        var updatedEntry = entry
        
        db.collection("Activities").document(updatedEntry.activityId).getDocument { (doc, err) in
            if let data = doc?.data(), let title = data["title"] as? String {
                updatedEntry.activityTitle = title
            }
            self.entries.append(updatedEntry)
            
            // Reload collection view on the main thread
            // Only reload the grid when the array is fully populated!
            if self.entries.count == totalExpected {
                DispatchQueue.main.async {
                    self.collectionView.reloadData()
                }
            }
        }
    }
    
    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        return entries.count
    }
    
    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        let cell = collectionView.dequeueReusableCell(withReuseIdentifier: "ScrapbookCell", for: indexPath) as! ScrapbookCell
                
                let entry = entries[indexPath.item]
        
                // Wipes out any old image before requesting the new one
                // This stops images from teleporting into the wrong boxes.
                cell.imageView.image = UIImage(systemName: "photo")
                cell.imageView.tintColor = .lightGray
                
                // Use the helper extension we made to load the image!
                if let url = URL(string: entry.photoUrl) {
                    cell.imageView.load(url: url)
                }
                
                cell.layer.cornerRadius = 10
                cell.clipsToBounds = true // Ensures the image respects the rounded corners
                
                return cell
    }
    
    // Passing the specific entry to the detail view controller
    override func prepare(for segue: UIStoryboardSegue, sender: Any?) {
        if segue.identifier == "showSpecificEntry",
           let dest = segue.destination as? SpecificScrapbookEntryViewController,
           let cell = sender as? UICollectionViewCell,
           let indexPath = collectionView.indexPath(for: cell) {
            dest.entry = entries[indexPath.item]
        }
    }

}
