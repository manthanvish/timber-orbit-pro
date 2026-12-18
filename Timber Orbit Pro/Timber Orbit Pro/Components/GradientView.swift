//
//  GradientView.swift
//  Timber Orbit Pro
//

import UIKit

/// A view backed by a CAGradientLayer.
class GradientView: UIView {
    override class var layerClass: AnyClass { CAGradientLayer.self }
    var gradientLayer: CAGradientLayer { layer as! CAGradientLayer }

    var colors: [UIColor] = [] {
        didSet { applyColors() }
    }

    init(colors: [UIColor], diagonal: Bool = true) {
        super.init(frame: .zero)
        self.colors = colors
        applyColors()
        isUserInteractionEnabled = false
        if diagonal {
            gradientLayer.startPoint = CGPoint(x: 0, y: 0)
            gradientLayer.endPoint = CGPoint(x: 1, y: 1)
        } else {
            gradientLayer.startPoint = CGPoint(x: 0, y: 0)
            gradientLayer.endPoint = CGPoint(x: 1, y: 0)
        }
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    private func applyColors() {
        gradientLayer.colors = colors.map { $0.cgColor }
    }
}

/// Soft white gloss on the top half plus a 1 pt bevel highlight. Add as a sublayer of a face.
final class GlossLayer: CALayer {
    private let gloss = CAGradientLayer()
    private let highlight = CAGradientLayer()
    var cornerRadiusForGloss: CGFloat = 0 { didSet { setNeedsLayout() } }

    override init() {
        super.init()
        gloss.colors = [UIColor(white: 1, alpha: 0.30).cgColor, UIColor(white: 1, alpha: 0.0).cgColor]
        gloss.startPoint = CGPoint(x: 0.5, y: 0)
        gloss.endPoint = CGPoint(x: 0.5, y: 1)
        highlight.colors = [UIColor(white: 1, alpha: 0).cgColor,
                            UIColor(white: 1, alpha: 0.35).cgColor,
                            UIColor(white: 1, alpha: 0).cgColor]
        highlight.startPoint = CGPoint(x: 0, y: 0.5)
        highlight.endPoint = CGPoint(x: 1, y: 0.5)
        addSublayer(gloss)
        addSublayer(highlight)
    }

    override init(layer: Any) { super.init(layer: layer) }
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func layoutSublayers() {
        super.layoutSublayers()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        gloss.frame = CGRect(x: 0, y: 0, width: bounds.width, height: bounds.height * 0.5)
        gloss.cornerRadius = min(cornerRadiusForGloss, gloss.frame.height)
        gloss.maskedCorners = [.layerMinXMinYCorner, .layerMaxXMinYCorner]
        let inset = min(cornerRadiusForGloss, bounds.width / 2) * 0.6
        highlight.frame = CGRect(x: inset, y: 0.5, width: max(0, bounds.width - inset * 2), height: 1)
        CATransaction.commit()
    }
}

/// Soft radial halo, used behind the Home planet.
final class RadialGlowView: UIView {
    override class var layerClass: AnyClass { CAGradientLayer.self }
    private var gradient: CAGradientLayer { layer as! CAGradientLayer }

    var color: UIColor = Theme.sprout[0] {
        didSet { applyColor() }
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        gradient.type = .radial
        gradient.startPoint = CGPoint(x: 0.5, y: 0.5)
        gradient.endPoint = CGPoint(x: 1, y: 1)
        gradient.locations = [0, 0.45, 1]
        applyColor()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    private func applyColor() {
        gradient.colors = [color.withAlphaComponent(0.5).cgColor,
                           color.withAlphaComponent(0.16).cgColor,
                           color.withAlphaComponent(0).cgColor]
    }
}

/// Full-screen background drawn from the `bg` asset (aspect-filled), drifting
/// gently with the phone unless `parallax` is false.
final class SpaceBackgroundView: UIView {
    private let imageView = UIImageView(image: Theme.backgroundImage)

    init(parallax: Bool = true) {
        super.init(frame: .zero)
        backgroundColor = Theme.spaceBase
        clipsToBounds = true
        isUserInteractionEnabled = false
        imageView.contentMode = .scaleAspectFill
        addSubview(imageView)
        if parallax { imageView.addParallax(shift: 14, tiltDegrees: 0) }
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func layoutSubviews() {
        super.layoutSubviews()
        // Bleed past the edges so parallax never shows a gap.
        imageView.frame = bounds.insetBy(dx: -20, dy: -20)
    }
}
