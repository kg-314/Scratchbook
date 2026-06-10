//
//  UploadFinishedDetailsViewController.swift
//  ScratchBook
//
//  Created by Jason Tran on 4/3/26.
//

import UIKit
import FirebaseFirestore
import FirebaseAuth
import AVFoundation

class UploadFinishedDetailsViewController: UIViewController, UITextViewDelegate, UIImagePickerControllerDelegate, UINavigationControllerDelegate {

    // Kevin: Added UIImageView for image preview.
    @IBOutlet weak var imagePreview: UIImageView!
    @IBOutlet weak var titleLabel: UILabel!
    @IBOutlet weak var userCaption: UITextView!
    @IBOutlet var starButtons: [UIButton]!
    var currentRating = 0
    var activity: Activity?
    
    // Kevin:
    let picker = UIImagePickerController() // Image picker
    var selectedImage: UIImage? // Current image holder
    
    // ADDED: A tracker for the photo.
    // Set to `true` for testing right now.
    // Once Kevin finishes the camera integration, he can toggle it to true after a photo is taken
    var isPhotoUploaded = false // Kevin: Set to false until user picks image.
    
    // Define placeholder text here
    let placeholderText = "Add a caption..."
    
    // A variable to hold our loading overlay
    var loadingOverlay: UIView?

    let db = Firestore.firestore()

    override func viewDidLoad() {
        super.viewDidLoad()

        // Do any additional setup after loading the view.
        print(activity ?? "Nada Upload Finish Details")
        titleLabel.text = "\(activity?.title ?? "")"
        picker.delegate = self
        self.userCaption.delegate = self
        
        
        // code to implement placeholder text for uitextview
        userCaption.delegate = self
        titleLabel.text = "\(activity?.title ?? "")"
        
        // Setup the initial placeholder appearance
        userCaption.text = placeholderText
        userCaption.textColor = .lightGray
    }
    
    // Jason: methods to remove placeholder text when the user taps into the text view
    func textViewDidBeginEditing(_ textView: UITextView) {
        if textView.text == placeholderText {
            textView.text = nil
            textView.textColor = .label // Adapts automatically to Dark/Light mode
        }
    }
    
    // When the user clicks away from the text view
    func textViewDidEndEditing(_ textView: UITextView) {
        if textView.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            textView.text = placeholderText
            textView.textColor = .lightGray
        }
    }
    
    // Kevin: Code to make keyboard disappear.
    
    // Kevin: This code does not work because caption text box allows return characters.
    // Kevin: Called when 'return' key pressed.
//    func textFieldShouldReturn(_ textField:UITextField) -> Bool {
//        textField.resignFirstResponder()
//        return true
//    }
    
    // Kevin: Called when the user clicks on the view outside of the UITextField.
    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        self.view.endEditing(true)
    }
    
    // This imposes a 2000 Character Limit for the user input caption
    func textView(_ textView: UITextView, shouldChangeTextIn range: NSRange, replacementText text: String) -> Bool {
        let currentText = textView.text ?? ""
        guard let stringRange = Range(range, in: currentText) else { return false }
        
        let updatedText = currentText.replacingCharacters(in: stringRange, with: text)
        
        // Only allow typing if the resulting text is 2000 characters or less
        return updatedText.count <= 2000
    }
    
    @IBAction func starTapped(_ sender: UIButton) {
        let rating = sender.tag // Get 1-5 from the button's tag
        currentRating = rating
        updateStars(rating: rating)
    }
    
    func updateStars(rating: Int) {
        for button in starButtons {
            // Fill stars with tag less than or equal to the selected rating
            if button.tag <= rating {
                button.setImage(UIImage(systemName: "star.fill"), for: .normal)
                button.tintColor = .systemYellow // Use yellow for active stars
            } else {
                button.setImage(UIImage(systemName: "star"), for: .normal)
                button.tintColor = .systemGray // Use gray for empty stars
            }
        }
    }

    @IBAction func saveButtonPressed(_ sender: Any) {
        
        // Clean the text (removes accidental spaces at the beginning/end)
        let captionText = userCaption.text.trimmingCharacters(in: .whitespacesAndNewlines)
        
        // Validation Check
        if currentRating == 0 || captionText.isEmpty || captionText == placeholderText || !isPhotoUploaded {
            let alert = UIAlertController(title: "Missing Information",
                                          message: "Please make sure you have added a photo, written a caption, and selected a star rating before saving.",
                                          preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: "OK", style: .default, handler: nil))
            self.present(alert, animated: true)
            return
        }
        
        // Prepare the data
        guard let userId = Auth.auth().currentUser?.uid else {
            print("Error: No user logged in")
            return
        }
        
        guard let activityId = activity?.id else {
            print("Error: No activity ID found")
            return
        }
        
        // sabrina carpenter dummy photo
        // let dummyPhotoUrl = "https://i.scdn.co/image/ab6761610000e5eb78e45cfa4697ce3c437cb455"
        
        // Kevin: Make sure there is actually an image selected just in case some exception happens that sets toggle to true.
        guard let image = selectedImage else {
            let alert = UIAlertController(
                title: "Error",
                message: "No image found. Please try selecting a photo again.",
                preferredStyle: .alert
            )
            alert.addAction(UIAlertAction(title: "OK", style: .default))
            self.present(alert, animated: true)
            return
        }
        
        // Kevin: Hide back button so user cannot back out while upload is occuring (bug fix).
        self.navigationItem.setHidesBackButton(true, animated: false)
        
        // Show the loading spinner IMMEDIATELY after validation, before the image upload starts!
        showLoadingSpinner()
        
        // Kevin: Start the Upload to ImgBB, notice how the Firestore upload code is now in a closure for this function.
        // This is because we want to make sure the photo upload finished first before attempting to add Firestore entry.
        uploadToImgBB(image: image) { [weak self] (photoUrl) in
            guard let self = self else { return }
            
            // Kevin: Check if upload failed
            guard let finalUrl = photoUrl else {
                // Hide the spinner if the ImgBB upload fails so the user isn't stuck
                self.hideLoadingSpinner()
                
                let alert = UIAlertController(title: "Upload Failed", message: "Could not upload image to the server. Please try again.", preferredStyle: .alert)
                alert.addAction(UIAlertAction(title: "OK", style: .default))
                self.present(alert, animated: true)
                return
            }

            // Kevin: Put actual photo url instead of dummy url.
            let entryData: [String: Any] = [
                "user_id": userId,
                "activity_id": activityId,
                "photo_url": finalUrl,
                "caption": captionText,
                "rating": self.currentRating,
                "timestamp": FieldValue.serverTimestamp() // Best practice for reliable timestamps
            ]
            
            // Upload to Firestore
            self.db.collection("Scrapbook_Entries").addDocument(data: entryData) { error in
                if let error = error {
                    // Hide spinner if there is an error so they can try again
                    self.hideLoadingSpinner()
                    print("Error saving scrapbook entry: \(error.localizedDescription)")
                } else {
                    print("Success! Entry saved to Firestore.")
                    // NM using firebase storing to keep track that the user has completed the item and can choose another activity
                    let userRef = self.db.collection("users").document(userId)
                    // actual update in the cloud
                    userRef.updateData([
                        "hasActiveActivity": false,
                        "activeActivityID": FieldValue.delete(),
                        "completedCount": FieldValue.increment(Int64(1))
                    ]) { error in
                        
                        // Hide spinner when completely finished
                        self.hideLoadingSpinner()
                        
                        if let error = error {
                            print("Error resetting status: \(error.localizedDescription)")
                        } else {
                            DispatchQueue.main.async {
                                self.navigationController?.popToRootViewController(animated: true)
                            }
                        }
                    }
                }
            }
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
    
    // Kevin: User wants to upload photo from camera.
    @IBAction func cameraButtonPressed(_ sender: Any) {
        // Make sure camera is available (and we want them to be able to use either front or rear camera).
        guard UIImagePickerController.isSourceTypeAvailable(.camera) else {
            let alert = UIAlertController(title: "No Camera", message: "This device has no camera.", preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: "OK", style: .default))
            present(alert, animated: true)
            return
        }
        
        // Check if we have permission to camera.
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) {
                (granted) in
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
        
        // Kevin: Break takes me here.
        picker.sourceType = .camera
        picker.allowsEditing = false
        picker.cameraCaptureMode = .photo
        
        present(picker, animated: true)
    }
    
    // Kevin: User wants to upload photo from photo library.
    @IBAction func photoLibraryButtonPressed(_ sender: Any) {
        picker.sourceType = .photoLibrary
        picker.allowsEditing = false // Kevin: The default anyway.
        present(picker, animated: true, completion: nil)
    }
    
    // Kevin: This function handles when the user successfully picked image from camera or photo library.
    func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey : Any]) {
        if let image = info[.originalImage] as? UIImage {
            self.selectedImage = image
            
            // Kevin: Shrink to fit size.
            self.imagePreview.contentMode = .scaleAspectFit
            
            // Kevin: Put image into image view.
            self.imagePreview.image = image
            
            // Kevin: Set upload toggle to true (a photo has been selected).
            self.isPhotoUploaded = true
            
            // Kevin: Dismiss the popover.
            dismiss(animated: true)
        }
    }
    
    // Kevin: If user cancels, make the library just dismiss.
    func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
        dismiss(animated: true)
    }

    // Kevin: This function handles uploading the image to 3rd party server when user presses the save button.
    func uploadToImgBB(image: UIImage, completion: @escaping (String?) -> Void) {
        
        // Kevin: Convert image to Base64
        guard let imageData = image.jpegData(compressionQuality: 0.8) else {
            completion(nil)
            return
        }
        
        let base64Image = imageData.base64EncodedString()
        
        // Kevin: Guys, don't abuse this API key.
        let apiKey = Secrets.imgbbAPIKey
        let url = URL(string: "https://api.imgbb.com/1/upload?key=\(apiKey)")!
        
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        
        // Kevin: Encoding the image b/c imgBB says I have to...
        let allowedCharacterSet = CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~")
        let encodedImage = base64Image.addingPercentEncoding(withAllowedCharacters: allowedCharacterSet) ?? ""
        
        let body = "image=\(encodedImage)"
        request.httpBody = body.data(using: .utf8)
        
        // Kevin: Debugging added b/c photo upload kept failing.
        URLSession.shared.dataTask(with: request) { data, response, error in
            
            // Print networking errors
            if let error = error {
                print("Upload error:", error.localizedDescription)
            }
            
            // Print raw response from ImgBB
            if let data = data {
                let responseString = String(data: data, encoding: .utf8) ?? "nil"
                print("ImgBB response:", responseString)
            }
            
            // Parse JSON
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
