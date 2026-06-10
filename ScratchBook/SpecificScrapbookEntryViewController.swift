//
//  SpecificScrapbookEntryViewController.swift
//  ScratchBook
//
//  Created by Jason Tran on 4/4/26.
//

import UIKit

class SpecificScrapbookEntryViewController: UIViewController {

    @IBOutlet weak var titleLabel: UILabel!
    @IBOutlet weak var imageView: UIImageView!
    @IBOutlet weak var dateCompletedLabel: UILabel!
    @IBOutlet weak var userCaption: UITextView!
    
    @IBOutlet var starButtons: [UIButton]!
    
    var entry: ScrapbookEntry?
    
    
    override func viewDidLoad() {
        super.viewDidLoad()
        
        // Do any additional setup after loading the view.

        guard let entry = entry else { return }
        
        // Placeholder image while actual image loads
        imageView.image = UIImage(systemName: "photo")
        imageView.tintColor = .lightGray
                
        titleLabel.text = entry.activityTitle
        
        // CHANGED: Update the text property of the UITextView
        userCaption.text = "\(entry.caption)"
        
        // enforce the read-only behavior in code just to be safe
        userCaption.isEditable = false
        
        updateStars(rating: entry.rating)
        
        let dateFormatter = DateFormatter()
        dateFormatter.dateStyle = .medium
        dateFormatter.timeStyle = .none
        dateCompletedLabel.text = "\(dateFormatter.string(from: entry.timestamp))"
        
        if let url = URL(string: entry.photoUrl) {
            imageView.load(url: url)
        }
    }
    
    func updateStars(rating: Int) {
        for button in starButtons {
            if button.tag <= rating {
                button.setImage(UIImage(systemName: "star.fill"), for: .normal)
                button.tintColor = .systemYellow
            } else {
                button.setImage(UIImage(systemName: "star"), for: .normal)
                button.tintColor = .systemGray
            }
            button.isUserInteractionEnabled = false
        }
    }
}
