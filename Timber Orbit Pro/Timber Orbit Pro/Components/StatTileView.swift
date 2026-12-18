//
//  StatTileView.swift
//  Timber Orbit Pro
//

import UIKit

/// Glossy 3D icon badge: gradient disc with a lip, gloss and an SF Symbol.
final class IconBadgeView: UIView {
    private let lip: GradientView
    private let face: GradientView
    private let gloss = GlossLayer()
    private let icon = UIImageView()
    private let symbolName: String
    private let pointScale: CGFloat

    init(icon: String, colors: [UIColor], pointScale: CGFloat = 0.46) {
        symbolName = icon
        self.pointScale = pointScale
        lip = GradientView(colors: colors.map { $0.darker(0.45) })
        face = GradientView(colors: colors)
        super.init(frame: .zero)
        isUserInteractionEnabled = false
        addSubview(lip)
        addSubview(face)
        face.clipsToBounds = true
        face.layer.addSublayer(gloss)
        self.icon.tintColor = .white
        self.icon.contentMode = .center
        face.addSubview(self.icon)
        layer.shadowColor = UIColor.black.cgColor
        layer.shadowOpacity = 0.3
        layer.shadowRadius = 4
        layer.shadowOffset = CGSize(width: 0, height: 3)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func layoutSubviews() {
        super.layoutSubviews()
        let depth = max(2, bounds.height * 0.07)
        let faceRect = CGRect(x: 0, y: 0, width: bounds.width, height: bounds.height - depth)
        let radius = min(faceRect.width, faceRect.height) / 2
        lip.frame = faceRect.offsetBy(dx: 0, dy: depth)
        face.frame = faceRect
        lip.layer.cornerRadius = radius
        face.layer.cornerRadius = radius
        lip.layer.cornerCurve = .continuous
        face.layer.cornerCurve = .continuous
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        gloss.frame = face.bounds
        gloss.cornerRadiusForGloss = radius
        CATransaction.commit()
        icon.frame = face.bounds
        icon.image = UIImage.symbol(symbolName, size: faceRect.height * pointScale, weight: .heavy)
        layer.shadowPath = UIBezierPath(roundedRect: lip.frame, cornerRadius: radius).cgPath
    }
}

/// Compact raised stat tile: glossy icon badge beside a big number and a caption.
final class StatTileView: GlassCardView {
    let badge: IconBadgeView
    let valueLabel = UILabel.make(font: Theme.number(19, .heavy), color: Theme.ink)
    let captionLabel = UILabel.make(font: Theme.rounded(10, .heavy), color: Theme.inkSoft)

    init(icon: String, colors: [UIColor], caption: String) {
        badge = IconBadgeView(icon: icon, colors: colors)
        super.init(skin: .landscapeBoard)
        framePoints = 6
        captionLabel.text = caption.uppercased()
        valueLabel.text = "0"
        let texts = UIStackView(arrangedSubviews: [valueLabel, captionLabel])
        texts.axis = .vertical
        texts.spacing = -1
        contentView.addAutoLayout(badge, texts)
        NSLayoutConstraint.activate([
            badge.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 6),
            badge.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            badge.widthAnchor.constraint(equalToConstant: 32),
            badge.heightAnchor.constraint(equalToConstant: 34),
            texts.leadingAnchor.constraint(equalTo: badge.trailingAnchor, constant: 10),
            texts.trailingAnchor.constraint(lessThanOrEqualTo: contentView.trailingAnchor, constant: -8),
            texts.centerYAnchor.constraint(equalTo: contentView.centerYAnchor)
        ])
        isAccessibilityElement = true
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func setValue(_ text: String) {
        valueLabel.text = text
        accessibilityLabel = "\(captionLabel.text?.capitalized ?? ""): \(text)"
    }
}

/// Small capsule showing the crystal balance.
final class CrystalPillView: GlassCardView {
    private let icon = IconBadgeView(icon: "diamond.fill", colors: Theme.mint.map { $0.darker(0.12) }, pointScale: 0.55)
    let label = UILabel.make(font: Theme.number(15, .heavy), color: Theme.ink)

    init() {
        super.init(skin: .topBar)
        contentView.addAutoLayout(icon, label)
        NSLayoutConstraint.activate([
            icon.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 7),
            icon.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            icon.widthAnchor.constraint(equalToConstant: 24),
            icon.heightAnchor.constraint(equalToConstant: 25),
            label.leadingAnchor.constraint(equalTo: icon.trailingAnchor, constant: 6),
            label.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),
            label.centerYAnchor.constraint(equalTo: contentView.centerYAnchor)
        ])
        heightAnchor.constraint(equalToConstant: 38).isActive = true
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func setCrystals(_ crystals: Int) {
        let text = Format.count(crystals)
        if label.text != text {
            label.text = text
        }
    }
}

/// Screen title row: a raised back button, heavy rounded title, optional subtitle,
/// and a crystal pill on the right.
final class ScreenHeaderView: UIView {
    let backButton = DepthButton(title: nil, icon: "chevron.left", shape: .circle, iconSize: 16)
    let titleLabel = UILabel.make(font: Theme.title(26))
    let subtitleLabel = UILabel.make(font: Theme.rounded(13, .semibold), color: Theme.caption)
    let crystalPill = CrystalPillView()
    let accessoryStack = UIStackView()

    /// Called by the back button (Home).
    var onBack: (() -> Void)? {
        didSet { backButton.onTap = onBack }
    }

    init(title: String, subtitle: String? = nil) {
        super.init(frame: .zero)
        titleLabel.text = title
        subtitleLabel.text = subtitle
        subtitleLabel.isHidden = subtitle == nil
        backButton.accessibilityLabel = "Back to Home"
        let titles = UIStackView(arrangedSubviews: [titleLabel, subtitleLabel])
        titles.axis = .vertical
        titles.spacing = 0
        accessoryStack.axis = .horizontal
        accessoryStack.spacing = 8
        accessoryStack.alignment = .center
        accessoryStack.addArrangedSubview(crystalPill)
        addAutoLayout(backButton, titles, accessoryStack)
        NSLayoutConstraint.activate([
            backButton.leadingAnchor.constraint(equalTo: leadingAnchor),
            backButton.centerYAnchor.constraint(equalTo: centerYAnchor),
            backButton.widthAnchor.constraint(equalToConstant: 48),
            backButton.heightAnchor.constraint(equalToConstant: 48),
            titles.leadingAnchor.constraint(equalTo: backButton.trailingAnchor, constant: 12),
            titles.centerYAnchor.constraint(equalTo: centerYAnchor),
            accessoryStack.trailingAnchor.constraint(equalTo: trailingAnchor),
            accessoryStack.centerYAnchor.constraint(equalTo: centerYAnchor),
            titles.trailingAnchor.constraint(lessThanOrEqualTo: accessoryStack.leadingAnchor, constant: -12)
        ])
        titleLabel.setContentCompressionResistancePriority(.required, for: .horizontal)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
}
