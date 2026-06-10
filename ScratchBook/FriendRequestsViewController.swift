//
//  FriendRequestsViewController.swift
//  ScratchBook
//
//  Created by Nikhita Meka on 4/8/26.
//

import UIKit
import FirebaseFirestore
import FirebaseAuth

class FriendRequestsViewController: UIViewController, UITableViewDelegate, UITableViewDataSource {
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return requests.count
    }
    
    @IBOutlet weak var nameLabel: UILabel!
    @IBOutlet weak var tableView: UITableView!
    var requests: [FriendRequest] = []
    let db = Firestore.firestore()
    override func viewDidLoad() {
        super.viewDidLoad()
        tableView.delegate = self
        tableView.dataSource = self
        
        fetchFriendRequests()
        // Do any additional setup after loading the view.
    }
    
    func fetchFriendRequests() {
        guard let currentUID = Auth.auth().currentUser?.uid else { return }

        db.collection("FriendRequests")
            .whereField("toUserID", isEqualTo: currentUID)
            .whereField("status", isEqualTo: "pending")
            .addSnapshotListener { (snapshot, error) in
                guard let documents = snapshot?.documents else {
                    print("Error fetching requests: \(error?.localizedDescription ?? "Unknown error")")
                    return
                }
                
                self.requests = documents.compactMap { doc -> FriendRequest? in
                    try? doc.data(as: FriendRequest.self)
                }
                
                DispatchQueue.main.async {
                    self.tableView.reloadData()
                }
            }
    }
    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "RequestCell", for: indexPath) as! FriendRequestCell
        let request = requests[indexPath.row]
        
        cell.nameLabel.text = request.fromUserName
        
        // When "Accept" is tapped
        cell.onAcceptTapped = {
            self.handleRequest(request: request, newStatus: "accepted")
        }
        
        // When "Decline" is tapped
        cell.onDeclineTapped = {
            self.handleRequest(request: request, newStatus: "declined")
        }
        
        return cell
    }

    func handleRequest(request: FriendRequest, newStatus: String) {
        guard let requestID = request.id else {
            print("Error: Request ID is missing")
            return
        }

        let db = Firestore.firestore()
        
        // get the request and update the status
        db.collection("FriendRequests").document(requestID).updateData([
            "status": newStatus
        ]) { error in
            if let error = error {
                print("Error: \(error.localizedDescription)")
            } else if newStatus == "accepted" {
                self.addFriendRelationship(otherUserID: request.fromUserID)
            }
        }
    }
    
    func addFriendRelationship(otherUserID: String) {
        guard let myID = Auth.auth().currentUser?.uid else { return }
        let db = Firestore.firestore()
        
        // Add the relationship to firebase so that it is written and can be reached again
        let IDs = [myID, otherUserID].sorted()
        let friendshipID = "\(IDs[0])_\(IDs[1])"
        
        let friendshipData: [String: Any] = [
            "users": [myID, otherUserID],
            "timestamp": FieldValue.serverTimestamp()
        ]
        
        db.collection("Friends").document(friendshipID).setData(friendshipData) { error in
            if let error = error {
                print("Error creating friendship: \(error.localizedDescription)")
            } else {
                print("Friendship successfully created!")
            }
        }
    }

}
