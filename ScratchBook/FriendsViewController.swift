//
//  FriendsViewController.swift
//  ScratchBook
//
//  Created by Nikhita Meka on 4/8/26.
//

import UIKit
import FirebaseAuth
import FirebaseFirestore

struct FriendLeaderboardEntry {
    let email: String
    let count: Int
}

class FriendsViewController: UIViewController, UITableViewDelegate, UITableViewDataSource {
    private var requestCountListener: ListenerRegistration?
    @IBOutlet weak var allFriendsLabel: UILabel!
    @IBOutlet weak var friendSearchTextField: UITextField!
    @IBOutlet weak var leaderboardTableView: UITableView!
    
    @IBOutlet weak var requestBadgeDot: UIView!
    var leaderboardData: [FriendLeaderboardEntry] = []
    
    override func viewDidLoad() {
        super.viewDidLoad()
        setupBadgeUI()
        observeRequestCount()
        leaderboardTableView.delegate = self
        leaderboardTableView.dataSource = self
        fetchLeaderboard()
    }
    // Added this function to make the red box look like a circle
    func setupBadgeUI() {
        requestBadgeDot.layer.cornerRadius = requestBadgeDot.frame.size.width / 2
        requestBadgeDot.clipsToBounds = true
        requestBadgeDot.isHidden = true // Hidden by default
    }

    // Added this function to "watch" the FriendRequests collection
    func observeRequestCount() {
        guard let myID = Auth.auth().currentUser?.uid else { return }
        let db = Firestore.firestore()
        
        requestCountListener = db.collection("FriendRequests")
            .whereField("toUserID", isEqualTo: myID)
            .whereField("status", isEqualTo: "pending")
            .addSnapshotListener { (snapshot, error) in
                let count = snapshot?.documents.count ?? 0
                DispatchQueue.main.async {
                    // If count is 0, isHidden is true. If count > 0, isHidden is false.
                    self.requestBadgeDot.isHidden = (count == 0)
                }
            }
    }
    func populateFriends() {
        guard let myID = Auth.auth().currentUser?.uid else { return }
        let db = Firestore.firestore()
        
        // friends with the user are compiled here
        db.collection("Friends").whereField("users", arrayContains: myID)
            .addSnapshotListener { (snapshot, error) in
                guard let documents = snapshot?.documents else { return }
                
                self.allFriendsLabel.text = ""
                if documents.isEmpty {
                    self.allFriendsLabel.text = "No friends yet."
                    return
                }
                
                for doc in documents {
                    let userIDs = doc.data()["users"] as? [String] ?? []
                    // the way it is set up it is necessary to seperate the friend ID from yours
                    if let otherUID = userIDs.first(where: { $0 != myID }) {
                        
                        // find the users email for easy readable display
                        db.collection("users").document(otherUID).getDocument { (userDoc, err) in
                            if let email = userDoc?.data()?["email"] as? String {
                                DispatchQueue.main.async {
                                    let currentText = self.allFriendsLabel.text ?? ""
                                    self.allFriendsLabel.text = currentText + email + "\n"
                                }
                            }
                        }
                    }
                }
            }
    }
    @IBAction func submitTapped(_ sender: Any) {
        guard let searchText = friendSearchTextField.text?.trimmingCharacters(in: .whitespacesAndNewlines), !searchText.isEmpty else { return }
        guard let myID = Auth.auth().currentUser?.uid else { return }
        
        let db = Firestore.firestore()
        
        // Search for the other user by name
        db.collection("users").whereField("name", isEqualTo: searchText).getDocuments { (snapshot, error) in
            guard let doc = snapshot?.documents.first else {
                self.showAlert(message: "User not found.")
                return
            }
            
            let targetUserID = doc.documentID
            let targetUserName = doc.data()["name"] as? String ?? "Unknown"
            
            // Prevent adding self
            if targetUserID == myID {
                self.showAlert(message: "You can't add yourself!")
                return
            }
            
            // Check if they are already friends
            let IDs = [myID, targetUserID].sorted()
            let friendshipID = "\(IDs[0])_\(IDs[1])"
            
            db.collection("Friends").document(friendshipID).getDocument { (friendDoc, friendErr) in
                if let friendDoc = friendDoc, friendDoc.exists {
                    self.showAlert(message: "You are already friends with \(targetUserName)!")
                } else {
                    // Check if a request is already pending 
                    self.checkPendingRequest(myID: myID, targetID: targetUserID, targetName: targetUserName)
                }
            }
        }
    }
    
    func checkPendingRequest(myID: String, targetID: String, targetName: String) {
        let db = Firestore.firestore()
        
        db.collection("FriendRequests")
            .whereField("fromUserID", isEqualTo: myID)
            .whereField("toUserID", isEqualTo: targetID)
            .whereField("status", isEqualTo: "pending")
            .getDocuments { (snapshot, error) in
                if let docs = snapshot?.documents, !docs.isEmpty {
                    self.showAlert(message: "Request already pending for \(targetName).")
                } else {
                    // No friendship and no pending request? Send it!
                    self.sendRequest(toID: targetID, toName: targetName)
                }
            }
    }
    
    func sendRequest(toID: String, toName: String) {
        guard let myID = Auth.auth().currentUser?.uid else { return }
        let db = Firestore.firestore()
        
        // fetch my information from firestore to create the request
        db.collection("users").document(myID).getDocument { (snapshot, error) in
            let myActualName = snapshot?.data()?["name"] as? String ?? "A friend"
            
            let requestData: [String: Any] = [
                "fromUserID": myID,
                "fromUserName": myActualName,
                "toUserID": toID,
                "status": "pending",
                "timestamp": FieldValue.serverTimestamp()
            ]
            
            db.collection("FriendRequests").addDocument(data: requestData) { error in
                if error == nil {
                    self.showAlert(message: "Request sent to \(toName)!")
                    self.friendSearchTextField.text = ""
                }
            }
        }
    }
    
    // show the alert for the user to know what occured
    func showAlert(message: String) {
        let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        self.present(alert, animated: true)
    }
    
    func fetchLeaderboard() {
        guard let myID = Auth.auth().currentUser?.uid else { return }
        let db = Firestore.firestore()
        
        // Watch for changes in the user's friends
        db.collection("Friends").whereField("users", arrayContains: myID)
            .addSnapshotListener { (snapshot, error) in
                guard let documents = snapshot?.documents else { return }
                
                var updatedLeaderboard: [FriendLeaderboardEntry] = []
                let group = DispatchGroup()
                
                // Add the user
                group.enter()
                db.collection("users").document(myID).getDocument { (userDoc, err) in
                    
                    if let userDoc = userDoc, userDoc.exists {
                        let email = userDoc.data()?["email"] as? String ?? "Me"
                        let count = userDoc.data()?["completedCount"] as? Int ?? 0
                        updatedLeaderboard.append(FriendLeaderboardEntry(email: email, count: count))
                    }
                    
                    group.leave()
                }
                
                // Fetch friend data
                for doc in documents {
                    let userIDs = doc.data()["users"] as? [String] ?? []
                    if let otherUID = userIDs.first(where: { $0 != myID }) {
                        group.enter()
                        db.collection("users").document(otherUID).getDocument { (userDoc, err) in
                            if let userDoc = userDoc, userDoc.exists {
                                let email = userDoc.data()?["email"] as? String ?? "Unknown"
                                let count = userDoc.data()?["completedCount"] as? Int ?? 0
                                updatedLeaderboard.append(FriendLeaderboardEntry(email: email, count: count))
                            }
                            group.leave()
                        }
                    }
                }
                
                // Update the UI
                group.notify(queue: .main) {
                    // High to low sorting
                    self.leaderboardData = updatedLeaderboard.sorted(by: { $0.count > $1.count })
                    self.leaderboardTableView.reloadData()
                }
            }
    }
    
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return leaderboardData.count
    }
    
    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "LeaderboardCell", for: indexPath)
        let entry = leaderboardData[indexPath.row]
        
        // Configures the "Right Detail" cell style
        cell.textLabel?.text = "\(indexPath.row + 1). \(entry.email)"
        cell.detailTextLabel?.text = "\(entry.count) Completed"
        
        return cell
    }
    deinit {
        requestCountListener?.remove()
    }
}
