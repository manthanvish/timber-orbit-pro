//
//  UIKit+Helpers.swift
//  Timber Orbit Pro
//

import UIKit
import simd

// MARK: - Colour helpers

extension UIColor {
    convenience init(hex: UInt32, alpha: CGFloat = 1) {
        self.init(red: CGFloat((hex >> 16) & 0xFF) / 255,
                  green: CGFloat((hex >> 8) & 0xFF) / 255,
                  blue: CGFloat(hex & 0xFF) / 255,
                  alpha: alpha)
    }

    /// Same hue, lower brightness. Used for the "lip" under raised buttons.
    func darker(_ amount: CGFloat = 0.35) -> UIColor {
        var h: CGFloat = 0, s: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        guard getHue(&h, saturation: &s, brightness: &b, alpha: &a) else { return self }
        return UIColor(hue: h, saturation: min(1, s * 1.08), brightness: b * (1 - amount), alpha: a)
    }

    func mixed(with other: UIColor, _ t: CGFloat) -> UIColor {
        var r1: CGFloat = 0, g1: CGFloat = 0, b1: CGFloat = 0, a1: CGFloat = 0
        var r2: CGFloat = 0, g2: CGFloat = 0, b2: CGFloat = 0, a2: CGFloat = 0
        getRed(&r1, green: &g1, blue: &b1, alpha: &a1)
        other.getRed(&r2, green: &g2, blue: &b2, alpha: &a2)
        return UIColor(red: r1 + (r2 - r1) * t, green: g1 + (g2 - g1) * t,
                       blue: b1 + (b2 - b1) * t, alpha: a1 + (a2 - a1) * t)
    }

    /// Linear RGB-ish vector for SceneKit vertex colours.
    var vec: SIMD3<Float> {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        getRed(&r, green: &g, blue: &b, alpha: &a)
        return SIMD3(Float(r), Float(g), Float(b))
    }
}

// MARK: - Layout helpers

extension UIView {
    /// Adds `subview` with Auto Layout enabled.
    func addAutoLayout(_ subviews: UIView...) {
        for v in subviews {
            v.translatesAutoresizingMaskIntoConstraints = false
            addSubview(v)
        }
    }

    func pinEdges(to other: UIView, insets: UIEdgeInsets = .zero) {
        translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            leadingAnchor.constraint(equalTo: other.leadingAnchor, constant: insets.left),
            trailingAnchor.constraint(equalTo: other.trailingAnchor, constant: -insets.right),
            topAnchor.constraint(equalTo: other.topAnchor, constant: insets.top),
            bottomAnchor.constraint(equalTo: other.bottomAnchor, constant: -insets.bottom)
        ])
    }

    func center(in other: UIView) {
        translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            centerXAnchor.constraint(equalTo: other.centerXAnchor),
            centerYAnchor.constraint(equalTo: other.centerYAnchor)
        ])
    }
}

// MARK: - Depth effects

enum Motion {
    /// Tilt and parallax switch off and flips become fades when Reduce Motion is on.
    static var reduced: Bool { UIAccessibility.isReduceMotionEnabled }
}

extension CATransform3D {
    /// Identity with perspective (m34 = −1/800).
    static func perspective(_ distance: CGFloat = 800) -> CATransform3D {
        var t = CATransform3DIdentity
        t.m34 = -1 / distance
        return t
    }
}

extension UIView {
    /// Gyro parallax: ±`shift` pt and ±`tiltDegrees` as the phone moves.
    func addParallax(shift: CGFloat = 10, tiltDegrees: CGFloat = 4) {
        motionEffects.forEach { removeMotionEffect($0) }
        guard !Motion.reduced else { return }
        let x = UIInterpolatingMotionEffect(keyPath: "center.x", type: .tiltAlongHorizontalAxis)
        x.minimumRelativeValue = -shift
        x.maximumRelativeValue = shift
        let y = UIInterpolatingMotionEffect(keyPath: "center.y", type: .tiltAlongVerticalAxis)
        y.minimumRelativeValue = -shift
        y.maximumRelativeValue = shift
        var effects: [UIMotionEffect] = [x, y]
        if tiltDegrees > 0 {
            let a = tiltDegrees * .pi / 180
            let tilt = UIInterpolatingMotionEffect(keyPath: "layer.transform", type: .tiltAlongHorizontalAxis)
            tilt.minimumRelativeValue = NSValue(caTransform3D: CATransform3DRotate(.perspective(), -a, 0, 1, 0))
            tilt.maximumRelativeValue = NSValue(caTransform3D: CATransform3DRotate(.perspective(), a, 0, 1, 0))
            effects.append(tilt)
        }
        let group = UIMotionEffectGroup()
        group.motionEffects = effects
        addMotionEffect(group)
    }

    /// Perspective tilt toward a normalised point (−1…1 on each axis), up to `maxDegrees`.
    func applyTilt(x: CGFloat, y: CGFloat, maxDegrees: CGFloat = 8) {
        guard !Motion.reduced else { return }
        let a = maxDegrees * .pi / 180
        var t = CATransform3D.perspective()
        t = CATransform3DRotate(t, x * a, 0, 1, 0)
        t = CATransform3DRotate(t, -y * a, 1, 0, 0)
        layer.transform = t
    }

    func resetTilt() {
        let reset = { self.layer.transform = CATransform3DIdentity }
        UIView.animate(withDuration: 0.45, delay: 0, usingSpringWithDamping: 0.6,
                       initialSpringVelocity: 0.3, options: [.allowUserInteraction, .beginFromCurrentState],
                       animations: reset)
    }

    func shake() {
        let animation = CAKeyframeAnimation(keyPath: "transform.translation.x")
        animation.values = [0, -8, 8, -6, 6, -3, 3, 0]
        animation.duration = 0.4
        layer.add(animation, forKey: "shake")
    }

    /// A short scale "pop" used when values change.
    func pop(scale: CGFloat = 1.15) {
        guard !Motion.reduced else { return }
        UIView.animate(withDuration: 0.12, animations: {
            self.transform = CGAffineTransform(scaleX: scale, y: scale)
        }, completion: { _ in
            UIView.animate(withDuration: 0.35, delay: 0, usingSpringWithDamping: 0.45,
                           initialSpringVelocity: 0.5, options: [], animations: {
                self.transform = .identity
            })
        })
    }
}

// MARK: - Labels

extension UILabel {
    static func make(_ text: String = "", font: UIFont, color: UIColor = Theme.text,
                     alignment: NSTextAlignment = .natural, lines: Int = 1) -> UILabel {
        let label = UILabel()
        label.text = text
        label.font = font
        label.textColor = color
        label.textAlignment = alignment
        label.numberOfLines = lines
        label.adjustsFontSizeToFitWidth = lines == 1
        label.minimumScaleFactor = 0.6
        return label
    }
}

extension UIImage {
    static func symbol(_ name: String, size: CGFloat, weight: UIImage.SymbolWeight = .bold) -> UIImage? {
        UIImage(systemName: name, withConfiguration: UIImage.SymbolConfiguration(pointSize: size, weight: weight))
    }

    /// Downscaled copy (keeps aspect ratio) for compact JPEG storage.
    func resized(maxWidth: CGFloat) -> UIImage {
        guard size.width > maxWidth else { return self }
        let scale = maxWidth / size.width
        let target = CGSize(width: maxWidth, height: (size.height * scale).rounded())
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: target, format: format).image { _ in
            draw(in: CGRect(origin: .zero, size: target))
        }
    }
}

// MARK: - Formatting

func clamp<T: Comparable>(_ value: T, _ lower: T, _ upper: T) -> T {
    min(max(value, lower), upper)
}

enum Format {
    static func time(_ seconds: Double) -> String {
        let s = max(0, Int(seconds.rounded(.down)))
        return String(format: "%d:%02d", s / 60, s % 60)
    }

    static func percent(_ value: Double) -> String {
        "\(Int((value * 100).rounded()))%"
    }

    private static let decimal: NumberFormatter = {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        return f
    }()

    static func count(_ value: Int) -> String {
        decimal.string(from: NSNumber(value: value)) ?? "\(value)"
    }

    static let date: DateFormatter = {
        let f = DateFormatter()
        f.dateStyle = .medium
        f.timeStyle = .short
        return f
    }()
}

// MARK: - View controller helpers

extension UIViewController {
    /// The app's root container (side rail + screens), if this controller lives inside it.
    var rootController: RootViewController? {
        var current: UIViewController? = self
        while let c = current {
            if let root = c as? RootViewController { return root }
            current = c.parent ?? c.presentingViewController
        }
        return nil
    }
}
