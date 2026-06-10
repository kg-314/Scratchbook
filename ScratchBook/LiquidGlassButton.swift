//
//  LiquidGlassButton.swift
//  ScratchBook
//
//  Created by Kevin G on 4/20/26.
//

import UIKit
 
// Style
 
enum LiquidGlassStyle: Equatable {
    // High-emphasis CTA: brighter material, stronger lift. Use for primary actions
    // like "Log In", "Sign Up", "Post Entry".
    case prominent
    // Low-emphasis control: near-clear glass. Use for secondary actions, toolbars,
    // or buttons that sit over busy imagery.
    case subtle
    // Color-accented glass. Use sparingly — good for destructive actions ("Delete")
    // or branded moments ("Continue with Apple"-style).
    //
    // - Parameters:
    //   - tint: The background wash color.
    //   - textColor: Title color. Pass `nil` to auto-pick black/white based on
    //     the tint's luminance (the original behavior).
    case tinted(UIColor, textColor: UIColor? = nil)
}
 
// Button
 
final class LiquidGlassButton: UIButton {
 
    // Public
 
    var style: LiquidGlassStyle = .prominent {
        didSet { applyStyle() }
    }
 
    // Corner radius. Defaults to half the height (pill) — set explicitly for cards.
    var glassCornerRadius: CGFloat? {
        didSet { setNeedsLayout() }
    }
 
    // Subviews
 
    private let blurView: UIVisualEffectView = {
        let v = UIVisualEffectView(effect: UIBlurEffect(style: .systemUltraThinMaterial))
        v.isUserInteractionEnabled = false
        v.clipsToBounds = true
        return v
    }()
 
    // A thin top-weighted highlight that fakes a specular edge.
    private let highlightLayer = CAGradientLayer()
 
    // A 1pt gradient stroke around the edge — the thing that sells the "glass rim".
    private let borderLayer = CAGradientLayer()
    private let borderMaskLayer = CAShapeLayer()
 
    // Tint wash on top of the blur (used by .prominent and .tinted).
    private let tintOverlay = UIView()
 
    // Init
 
    init(style: LiquidGlassStyle = .prominent) {
        self.style = style
        super.init(frame: .zero)
        commonInit()
    }
 
    required init?(coder: NSCoder) {
        super.init(coder: coder)
        commonInit()
    }
 
    private func commonInit() {
        // Order matters: blur at the back, tint wash, highlight, then the label/image
        // which UIButton manages itself (we don't touch titleLabel/imageView hierarchy).
        insertSubview(blurView, at: 0)
        blurView.contentView.addSubview(tintOverlay)
        tintOverlay.isUserInteractionEnabled = false
        tintOverlay.layer.addSublayer(highlightLayer)
        layer.addSublayer(borderLayer)
 
        // Soft drop shadow gives the "floating above content" feel.
        layer.shadowColor = UIColor.black.cgColor
        layer.shadowOffset = CGSize(width: 0, height: 6)
        layer.shadowRadius = 14
        layer.shadowOpacity = 0.18
        layer.masksToBounds = false
 
        // Default content — override via .setTitle / .setTitleColor as usual.
        titleLabel?.font = .systemFont(ofSize: 17, weight: .semibold)
        setTitleColor(.label, for: .normal)
        contentEdgeInsets = UIEdgeInsets(top: 14, left: 22, bottom: 14, right: 22)
 
        applyStyle()
    }
 
    // Layout
 
    override func layoutSubviews() {
        super.layoutSubviews()
 
        let radius = glassCornerRadius ?? (bounds.height / 2)
 
        blurView.frame = bounds
        blurView.layer.cornerRadius = radius
        tintOverlay.frame = bounds
        tintOverlay.layer.cornerRadius = radius
        tintOverlay.layer.masksToBounds = true
 
        // Top-weighted highlight: brighter at the top third, fades out below.
        highlightLayer.frame = CGRect(x: 0, y: 0, width: bounds.width, height: bounds.height * 0.55)
        highlightLayer.cornerRadius = radius
 
        // Gradient border via a masked CAShapeLayer stroke.
        borderLayer.frame = bounds
        borderLayer.cornerRadius = radius
 
        let borderPath = UIBezierPath(roundedRect: bounds.insetBy(dx: 0.5, dy: 0.5),
                                      cornerRadius: radius - 0.5)
        borderMaskLayer.path = borderPath.cgPath
        borderMaskLayer.lineWidth = 1
        borderMaskLayer.strokeColor = UIColor.white.cgColor
        borderMaskLayer.fillColor = UIColor.clear.cgColor
        borderLayer.mask = borderMaskLayer
 
        layer.shadowPath = UIBezierPath(roundedRect: bounds, cornerRadius: radius).cgPath
    }
 
    // Styling
 
    private func applyStyle() {
        switch style {
        case .prominent:
            blurView.effect = UIBlurEffect(style: .systemThinMaterial)
            tintOverlay.backgroundColor = UIColor.white.withAlphaComponent(0.18)
            setTitleColor(.label, for: .normal)
            layer.shadowOpacity = 0.22
 
        case .subtle:
            blurView.effect = UIBlurEffect(style: .systemUltraThinMaterial)
            tintOverlay.backgroundColor = UIColor.white.withAlphaComponent(0.06)
            setTitleColor(.label, for: .normal)
            layer.shadowOpacity = 0.12
 
        case .tinted(let color, let textColor):
            blurView.effect = UIBlurEffect(style: .systemThinMaterial)
            tintOverlay.backgroundColor = color.withAlphaComponent(0.35)
            // Explicit text color wins; otherwise pick whatever reads on the tint.
            setTitleColor(textColor ?? Self.readableTitleColor(on: color), for: .normal)
            layer.shadowOpacity = 0.25
        }
 
        // Highlight gradient: stronger top, invisible bottom. Slightly warmer on tinted.
        let topAlpha: CGFloat = (style == .prominent) ? 0.55 : 0.42
        highlightLayer.colors = [
            UIColor.white.withAlphaComponent(topAlpha).cgColor,
            UIColor.white.withAlphaComponent(0.0).cgColor
        ]
        highlightLayer.locations = [0.0, 1.0]
        highlightLayer.startPoint = CGPoint(x: 0.5, y: 0.0)
        highlightLayer.endPoint = CGPoint(x: 0.5, y: 1.0)
 
        // Border gradient: bright top-left to faint bottom-right — mimics a lit rim.
        borderLayer.colors = [
            UIColor.white.withAlphaComponent(0.9).cgColor,
            UIColor.white.withAlphaComponent(0.25).cgColor,
            UIColor.white.withAlphaComponent(0.5).cgColor
        ]
        borderLayer.locations = [0.0, 0.5, 1.0]
        borderLayer.startPoint = CGPoint(x: 0.0, y: 0.0)
        borderLayer.endPoint = CGPoint(x: 1.0, y: 1.0)
    }
 
    private static func readableTitleColor(on background: UIColor) -> UIColor {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        background.getRed(&r, green: &g, blue: &b, alpha: &a)
        let luma = 0.299 * r + 0.587 * g + 0.114 * b
        return luma > 0.6 ? .black : .white
    }
 
    // Interaction
 
    override var isHighlighted: Bool {
        didSet { animatePress(pressed: isHighlighted) }
    }
 
    override var isEnabled: Bool {
        didSet {
            UIView.animate(withDuration: 0.2) {
                self.alpha = self.isEnabled ? 1.0 : 0.5
            }
        }
    }
 
    private func animatePress(pressed: Bool) {
        // Scale + slight brightness bump. Spring curve = Apple feel.
        UIView.animate(withDuration: pressed ? 0.12 : 0.28,
                       delay: 0,
                       usingSpringWithDamping: pressed ? 1.0 : 0.55,
                       initialSpringVelocity: 0,
                       options: [.allowUserInteraction, .beginFromCurrentState],
                       animations: {
            self.transform = pressed ? CGAffineTransform(scaleX: 0.96, y: 0.96) : .identity
            self.tintOverlay.alpha = pressed ? 1.25 : 1.0  // slight "lift under finger"
        })
    }
 
    // Interface Builder support
    //
    // IB can't encode enums directly, so we expose String proxies. Set
    // "User Defined Runtime Attributes" on the button in the Identity Inspector:
    //   Key Path: ibStyle         Type: String   Value: "prominent" | "subtle" | "tinted"
    //   Key Path: ibTintHex       Type: String   Value: "#FF3B30"   (tinted only)
    //   Key Path: ibTextColorHex  Type: String   Value: "#FFFFFF"   (tinted only, optional)
 
    @objc var ibStyle: String = "prominent" {
        didSet { rebuildStyleFromIB() }
    }
    @objc var ibTintHex: String = "" {
        didSet { rebuildStyleFromIB() }
    }
    @objc var ibTextColorHex: String = "" {
        didSet { rebuildStyleFromIB() }
    }
 
    private func rebuildStyleFromIB() {
        switch ibStyle.lowercased() {
        case "subtle":
            style = .subtle
        case "tinted":
            let tint = UIColor(hex: ibTintHex) ?? .systemBlue
            let text = UIColor(hex: ibTextColorHex)   // nil if empty/invalid -> auto-contrast
            style = .tinted(tint, textColor: text)
        default:
            style = .prominent
        }
    }
}
 
// UIColor hex helper
 
private extension UIColor {
    convenience init?(hex: String) {
        var s = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.hasPrefix("#") { s.removeFirst() }
        guard s.count == 6, let v = UInt32(s, radix: 16) else { return nil }
        self.init(
            red:   CGFloat((v & 0xFF0000) >> 16) / 255,
            green: CGFloat((v & 0x00FF00) >> 8)  / 255,
            blue:  CGFloat( v & 0x0000FF)        / 255,
            alpha: 1
        )
    }
}
