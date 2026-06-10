//
//  FriendRequestCell.swift
//  ScratchBook
//
//  Created by Nikhita Meka on 4/8/26.
//

import UIKit

class FriendRequestCell: UITableViewCell {
    @IBOutlet weak var nameLabel: UILabel!
    
    
    var onAcceptTapped: (() -> Void)?
    var onDeclineTapped: (() -> Void)?
    
    @IBAction func acceptClicked(_ sender: Any) {
        onAcceptTapped?()
    }
    
    @IBAction func declineClicked(_ sender: Any) {
        onDeclineTapped?()
    }
    
}
