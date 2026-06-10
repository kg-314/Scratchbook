//
//  DetailViewController.swift
//  ScratchBook
//
//  Created by Grace Choi on 3/9/26.
//

import UIKit
import FirebaseAuth
import FirebaseFirestore

class DetailViewController: UIViewController {

    @IBOutlet weak var hintLabel: UILabel!
    @IBOutlet weak var titleLabel: UILabel!
    @IBOutlet weak var detailsLabel: UILabel!
    @IBOutlet weak var costLabel: UILabel!
    @IBOutlet weak var timeLabel: UILabel!
    @IBOutlet weak var homeButton: UIButton!
    @IBOutlet weak var lengthLabel: UILabel!
    @IBOutlet weak var categoryLabel: UILabel!
    @IBOutlet weak var revealButton: UIButton!
    @IBOutlet weak var completedButton: UIButton!
    
    // Kevin: Reference to the scratch-off overlay view so we can remove it after animation.
    private var scratchOverlay: UIView?
    
    var activity: Activity?
    var isAlreadyRevealed: Bool = false
    
    override func viewDidLoad() {
        super.viewDidLoad()
        
        // LOGIC CHECK: Is it completed?
        if activity?.isCompleted == true {
            // Kevin: Already completed — show content immediately without playing the scratch animation.
            showRevealedContent()
            revealButton.isHidden = true
        } else {
            // Completely unrevealed state
            titleLabel.isHidden = true
            detailsLabel.isHidden = true
            homeButton.isHidden = true
            completedButton.isHidden = true
        }
            
        hintLabel.text = "Hint: \(activity?.prepHint ?? "")"
        titleLabel.text = "\(activity?.title ?? "")"
        detailsLabel.text = "\(activity?.fullActivity ?? "")"
        costLabel.text = "\(activity?.costLimit ?? "")"
        timeLabel.text = "\(activity?.timeToDo ?? "")"
        lengthLabel.text = "\(activity?.expectedTimeToComplete ?? "")"
        categoryLabel.text = "\(activity?.category ?? "")"
    
        // function to check firestore
        checkIfThisActivityIsActive()
    }
    
    // Kevin: The back button used to show for a split second before loading data for a revealed activity (this fixes that).
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        
        // Kevin: If we already know this activity is revealed,
        // hide the back button before the view appears to prevent a flash.
        if isAlreadyRevealed {
            self.navigationItem.setHidesBackButton(true, animated: false)
        }
    }
    
    func checkIfThisActivityIsActive() {
        // NM: use the userID to check if they have an active ID and reveal if the activity is active
        guard let uid = Auth.auth().currentUser?.uid,
              let currentID = activity?.id else { return }
        let db = Firestore.firestore()
        db.collection("users").document(uid).getDocument { (snapshot, error) in
            if let data = snapshot?.data(),
               let isActive = data["hasActiveActivity"] as? Bool, isActive,
               let activeID = data["activeActivityID"] as? String {
                if currentID == activeID {
                    DispatchQueue.main.async {
                        // Kevin: Activity already active from a previous session — skip animation.
                        self.revealed(animated: false)
                    }
                }
            }
        }
    }

    @IBAction func revealTapped(_ sender: UIButton) {
        guard let uid = Auth.auth().currentUser?.uid,
              let activityID = activity?.id else { return }
        
        let db = Firestore.firestore()
        // NM: firestore user state
        // updates the cloud to show correct revealed state.
        db.collection("users").document(uid).setData([
            "hasActiveActivity": true,
            "activeActivityID": activityID
        ], merge: true) { error in
            if error == nil {
                // Kevin: Fresh reveal from the user tapping the button — play the scratch-off animation.
                self.revealed(animated: true)
            }
        }
    }
    
    // NM: show information after a task has been revealed
    // Kevin: Added animated parameter so we can skip the animation when returning to an already-revealed activity.
    func revealed(animated: Bool = false) {
        if animated {
            // Kevin: Play the scratch animation first, then reveal the content in the completion handler.
            playScratchOffAnimation { [weak self] in
                self?.showRevealedContent()
            }
        } else {
            showRevealedContent()
        }
    }
    
    // Kevin: Extracted the content-showing logic so it can be called with or without animation.
    private func showRevealedContent() {
        titleLabel.isHidden = false
        detailsLabel.isHidden = false
        costLabel.isHidden = false
        timeLabel.isHidden = false
        // Kevin: Reveal the home button and hide the back button.
        homeButton.isHidden = false
        completedButton.isHidden = false
        hintLabel.isHidden = true
        
        // Only show the completed button if it hasn't been completed yet
        // If activity is completed, display completed button as show scrapbook entry
        // and keep back button active
        if activity?.isCompleted == true {
            self.completedButton.setTitle("Show Scrapbook Entry", for: .normal)
        } else {
            // Kevin: Hide the back button so user cannot go back to activity list.
            //hintLabel.isHidden = true
            self.navigationItem.setHidesBackButton(true, animated: false)
            revealButton.isHidden = true
        }
    }
    
    // Scratch-Off Animation
    
    // Kevin: Creates the overlay, places the logo on top, and kicks off the erase animation.
    private func playScratchOffAnimation(completion: @escaping () -> Void) {
        // Kevin: Unhide the content now so it's underneath the overlay and ready to be revealed.
        titleLabel.isHidden = false
        detailsLabel.isHidden = false
        costLabel.isHidden = false
        timeLabel.isHidden = false
        
        // Kevin: Create a full-screen overlay view that will be "scratched off".
        let overlay = UIView(frame: view.bounds)
        overlay.backgroundColor = UIColor(white: 0.75, alpha: 1.0)
        
        // Kevin: Add the ScratchBook logo centered on the overlay.
        let logoImageView = UIImageView(image: UIImage(named: "SBLogo"))
        logoImageView.contentMode = .scaleAspectFit
        logoImageView.translatesAutoresizingMaskIntoConstraints = false
        overlay.addSubview(logoImageView)
        
        NSLayoutConstraint.activate([
            logoImageView.centerXAnchor.constraint(equalTo: overlay.centerXAnchor),
            logoImageView.centerYAnchor.constraint(equalTo: overlay.centerYAnchor),
            logoImageView.widthAnchor.constraint(equalToConstant: 200),
            logoImageView.heightAnchor.constraint(equalToConstant: 200)
        ])
        
        view.addSubview(overlay)
        scratchOverlay = overlay
        
        // Kevin: Hide the reveal button and hint label immediately so they don't show through during animation.
        revealButton.isHidden = true
        hintLabel.isHidden = true
        
        // Kevin: Hide the back button immediately so it doesn't show during the scratch animation.
        self.navigationItem.setHidesBackButton(true, animated: false)
        
        // Kevin: Build the zig-zag path the scratch will follow, then animate the erase.
        let path = createScratchPath(in: overlay.bounds)
        animateOverlayErase(overlay: overlay, path: path, duration: 2.2) {
            overlay.removeFromSuperview()
            self.scratchOverlay = nil
            completion()
        }
    }
    
    // Kevin: Progressively erases the overlay by redrawing a mask image each frame.
    // Uses .clear blend mode to carve out the scratched path over time.
    private func animateOverlayErase(overlay: UIView,
                                     path: UIBezierPath,
                                     duration: TimeInterval,
                                     completion: @escaping () -> Void) {
        // Kevin: Scale step count with duration so slower animations stay smooth (~50fps).
        let totalSteps = Int(duration * 50)
        let stepDuration = duration / Double(totalSteps)
        let bounds = overlay.bounds
        let strokeWidth: CGFloat = 100
        
        // Kevin: Create a mask layer starting fully opaque — the whole overlay is visible at first.
        let maskLayer = CALayer()
        maskLayer.frame = bounds
        
        let renderer = UIGraphicsImageRenderer(size: bounds.size)
        var currentImage = renderer.image { ctx in
            UIColor.black.setFill()
            ctx.fill(bounds)
        }
        maskLayer.contents = currentImage.cgImage
        overlay.layer.mask = maskLayer
        
        // Kevin: Redraw the mask each step, clearing more of the path as progress increases.
        var step = 0
        Timer.scheduledTimer(withTimeInterval: stepDuration, repeats: true) { timer in
            step += 1
            let progress = CGFloat(step) / CGFloat(totalSteps)
            
            currentImage = renderer.image { ctx in
                // Kevin: Redraw the full mask black (fully visible).
                UIColor.black.setFill()
                ctx.fill(bounds)
                
                // Kevin: Clear along the path up to current progress using .clear blend mode.
                let cgCtx = ctx.cgContext
                cgCtx.setBlendMode(.clear)
                cgCtx.setLineWidth(strokeWidth)
                cgCtx.setLineCap(.round)
                cgCtx.setLineJoin(.round)
                
                let trimmedPath = self.trimmedPath(from: path, to: progress)
                cgCtx.addPath(trimmedPath.cgPath)
                cgCtx.strokePath()
            }
            
            maskLayer.contents = currentImage.cgImage
            
            if step >= totalSteps {
                timer.invalidate()
                // Kevin: Fade out whatever's left of the overlay at the end for a smooth finish.
                UIView.animate(withDuration: 0.2, animations: {
                    overlay.alpha = 0
                }, completion: { _ in
                    completion()
                })
            }
        }
    }
    
    // Kevin: Returns a partial version of the scratch path representing progress from 0 to 1.
    // Used to animate the scratch drawing over time rather than all at once.
    private func trimmedPath(from path: UIBezierPath, to progress: CGFloat) -> UIBezierPath {
        let points = scratchPathPoints(in: view.bounds)
        let totalSegments = points.count - 1
        let segmentsToDraw = Int(CGFloat(totalSegments) * progress)
        
        let trimmed = UIBezierPath()
        guard !points.isEmpty else { return trimmed }
        trimmed.move(to: points[0])
        
        for i in 1...max(1, segmentsToDraw) {
            if i < points.count {
                trimmed.addLine(to: points[i])
            }
        }
        
        // Kevin: Add a partial segment so the stroke animates smoothly between points instead of jumping.
        let remainder = CGFloat(totalSegments) * progress - CGFloat(segmentsToDraw)
        if segmentsToDraw + 1 < points.count && remainder > 0 {
            let start = points[segmentsToDraw]
            let end = points[segmentsToDraw + 1]
            let interpolated = CGPoint(
                x: start.x + (end.x - start.x) * remainder,
                y: start.y + (end.y - start.y) * remainder
            )
            trimmed.addLine(to: interpolated)
        }
        
        return trimmed
    }
    
    // Kevin: Builds the full zig-zag bezier path the scratch animation will follow.
    private func createScratchPath(in bounds: CGRect) -> UIBezierPath {
        let path = UIBezierPath()
        let points = scratchPathPoints(in: bounds)
        guard let first = points.first else { return path }
        path.move(to: first)
        for pt in points.dropFirst() {
            path.addLine(to: pt)
        }
        return path
    }
    
    // Kevin: Generates the zig-zag points — 8 horizontal rows sweeping left-right-left across the view.
    // Points extend past the bounds (-50 / +50) so the stroke fully covers the edges.
    private func scratchPathPoints(in bounds: CGRect) -> [CGPoint] {
        var points: [CGPoint] = []
        let rows: CGFloat = 8
        let rowHeight = bounds.height / rows
        
        for i in 0..<Int(rows) {
            let y = rowHeight * CGFloat(i) + rowHeight / 2
            let startX: CGFloat = i % 2 == 0 ? -50 : bounds.width + 50
            let endX: CGFloat = i % 2 == 0 ? bounds.width + 50 : -50
            points.append(CGPoint(x: startX, y: y))
            points.append(CGPoint(x: endX, y: y))
        }
        
        return points
    }
    
    // Navigation
    
    @IBAction func completedClicked(_ sender: Any) {
        if activity?.isCompleted == true {
            // If already completed, go to their past scrapbook entry
            self.performSegue(withIdentifier: "showCompletedScrapbookEntry", sender: self)
        } else {
            // If active and finishing now, go to the upload screen
            self.performSegue(withIdentifier: "showUploadFinish", sender: self)
        }
    }
    
    // Jason: segue to Upload Finished Detail VC
    override func prepare(for segue: UIStoryboardSegue, sender: Any?) {
        if segue.identifier == "showUploadFinish", let dest = segue.destination as? UploadFinishedDetailsViewController {
            let act = activity
            dest.activity = act
        }
        
        // Segue to the Scrapbook Detail Screen if completed
        if segue.identifier == "showCompletedScrapbookEntry", let dest = segue.destination as? SpecificScrapbookEntryViewController {
            
            // Pass the scrapbook entry data we attached in the ActivityListViewController!
            dest.entry = activity?.scrapbookEntry
            
            // We need to inject the activity title because the ScrapbookEntry object requires it
            dest.entry?.activityTitle = activity?.title ?? "Unknown Title"
        }
    }
    
    // Kevin: Debugging (ensuring VC is destroyed).
    deinit {
        print("\(type(of: self)) was successfully destroyed")
    }
}
