//
//  SettingsViewController.swift
//  ScratchBook
//
//  Created by Grace Choi on 4/6/26.
//

import FirebaseFirestore
import UIKit
import FirebaseAuth
import UserNotifications

class SettingsViewController: UIViewController {

    @IBOutlet weak var darkModeSwitch: UISwitch!
    @IBOutlet weak var notificationSwitch: UISwitch!
    
    override func viewDidLoad() {
        super.viewDidLoad()

        // Make the switches smaller so they fit the design better
        let scale = CGAffineTransform(scaleX: 0.75, y: 0.75)
        let nudge = CGAffineTransform(translationX: -15, y: 0)
        let combinedTransform = scale.concatenating(nudge)
        
        darkModeSwitch.transform = combinedTransform
        notificationSwitch.transform = combinedTransform
        
        // When the screen opens, set the switches correctly
        loadSavedSettings()
    }
    
    @IBAction func darkModeToggled(_ sender: UISwitch) {
        // Save choice locally so it persists on next app launch
        UserDefaults.standard.set(sender.isOn, forKey: "isDarkMode")
        
        let style: UIUserInterfaceStyle = sender.isOn ? .dark : .light
        
        // Apply new theme to every window
        if let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene {
            windowScene.windows.forEach { window in
                window.overrideUserInterfaceStyle = style
            }
        }
    }
    
    @IBAction func notificationToggled(_ sender: UISwitch) {
        if sender.isOn {
            // Request notification authorization
            UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .badge, .sound]) { (granted, error) in
                if granted {
                    print("All set!")
                    UserDefaults.standard.set(true, forKey: "remindersEnabled")
                    self.scheduleDailyReminder()
                } else {
                    // Jump to main thread to flip the switch back to off if denied
                    DispatchQueue.main.async {
                        sender.setOn(false, animated: true)
                    }
                    if let error = error { print(error.localizedDescription) }
                }
            }
        } else {
            // Stop all future reminders if the user opts out
            UNUserNotificationCenter.current().removeAllPendingNotificationRequests()
            UserDefaults.standard.set(false, forKey: "remindersEnabled")
        }
    }
    
    func loadSavedSettings() {
        // Move the switches to match what was saved before
        darkModeSwitch.isOn = UserDefaults.standard.bool(forKey: "isDarkMode")
        notificationSwitch.isOn = UserDefaults.standard.bool(forKey: "remindersEnabled")
        
        // If the user previously had notifications switched to on, run the scheduling code
        if notificationSwitch.isOn {
            scheduleDailyReminder()
        }
    }

    func scheduleDailyReminder() {
        let content = UNMutableNotificationContent()
        content.title = "ScratchBook"
        content.body = "Time to reveal a new activity!"
        content.sound = .default

        var date = DateComponents()
        date.hour = 10 // Standard 10:00 AM reminder
        
        // Alert test
//        date.hour = 19
//        date.minute = 59
        
        let trigger = UNCalendarNotificationTrigger(dateMatching: date, repeats: true)
        let request = UNNotificationRequest(identifier: "dailyReminder", content: content, trigger: trigger)
        
        UNUserNotificationCenter.current().add(request)
        
        // Kevin: For testing and debugging.
//        let content = UNMutableNotificationContent()
//        content.title = "Activity Notification"
//        content.subtitle = "Notification Tester"
//        content.body = "You have allowed notifications"
//        content.sound = .default
//
//        // Trigger after 60 seconds (the minimum for repeats set to true).
//        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 60, repeats: true)
//
//        // Create the request.
//        let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: trigger)
//
//        // Schedule the notification.
//        UNUserNotificationCenter.current().add(request) { error in
//            if let error = error {
//                print("Error scheduling notification: \(error.localizedDescription)")
//            }
//        }
    }
    
    @IBAction func logoutPressed(_ sender: Any) {
        do {
            try Auth.auth().signOut()
            
            // Go back to the Login screen
            let mainStoryboard = UIStoryboard(name: "Main", bundle: nil)
            let loginVC = mainStoryboard.instantiateInitialViewController()
            
            self.view.window?.rootViewController = loginVC
            self.view.window?.makeKeyAndVisible()
            
            print("Successfully logged out!")
            
        } catch {
            // If Firebase has an issue signing out, this runs
            print("Sign out failed")
        }
    }
    
    @IBAction func deleteAccountPressed(_ sender: Any) {
        // Create a warning alert
        let alert = UIAlertController(title: "Delete Account?",
                                      message: "This will permanently erase your account. You can't undo this!",
                                      preferredStyle: .actionSheet)
        
        let deleteAction = UIAlertAction(title: "Delete Permanently", style: .destructive) { _ in
            self.startTheDeletionProcess()
        }
        let cancelAction = UIAlertAction(title: "Cancel", style: .cancel)
        
        alert.addAction(deleteAction)
        alert.addAction(cancelAction)
        
        present(alert, animated: true)
    }

    func startTheDeletionProcess() {
        // Check if there is actually a user logged in right now
        guard let user = Auth.auth().currentUser else { return }
        let uid = user.uid // Grab the ID before they are deleted
        
        // Delete the user's data from Firestore first
        let db = Firestore.firestore()
        db.collection("users").document(uid).delete { error in
            if let error = error {
                print("Error deleting Firestore data: \(error.localizedDescription)")
            }
            
            // Now delete the actual Auth account
            user.delete { error in
                if let error = error as NSError? {
                    // Checks for safety timeout error
                    if error.code == AuthErrorCode.requiresRecentLogin.rawValue {
                        self.showSecurityAlert()
                    } else {
                        print("Auth deletion failed: \(error.localizedDescription)")
                    }
                } else {
                    // Wipe local memory and restart
                    self.wipePhoneMemoryAndRestart()
                }
            }
        }
    }

    func wipePhoneMemoryAndRestart() {
        // Deletes everything in the app's "save file"
        let saveFileID = Bundle.main.bundleIdentifier!
        UserDefaults.standard.removePersistentDomain(forName: saveFileID)
                
        // Force the app to go back to the login screen
        let mainStoryboard = UIStoryboard(name: "Main", bundle: nil)
        let startScreen = mainStoryboard.instantiateInitialViewController()
        
        self.view.window?.rootViewController = startScreen
    }

    // Tells the user they need to log in and out again for security
    func showSecurityAlert() {
        let alert = UIAlertController(title: "Safety Check",
                                      message: "Please log out and log back in before deleting. This keeps your account safe!",
                                      preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        self.present(alert, animated: true)
    }
    
}
