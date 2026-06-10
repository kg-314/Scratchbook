//
//  HomeViewController.swift
//  ScratchBook
//
//  Created by Grace Choi on 3/9/26.
//

import UIKit
import FirebaseAuth
import FirebaseFirestore

class HomeViewController: UIViewController {

    // Kevin: need access to the "activity list" button to change text.
    @IBOutlet weak var activityListButton: LiquidGlassButton!
    var activeActivity: Activity?
    
    // Kevin: For custom photo and title.
    @IBOutlet weak var profileOverlayImageView: UIImageView!
    @IBOutlet weak var titleLabel: UILabel!
    
    override func viewDidLoad() {
        super.viewDidLoad()

        // Kevin: Style the profile overlay as a circle (so it fits nicely where the smiley is)
        profileOverlayImageView.layer.cornerRadius = profileOverlayImageView.frame.size.width / 2
        profileOverlayImageView.clipsToBounds = true
        profileOverlayImageView.contentMode = .scaleAspectFill
        
        // Start hidden — only show if user has a profile pic
        profileOverlayImageView.isHidden = true
    }
    
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)

        titleLabel.text = ""
        
        //NM: using firebase to handle current user state
        guard let uid = Auth.auth().currentUser?.uid else { return }
        let db = Firestore.firestore()
        
        db.collection("users").document(uid).addSnapshotListener { snapshot, error in
            guard let data = snapshot?.data() else { return }
            
            let isActive = data["hasActiveActivity"] as? Bool ?? false
            
            DispatchQueue.main.async {
                let buttonTitle = isActive ? "Current Activity" : "Activity List"
                self.activityListButton.setTitle(buttonTitle, for: .normal)
            }
        }
        
        // Kevin: Load profile info (name + picture)
        loadUserProfile()
    }
    
    // Kevin: Fetch most recent profile from Profiles collection
    func loadUserProfile() {
        guard let userId = Auth.auth().currentUser?.uid else {
            applyDefaultProfile()
            return
        }
        
        let db = Firestore.firestore()
        db.collection("Profiles")
            .whereField("user_id", isEqualTo: userId)
            .order(by: "timestamp", descending: true)
            .limit(to: 1)
            .getDocuments { [weak self] (snapshot, error) in
                guard let self = self else { return }
                
                if let error = error {
                    print("Error fetching profile: \(error.localizedDescription)")
                    self.applyDefaultProfile()
                    return
                }
                
                // No profile document found — use defaults
                guard let document = snapshot?.documents.first else {
                    self.applyDefaultProfile()
                    return
                }
                
                let data = document.data()
                
                // Scrapbook name — use "(Name)'s Scratch Book" if set, otherwise default
                if let name = data["scrapbook_name"] as? String, !name.isEmpty {
                    DispatchQueue.main.async {
                        self.setTitleText("\(name)'s Scratch Book")
                    }
                } else {
                    DispatchQueue.main.async {
                        self.setTitleText("Scratch Book")
                    }
                }
                
                // Profile photo — overlay it on the logo if set, otherwise hide overlay
                if let photoUrlString = data["profile_photo_url"] as? String,
                   let photoUrl = URL(string: photoUrlString) {
                    self.loadProfileImage(from: photoUrl)
                } else {
                    DispatchQueue.main.async {
                        self.profileOverlayImageView.isHidden = true
                    }
                }
            }
    }
    
    // Default state: logo with smiley visible, plain title
    func applyDefaultProfile() {
        DispatchQueue.main.async {
            self.setTitleText("Scratch Book")
            self.profileOverlayImageView.isHidden = true
        }
    }
    
    // Kevin: Set the title font size based on character count for long names.
    func setTitleText(_ text: String) {
        titleLabel.text = text
        
        // Tiered font sizes based on length
        let length = text.count
        let fontSize: CGFloat
        
        switch length {
        case 0...15:   fontSize = 54  // "Scratch Book" fits comfortably
        case 16...20:  fontSize = 46
        case 21...25:  fontSize = 38
        case 26...30:  fontSize = 32
        default:       fontSize = 26  // Very long names
        }
        
        titleLabel.font = titleLabel.font.withSize(fontSize)
    }
    
    // Kevin: Load profile image from URL and overlay it
    func loadProfileImage(from url: URL) {
        URLSession.shared.dataTask(with: url) { [weak self] data, _, error in
            guard let self = self, let data = data, error == nil,
                  let image = UIImage(data: data) else { return }
            
            DispatchQueue.main.async {
                self.profileOverlayImageView.image = image
                self.profileOverlayImageView.isHidden = false
            }
        }.resume()
    }
    
    // Kevin: The home button (on revealed activity page) needs to call an unwind function here.
    @IBAction func unwindToHome(segue: UIStoryboardSegue) {
        // Kevin: Identify the screen we are coming from
        if let _ = segue.source as? DetailViewController {
            print("Home button tapped.")
            // Kevin: Some more code may go here.
            // Kevin: the reason we do this whole function is to prevent memory leaks.
            // Kevin: Code that may potentially go here is setting the "current" activity in firebase to be the one the user just came from.
        }
    }
    
    @IBAction func activityListPressed(_ sender: Any) {
        guard let uid = Auth.auth().currentUser?.uid else {
            return
        }
        let db = Firestore.firestore()
        // NM: check if the specific user has a specific activity they have revealed
        db.collection("users").document(uid).getDocument { (snapshot, error) in
            if let data = snapshot?.data(),
               let isActive = data["hasActiveActivity"] as? Bool, isActive,
               let activeID = data["activeActivityID"] as? String {
                
                // NM: get this activity so we can send it to the next VC
                db.collection("Activities").document(activeID).getDocument { (doc, err) in
                    if let doc = doc, doc.exists, var activityData = doc.data() {
                        activityData["id"] = doc.documentID
                        
                        do {
                            let jsonData = try JSONSerialization.data(withJSONObject: activityData)
                            let decoder = JSONDecoder()
                            let decodedActivity = try decoder.decode(Activity.self, from: jsonData)
                                                        
                            DispatchQueue.main.async {
                                self.activeActivity = decodedActivity
                                self.performSegue(withIdentifier: "toDetail", sender: self)
                            }
                        } catch {
                            print("json decoding failed")
                        }
                    } else {
                        print("activity document not found")
                    }
                }
            } else {
                DispatchQueue.main.async {
                    self.performSegue(withIdentifier: "toList", sender: self)
                }
            }
        }
    }
    

    
    override func prepare(for segue: UIStoryboardSegue, sender: Any?) {
        //NM: changing the prepare function to use the information in firebase
        if segue.identifier == "toDetail",
           let detailVC = segue.destination as? DetailViewController {
            detailVC.activity = self.activeActivity
            // Kevin: This segue only fires when the user has an active activity, so mark it as already revealed to prevent the back button from flashing before Firestore confirms it.
            detailVC.isAlreadyRevealed = true
        }
    }
    // Kevin: I need this button here right now for testing. When we get settings page working this button will go there.
    // Kevin: Logout button should unwind. If it does a normal segue, it would make a new instance of the LoginPageViewController (infinite stack growth possibility).
//    @IBAction func logoutButtonPressed(_ sender: Any) {
//        do {
//            try Auth.auth().signOut()
//        } catch {
//            print("Sign out failed")
//        }
//    }
    
    // Kevin: Debugging (ensuring VC is destroyed).
    deinit {
        print("\(type(of: self)) was successfully destroyed")
    }

}
