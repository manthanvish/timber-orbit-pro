//
//  GlassCardView.swift
//  Timber Orbit Pro
//
//  A card container. By default it is "glass": ultra-thin dark blur, 8% white
//  fill, 1 pt border at 14% white, 22 pt continuous corners and two layered
//  elevation shadows. Pass a `skin` to draw one of the asset boards (or the
//  yellow top bar) instead; content is then laid out inside the board's frame.
//

import UIKit

class GlassCardView: UIView {
    /// Add your content here.
    let contentView = UIView()

    /// The asset drawn behind the content, if any.
    let skin: SkinAsset?

    private let blurView = UIVisualEffectView(effect: UIBlurEffect(style: .systemUltraThinMaterialDark))
    private let fillView = UIView()
    private let ambientShadow = CALayer()
    private let highlight = CAGradientLayer()
    private var skinView: SkinView?
    private var contentConstraints: [NSLayoutConstraint] = []

    /// Corner radius of the glass card (skinned boards use the art's own corners).
    var cornerRadius: CGFloat = Theme.cornerRadius {
        didSet { setNeedsLayout() }
    }

    private let fillAlpha: CGFloat = 0.08

    /// Board frame thickness on screen (skinned boards only).
    var framePoints: CGFloat = 7 {
        didSet {
            skinView?.framePoints = framePoints
            setNeedsLayout()
        }
    }

    init(skin: SkinAsset? = nil) {
        self.skin = skin
        super.init(frame: .zero)
        if let skin = skin {
            setupSkin(skin)
        } else {
            setupGlass()
        }
        updateShadows()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    private func setupGlass() {
        backgroundColor = .clear
        layer.insertSublayer(ambientShadow, at: 0)

        blurView.clipsToBounds = true
        blurView.layer.cornerCurve = .continuous
        blurView.layer.borderWidth = 1
        blurView.layer.borderColor = UIColor(white: 1, alpha: 0.14).cgColor
        addSubview(blurView)
        // Auto Layout all the way down, so a card can size itself from its content.
        blurView.pinEdges(to: self)

        fillView.backgroundColor = UIColor(white: 1, alpha: fillAlpha)
        blurView.contentView.addSubview(fillView)
        fillView.pinEdges(to: blurView.contentView)

        highlight.colors = [UIColor(white: 1, alpha: 0).cgColor,
                            UIColor(white: 1, alpha: 0.35).cgColor,
                            UIColor(white: 1, alpha: 0).cgColor]
        highlight.startPoint = CGPoint(x: 0, y: 0.5)
        highlight.endPoint = CGPoint(x: 1, y: 0.5)
        blurView.contentView.layer.addSublayer(highlight)

        blurView.contentView.addSubview(contentView)
        contentView.pinEdges(to: blurView.contentView)
    }

    private func setupSkin(_ skin: SkinAsset) {
        backgroundColor = .clear
        let art = SkinView(skin, framePoints: framePoints)
        skinView = art
        addSubview(art)
        art.pinEdges(to: self)

        addSubview(contentView)
        contentView.translatesAutoresizingMaskIntoConstraints = false
        contentConstraints = [
            contentView.topAnchor.constraint(equalTo: topAnchor),
            contentView.leadingAnchor.constraint(equalTo: leadingAnchor),
            contentView.trailingAnchor.constraint(equalTo: trailingAnchor),
            contentView.bottomAnchor.constraint(equalTo: bottomAnchor)
        ]
        NSLayoutConstraint.activate(contentConstraints)
        applySkinInsets(for: CGSize(width: 300, height: skin == .topBar ? 52 : 200))
    }

    /// Keeps content inside the board's cream area (or the bar's yellow face).
    private func applySkinInsets(for size: CGSize) {
        guard let skin = skin, contentConstraints.count == 4 else { return }
        var insets = skin.contentInsets(for: size, framePoints: framePoints)
        if skin == .topBar {
            // Content may run into the round ends; only the vertical offset matters.
            insets.left = 0
            insets.right = 0
        }
        let values = [insets.top, insets.left, -insets.right, -insets.bottom].map { ($0 * 2).rounded() / 2 }
        for (c, v) in zip(contentConstraints, values) where abs(c.constant - v) > 0.25 {
            c.constant = v
        }
    }

    private func updateShadows() {
        layer.shadowColor = UIColor.black.cgColor
        if skin != nil {
            // The boards carry their own rim; a soft drop shadow lifts them off space.
            layer.shadowOffset = CGSize(width: 0, height: 6)
            layer.shadowRadius = 8
            layer.shadowOpacity = skin == .topBar ? 0 : 0.28
            return
        }
        // Key shadow: 8 pt down, 20 pt blur, 30% black.
        layer.shadowOffset = CGSize(width: 0, height: 8)
        layer.shadowRadius = 10
        layer.shadowOpacity = 0.3
        // Ambient shadow: 2 pt down, 4 pt blur, 20% black.
        ambientShadow.shadowColor = UIColor.black.cgColor
        ambientShadow.shadowOffset = CGSize(width: 0, height: 2)
        ambientShadow.shadowRadius = 2
        ambientShadow.shadowOpacity = 0.2
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        if let skin = skin {
            applySkinInsets(for: bounds.size)
            let s = skin.scale(for: bounds.size, framePoints: framePoints)
            let radius = min(250 / s, bounds.height / 2, bounds.width / 2)
            layer.shadowPath = UIBezierPath(roundedRect: bounds.insetBy(dx: 2, dy: 2), cornerRadius: radius).cgPath
            return
        }
        let radius = min(cornerRadius, bounds.height / 2, bounds.width / 2)
        blurView.layer.cornerRadius = radius
        let path = UIBezierPath(roundedRect: bounds, cornerRadius: radius).cgPath
        layer.shadowPath = path
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        ambientShadow.frame = bounds
        ambientShadow.shadowPath = path
        let inset = radius * 0.8
        highlight.frame = CGRect(x: inset, y: 0, width: max(0, bounds.width - inset * 2), height: 1)
        CATransaction.commit()
    }
}
