//
//  NewUserLandingViewController.swift
//  ScratchBook
//
//  Created by Nikhita Meka on 3/6/26.
//

import UIKit
import FirebaseFirestore
import FirebaseAuth
import AVFoundation

class NewUserLandingViewController: UIViewController, UITextFieldDelegate, UIImagePickerControllerDelegate, UINavigationControllerDelegate {

    @IBOutlet weak var scrapbookNameField: UITextField!
    @IBOutlet weak var profileImagePreview: UIImageView!
    
    // Image picker setup
    let picker = UIImagePickerController()
    var selectedImage: UIImage?
    
    // Track if photo was uploaded
    var isPhotoUploaded = false
    
    // A variable to hold our loading overlay
    var loadingOverlay: UIView?

    let db = Firestore.firestore()
    
    override func viewDidLoad() {
        super.viewDidLoad()

        picker.delegate = self
        self.scrapbookNameField.delegate = self
        
        // Kevin: Make profile image preview circular
        profileImagePreview.layer.cornerRadius = profileImagePreview.frame.size.width / 2
        profileImagePreview.clipsToBounds = true
        profileImagePreview.contentMode = .scaleAspectFill
    }

    // Kevin: Dismiss keyboard when tapping outside
    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        self.view.endEditing(true)
    }
    
    // Kevin: Dismiss keyboard on return key
    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        textField.resignFirstResponder()
        return true
    }

    // Kevin: 50 character limit for scrapbook name
    func textField(_ textField: UITextField, shouldChangeCharactersIn range: NSRange, replacementString string: String) -> Bool {
        let currentText = textField.text ?? ""
        guard let stringRange = Range(range, in: currentText) else { return false }
        
        let updatedText = currentText.replacingCharacters(in: stringRange, with: string)
        return updatedText.count <= 50
    }
    
    
    @IBAction func saveButtonPressed(_ sender: Any) {
        // Clean the scrapbook name (may be empty, that's fine)
        let scrapbookName = scrapbookNameField.text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        
        // Get current user
        guard let userId = Auth.auth().currentUser?.uid else {
            print("Error: No user logged in")
            return
        }
        
        // Show the loading spinner IMMEDIATELY after validation, before the image upload starts!
        showLoadingSpinner()
        
        // Branch based on whether a photo was selected
        if let image = selectedImage, isPhotoUploaded {
            // User selected a photo — upload it first, then save everything
            uploadToImgBB(image: image) { [weak self] (photoUrl) in
                guard let self = self else { return }
                
                // Check if upload failed
                guard let finalUrl = photoUrl else {
                    // Hide the spinner if the ImgBB upload fails so the user isn't stuck
                    self.hideLoadingSpinner()
                    let alert = UIAlertController(title: "Upload Failed", message: "Could not upload image to the server. Please try again.", preferredStyle: .alert)
                    alert.addAction(UIAlertAction(title: "OK", style: .default))
                    self.present(alert, animated: true)
                    return
                }
                
                self.saveProfileToFirestore(userId: userId, scrapbookName: scrapbookName, photoUrl: finalUrl)
                self.hideLoadingSpinner()
            }
        } else {
            // No photo selected — just save the name (or nothing)
            saveProfileToFirestore(userId: userId, scrapbookName: scrapbookName, photoUrl: nil)
            self.hideLoadingSpinner()
        }
    }
    
    // Loading Indicator Helpers
    func showLoadingSpinner() {
        // Create a dark, semi-transparent view that covers the whole screen
        loadingOverlay = UIView(frame: view.bounds)
        loadingOverlay?.backgroundColor = UIColor(white: 0, alpha: 0.5)
        
        // Create the native iOS spinner
        let spinner = UIActivityIndicatorView(style: .large)
        spinner.color = .white
        spinner.center = loadingOverlay!.center
        spinner.startAnimating()
        
        loadingOverlay?.addSubview(spinner)
        
        // Add it to the top of the view hierarchy
        if let overlay = loadingOverlay {
            view.addSubview(overlay)
        }
    }
    
    func hideLoadingSpinner() {
        DispatchQueue.main.async {
            self.loadingOverlay?.removeFromSuperview()
            self.loadingOverlay = nil
        }
    }
    
    // Helper to save profile data, only including fields the user actually filled in
    func saveProfileToFirestore(userId: String, scrapbookName: String, photoUrl: String?) {
        var profileData: [String: Any] = [
            "user_id": userId,
            "timestamp": FieldValue.serverTimestamp()
        ]
        
        // Only include scrapbook_name if user typed one
        if !scrapbookName.isEmpty {
            profileData["scrapbook_name"] = scrapbookName
        }
        
        // Only include profile_photo_url if user picked one
        if let photoUrl = photoUrl {
            profileData["profile_photo_url"] = photoUrl
        }
        
        self.db.collection("Profiles").addDocument(data: profileData) { [weak self] error in
            guard let self = self else { return }
            
            if let error = error {
                print("Error saving profile: \(error.localizedDescription)")
                let alert = UIAlertController(title: "Save Failed", message: "Could not save profile. Please try again.", preferredStyle: .alert)
                alert.addAction(UIAlertAction(title: "OK", style: .default))
                self.present(alert, animated: true)
            } else {
                print("Success! Profile saved to Firestore.")
                DispatchQueue.main.async {
                    self.performSegue(withIdentifier: "toMainVC", sender: self)
                }
            }
        }
    }
    
    // Kevin: User wants to take photo with camera.
    @IBAction func cameraButtonPressed(_ sender: Any) {
        guard UIImagePickerController.isSourceTypeAvailable(.camera) else {
            let alert = UIAlertController(title: "No Camera", message: "This device has no camera.", preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: "OK", style: .default))
            present(alert, animated: true)
            return
        }
        
        // Check camera permissions
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { (granted) in
                guard granted == true else { return }
            }
            break
        case .authorized:
            break
        default:
            print("Camera access denied.")
            let alert = UIAlertController(title: "Camera Access", message: "Camera access was denied.", preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: "OK", style: .default))
            present(alert, animated: true)
            return
        }
        
        picker.sourceType = .camera
        picker.allowsEditing = false
        picker.cameraCaptureMode = .photo
        
        present(picker, animated: true)
    }
    
    // Kevin: User wants to upload picture from photo library.
    @IBAction func photoLibraryButtonPressed(_ sender: Any) {
        picker.sourceType = .photoLibrary
        picker.allowsEditing = false
        present(picker, animated: true, completion: nil)
    }
    
    // Kevin: Handle image selection
    func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey : Any]) {
        if let image = info[.originalImage] as? UIImage {
            self.selectedImage = image
            self.profileImagePreview.image = image
            self.isPhotoUploaded = true
            dismiss(animated: true)
        }
    }
    
    // Handle cancel (this is for completion, would happen automatically).
    func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
        dismiss(animated: true)
    }
    
    // Kevin: Upload image to ImgBB
    func uploadToImgBB(image: UIImage, completion: @escaping (String?) -> Void) {
        guard let imageData = image.jpegData(compressionQuality: 0.8) else {
            completion(nil)
            return
        }
        
        let base64Image = imageData.base64EncodedString()
        
        let apiKey = Secrets.imgbbAPIKey
        let url = URL(string: "https://api.imgbb.com/1/upload?key=\(apiKey)")!
        
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        
        let allowedCharacterSet = CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~")
        let encodedImage = base64Image.addingPercentEncoding(withAllowedCharacters: allowedCharacterSet) ?? ""
        
        let body = "image=\(encodedImage)"
        request.httpBody = body.data(using: .utf8)
        
        URLSession.shared.dataTask(with: request) { data, response, error in
            if let error = error {
                print("Upload error:", error.localizedDescription)
            }
            
            if let data = data {
                let responseString = String(data: data, encoding: .utf8) ?? "nil"
                print("ImgBB response:", responseString)
            }
            
            if let data = data,
               let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let dataDict = json["data"] as? [String: Any],
               let urlString = dataDict["url"] as? String {
                
                DispatchQueue.main.async {
                    completion(urlString)
                }
            } else {
                DispatchQueue.main.async {
                    completion(nil)
                }
            }
        }.resume()
    }
}
