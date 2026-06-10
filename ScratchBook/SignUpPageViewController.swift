//
//  SignUpPageViewController.swift
//  ScratchBook
//
//  Created by Nikhita Meka on 3/6/26.
//

import UIKit
import FirebaseAuth
import FirebaseFirestore

class SignUpPageViewController: UIViewController, UITextFieldDelegate {

    // Kevin: Bridge input fields
    @IBOutlet weak var emailField: UITextField!
    @IBOutlet weak var passwordField: UITextField!
    @IBOutlet weak var confirmPasswordField: UITextField!
    @IBOutlet weak var errorMessage: UILabel!
    
    override func viewDidLoad() {
        super.viewDidLoad()

        // Kevin: to make keyboard disappear.
        self.emailField.delegate = self
        self.passwordField.delegate = self
        self.confirmPasswordField.delegate = self
        
        // Kevin: Hide both password fields.
        self.passwordField.isSecureTextEntry = true
        self.confirmPasswordField.isSecureTextEntry = true
    }
    
    // Kevin: Called when 'return' key pressed
    func textFieldShouldReturn(_ textField:UITextField) -> Bool {
        textField.resignFirstResponder()
        return true
    }
    
    // Kevin: Called when the user clicks on the view outside of the UITextField
    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        self.view.endEditing(true)
    }

    // Kevin: Need to have an action that dismisses the sign up view controller.
    // Kevin: We cannot simply have circular segues or else we are growing our stack and having memory leaks.
    @IBAction func goToLoginButtonPressed(_ sender: Any) {
        self.dismiss(animated: true, completion: nil)
    }
    
    // Kevin: When user presses sign up, 
    @IBAction func signUpButtonPressed(_ sender: Any) {
        // Kevin: Ensure user filled out all fields.
        guard let email = emailField.text, !email.isEmpty,
                      let password = passwordField.text, !password.isEmpty,
                      let confirmPassword = confirmPasswordField.text else {
            self.errorMessage.text = "Please fill in all fields."
                    return
                }
        
        // Kevin: Ensure password fields match.
        if password != confirmPassword {
            self.errorMessage.text = "Passwords do not match."
            return
        }
        
        // Kevin: Create an account if all is well.
        Auth.auth().createUser(withEmail: email, password: password) { authResult, error in
                    if let error = error {
                        // Kevin: Show error to user
                        self.errorMessage.text = "Error: \(error.localizedDescription)"
                        return
                    } else {
                        self.errorMessage.text = ""
                    }
                    guard let uid = authResult?.user.uid else { return }
                    let db = Firestore.firestore()
                    
                    let userData: [String: Any] = [
                        "email": email.lowercased(),
                        "uid": uid,
                        "hasActiveActivity": false,
                        "name": email // Default name to email for now
                    ]
                    
                    print("Attempting to create Firestore document for \(uid)...")
                    
                    db.collection("users").document(uid).setData(userData) { error in
                        if let error = error {
                            print("Error saving user: \(error.localizedDescription)")
                        } else {
                            print("✅ Firestore document created!")
                            
                            // NOW we can finally move to the next screen
                            DispatchQueue.main.async {
                                self.errorMessage.text = ""
                                self.performSegue(withIdentifier: "signUpSegue", sender: nil)
                            }
                        }
                    }
                    // Kevin: Firebase automatically logs the user in here.
                    print("User created and logged in")
                    
                    // Kevin: Segue to New User Landing (setup screen)
                    self.performSegue(withIdentifier: "signUpSegue", sender: nil)
        }
    }
    
}
