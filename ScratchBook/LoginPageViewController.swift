//
//  LoginPageViewController.swift
//  ScratchBook
//
//  Created by Nikhita Meka on 3/6/26.
//

import UIKit
import FirebaseAuth

class LoginPageViewController: UIViewController, UITextFieldDelegate {
    
    // Kevin: Bridge input fields and error label
    @IBOutlet weak var emailField: UITextField!
    @IBOutlet weak var passwordField: UITextField!
    @IBOutlet weak var errorMessage: UILabel!
    
    override func viewDidLoad() {
        super.viewDidLoad()
        
        // Kevin: to make keyboard disappear.
        self.emailField.delegate = self
        self.passwordField.delegate = self
        
        //Kevin: Hide password field.
        self.passwordField.isSecureTextEntry = true
        
        // Kevin: Perform segue on successful login.
        // Kevin: I will need to change this listener later to have two segues, one if setup complete, and another if setup is not complete.
        // Kevin: setupComplete will be a Firestore boolean per user.
        _ = Auth.auth().addStateDidChangeListener { (auth, user) in
            if user != nil {
                self.performSegue(withIdentifier: "loginSegue", sender: self)
                self.emailField.text = ""
                self.passwordField.text = ""
            }
        }
        // Kevin: This login screen will always be the base of the view controller stack, a user should only ever get back to the login screen by unwinding. Thus, only one listener is ever created because no new instance of LoginPageViewController should be created.
    }
    
    // Kevin: Only need of viewWillAppear right now is to clear the error message.
    // Kevin: No such thing needed in SignUpPageViewController because there is no way to get back to signup page without popping it from the stack.
    override func viewWillAppear(_ animated: Bool) {
        self.errorMessage.text = ""
    }
    
    // Kevin: The code below does not work. the caption text field actually allows for return characters.
    // Kevin: Called when 'return' key pressed
//    func textFieldShouldReturn(_ textField:UITextField) -> Bool {
//        textField.resignFirstResponder()
//        return true
//    }
    
    // Kevin: Called when the user clicks on the view outside of the UITextField
    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        self.view.endEditing(true)
    }

    // Kevin: Note to self. Make sure to add the code so that the keyboard can disappear from view.
    
    // Kevin: Try signIn when login button is pressed. If unsuccessful, show user an error message.
    @IBAction func loginButtonPressed(_ sender: Any) {
        Auth.auth().signIn(withEmail: emailField.text!, password: passwordField.text!) { (result, error) in
            if let error = error as? NSError {
                self.errorMessage.text = "Error: \(error.localizedDescription)"
            } else {
                self.errorMessage.text = ""
            }
        }
    }
}
