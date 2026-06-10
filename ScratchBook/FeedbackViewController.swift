//
//  FeedbackViewController.swift
//  ScratchBook
//
//  Created by Jason Tran on 4/18/26.
//

import UIKit
import FirebaseFirestore
import FirebaseAuth

class FeedbackViewController: UIViewController, UITextViewDelegate {

    @IBOutlet weak var topicTextField: UITextField!
    @IBOutlet weak var commentTextview: UITextView!
    
    let db = Firestore.firestore()
    let placeholderText = "Please share your feedback or report an issue here..."
    
    override func viewDidLoad() {
        super.viewDidLoad()

        // Do any additional setup after loading the view.
        // Setup the placeholder text
        commentTextview.delegate = self
        commentTextview.text = placeholderText
        commentTextview.textColor = .lightGray
        
        // Adds a subtle border to the text view to match standard text fields
        commentTextview.layer.borderColor = UIColor.systemGray5.cgColor
        commentTextview.layer.borderWidth = 1.0
        commentTextview.layer.cornerRadius = 8.0
        
        // Tap gesture to dismiss the keyboard when clicking outside the text boxes
        let tap = UITapGestureRecognizer(target: self, action: #selector(dismissKeyboard))
        view.addGestureRecognizer(tap)
    }
    
    @objc func dismissKeyboard() {
            view.endEditing(true)
    }
    
    func textViewDidBeginEditing(_ textView: UITextView) {
            if textView.text == placeholderText {
                textView.text = nil
                textView.textColor = .label
            }
        }
        
    func textViewDidEndEditing(_ textView: UITextView) {
        if textView.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            textView.text = placeholderText
            textView.textColor = .lightGray
        }
    }
    
    @IBAction func submitButtonPressed(_ sender: Any) {
        // Clean the inputs
        let topic = topicTextField.text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let feedback = commentTextview.text.trimmingCharacters(in: .whitespacesAndNewlines)
        
        // Validate inputs
        if topic.isEmpty || feedback.isEmpty || feedback == placeholderText {
            let alert = UIAlertController(title: "Missing Information", message: "Please enter a topic and your feedback before submitting.", preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: "OK", style: .default, handler: nil))
            self.present(alert, animated: true)
            return
        }
        
        // Get the user ID
        guard let userId = Auth.auth().currentUser?.uid else {
            print("Error: No user logged in")
            return
        }
        
        // Prepare the database payload
        let feedbackData: [String: Any] = [
            "user_id": userId,
            "topic": topic,
            "feedback": feedback,
            "timestamp": FieldValue.serverTimestamp()
        ]
        
        // Attempt to add to database
        db.collection("Feedback").addDocument(data: feedbackData) { error in
            if let error = error {
                print("Error submitting feedback: \(error.localizedDescription)")
                let alert = UIAlertController(title: "Error", message: "Could not submit feedback. Please try again.", preferredStyle: .alert)
                alert.addAction(UIAlertAction(title: "OK", style: .default, handler: nil))
                self.present(alert, animated: true)
            } else {
                // Success! Show a thank you popup, then pop the view controller when they click OK
                let alert = UIAlertController(title: "Thank You!", message: "Your feedback has been submitted successfully.", preferredStyle: .alert)
                alert.addAction(UIAlertAction(title: "OK", style: .default, handler: { _ in
                    self.navigationController?.popViewController(animated: true)
                }))
                self.present(alert, animated: true)
            }
        }
    }
}
