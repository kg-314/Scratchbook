//
//  ActivityListViewController.swift
//  ScratchBook
//
//  Created by Grace Choi on 3/9/26.
//

import UIKit
import FirebaseCore
import FirebaseFirestore
import FirebaseAuth

class ActivityListViewController: UIViewController, UICollectionViewDataSource, UICollectionViewDelegate {

    @IBOutlet weak var collectionView: UICollectionView!
    @IBOutlet weak var categoryButton: UIButton!
    @IBOutlet weak var costButton: UIButton!
    @IBOutlet weak var timeButton: UIButton!
    
    // Arrays to hold the data
    var allData: [Activity] = []
    var filteredData: [Activity] = []
    // Add a dictionary at the top of your class to store the completed entries
    var completedEntriesDict: [String: ScrapbookEntry] = [:]
    
    // Variables to hold the current selected filters
    var selectedCategory: String? = nil
    var selectedCost: String? = nil
    var selectedTime: String? = nil

    // Initialize Firestore
    let db = Firestore.firestore()

    override func viewDidLoad() {
        super.viewDidLoad()
        filteredData = allData
        collectionView.dataSource = self
        collectionView.delegate = self
        
        setupCollectionLayout()
        setupDropdownMenus()
        fetchActivitiesFromFirestore()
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
    
    // Jason: Menu Setup
    func setupDropdownMenus() {
        // Category Menu
        let categoryOptions = ["All", "Solo", "Date Night", "With Friends"]
        let categoryActions = categoryOptions.map { option in
            UIAction(title: option) { [weak self] action in
                self?.selectedCategory = (action.title == "All") ? nil : action.title
                self?.categoryButton.setTitle(action.title == "All" ? "Category" : action.title, for: .normal)
                self?.applyFilters()
            }
        }
        categoryButton.menu = UIMenu(title: "Select Category", children: categoryActions)
        categoryButton.showsMenuAsPrimaryAction = true
        
        // Cost Menu
        let costOptions = ["All", "$", "$$", "$$$"]
        let costActions = costOptions.map { option in
            UIAction(title: option) { [weak self] action in
                self?.selectedCost = (action.title == "All") ? nil : action.title
                self?.costButton.setTitle(action.title == "All" ? "Cost" : action.title, for: .normal)
                self?.applyFilters()
            }
        }
        costButton.menu = UIMenu(title: "Select Cost", children: costActions)
        costButton.showsMenuAsPrimaryAction = true
        
        // Time Menu
        let timeOptions = ["All", "ANY", "Daytime", "Night"]
        let timeActions = timeOptions.map { option in
            UIAction(title: option) { [weak self] action in
                self?.selectedTime = (action.title == "All") ? nil : action.title
                self?.timeButton.setTitle(action.title == "All" ? "Time" : action.title, for: .normal)
                self?.applyFilters()
            }
        }
        timeButton.menu = UIMenu(title: "Select Time", children: timeActions)
        timeButton.showsMenuAsPrimaryAction = true
    }

    // Jason: Firestore Fetching
    func fetchActivitiesFromFirestore() {
        guard let currentUserId = Auth.auth().currentUser?.uid else { return }
        // Now Fetches the user's Scrapbook Entries FIRST
        db.collection("Scrapbook_Entries")
            .whereField("user_id", isEqualTo: currentUserId)
            .getDocuments { (scrapbookSnapshot, error) in
                
                self.completedEntriesDict.removeAll()
                
                // If they have completed items, save them in the dictionary using the activity_id as the key
                if let docs = scrapbookSnapshot?.documents {
                    for doc in docs {
                        let data = doc.data()
                        let activityId = data["activity_id"] as? String ?? ""
                        
                        let entry = ScrapbookEntry(
                            documentID: doc.documentID,
                            userId: currentUserId,
                            activityId: activityId,
                            photoUrl: data["photo_url"] as? String ?? "",
                            caption: data["caption"] as? String ?? "",
                            rating: data["rating"] as? Int ?? 0,
                            timestamp: (data["timestamp"] as? Timestamp)?.dateValue() ?? Date()
                        )
                        self.completedEntriesDict[activityId] = entry
                    }
                }
                
                // Now we can fetch the global Activities
                self.db.collection("Activities").getDocuments { (querySnapshot, error) in
                    if let error = error {
                        print("Error getting documents: \(error.localizedDescription)")
                        return
                    }
                    
                    self.allData = []
                    
                    for document in querySnapshot!.documents {
                        let data = document.data()
                        let activityId = document.documentID
                        
                        // Check if this activity ID exists in our completed dictionary
                        let isCompleted = self.completedEntriesDict.keys.contains(activityId)
                        let matchingScrapbookEntry = self.completedEntriesDict[activityId]
                        
                        let activity = Activity(
                            id: activityId,
                            title: data["title"] as? String ?? "",
                            prepHint: data["prep_hint"] as? String ?? "",
                            category: data["category"] as? String ?? "",
                            costLimit: data["cost_limit"] as? String ?? "",
                            timeToDo: data["time_to_do"] as? String ?? "",
                            expectedTimeToComplete: data["expected_time_to_complete"] as? String ?? "",
                            tags: data["tags"] as? [String] ?? [],
                            fullActivity: data["full_activity"] as? String ?? "",
                            isCompleted: isCompleted,            // Assign completion status
                            scrapbookEntry: matchingScrapbookEntry // Attach the entry data
                        )
                        
                        self.allData.append(activity)
                    }
                    
                    self.applyFilters()
                }
        }
    }
    
    // Jason: Filtering Logic
    func applyFilters() {
        var currentData = allData
        
        if let category = selectedCategory {
            currentData = currentData.filter { $0.category == category }
        }
        
        if let cost = selectedCost {
            currentData = currentData.filter { $0.costLimit == cost }
        }
        
        if let time = selectedTime {
            // If they select a specific time, still include activities labeled "ANY"
            currentData = currentData.filter { $0.timeToDo == time || $0.timeToDo == "ANY" }
        }
        
        filteredData = currentData
        collectionView.reloadData()
    }

    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        return filteredData.count
    }

    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        let cell = collectionView.dequeueReusableCell(withReuseIdentifier: "ActivityCell", for: indexPath) as! ActivityCell
        
        // GC: Get the data for the specific card at this position
        let activity = filteredData[indexPath.item]
        cell.hintLabel.text = "Hint: " + activity.prepHint
        cell.hintLabel.textColor = .white
        cell.layer.cornerRadius = 10
        
        // Change color based on completion status
        if activity.isCompleted {
            cell.backgroundColor = .systemGray
        } else {
            cell.backgroundColor = UIColor(named: "BrandBlue")
        }
        
        return cell
    }

    override func prepare(for segue: UIStoryboardSegue, sender: Any?) {
        if segue.identifier == "showDetail", let dest = segue.destination as? DetailViewController, let cell = sender as? UICollectionViewCell, let indexPath = collectionView.indexPath(for: cell) {
            let act = filteredData[indexPath.item]
            dest.activity = act
        }
    }
    
    // Kevin: Debugging (ensuring VC is destroyed).
    deinit {
        print("\(type(of: self)) was successfully destroyed")
    }
}
