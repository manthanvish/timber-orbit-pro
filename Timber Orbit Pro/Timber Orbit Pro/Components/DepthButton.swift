//
//  DepthButton.swift
//  Timber Orbit Pro
//
//  Raised button drawn with the asset art: the glossy blue `button` pill, or
//  `iconCircle` for round buttons. On tap it squashes and springs back.
//

import UIKit

class DepthButton: UIControl {
    enum Shape {
        /// `button` pill art.
        case pill
        /// `iconCircle` art, kept square and centred.
        case circle
    }

    let titleLabel = UILabel()
    let iconView = UIImageView()
    private let art: SkinView
    /// Holds the icon and title, sized to the art's coloured face.
    private let face = UIView()
    private let stack = UIStackView()

    var onTap: (() -> Void)?

    /// When false, a press just darkens the art instantly (no squash or spring).
    var animatesPress = true
    /// Set false when `onTap` gives its own sound and haptic (Plant, Drop, Buy),
    /// so the two don't play on top of each other.
    var playsTapFeedback = true

    /// Faded look for "not available yet" (e.g. can't afford), still tappable.
    var dimmed = false {
        didSet { updateAlpha() }
    }

    var title: String? {
        get { titleLabel.text }
        set {
            titleLabel.text = newValue
            titleLabel.isHidden = (newValue ?? "").isEmpty
            invalidateIntrinsicContentSize()
        }
    }

    /// Icon beside (horizontal) or above (vertical) the title.
    var contentAxis: NSLayoutConstraint.Axis {
        get { stack.axis }
        set {
            stack.axis = newValue
            stack.spacing = newValue == .vertical ? 1 : 6
        }
    }

    func setIcon(_ name: String?, size: CGFloat? = nil) {
        if let name = name {
            iconView.image = UIImage.symbol(name, size: size ?? titleLabel.font.pointSize * 0.95, weight: .heavy)
            iconView.isHidden = false
        } else {
            iconView.image = nil
            iconView.isHidden = true
        }
        invalidateIntrinsicContentSize()
    }

    init(title: String?, icon: String? = nil, shape: Shape = .pill, fontSize: CGFloat = 17, iconSize: CGFloat? = nil) {
        art = SkinView(shape == .circle ? .iconCircle : .button)
        super.init(frame: .zero)
        addSubview(art)
        face.isUserInteractionEnabled = false
        addSubview(face)

        let textShadow = UIColor(hex: 0x0B2A6B).cgColor
        titleLabel.font = Theme.rounded(fontSize, .bold)
        titleLabel.textColor = .white
        titleLabel.textAlignment = .center
        titleLabel.adjustsFontSizeToFitWidth = true
        titleLabel.minimumScaleFactor = 0.6
        titleLabel.layer.shadowColor = textShadow
        titleLabel.layer.shadowOpacity = 0.55
        titleLabel.layer.shadowRadius = 1.5
        titleLabel.layer.shadowOffset = CGSize(width: 0, height: 1)
        iconView.tintColor = .white
        iconView.contentMode = .scaleAspectFit
        iconView.setContentHuggingPriority(.required, for: .horizontal)
        iconView.layer.shadowColor = textShadow
        iconView.layer.shadowOpacity = 0.45
        iconView.layer.shadowRadius = 1.5
        iconView.layer.shadowOffset = CGSize(width: 0, height: 1)

        stack.axis = .horizontal
        stack.spacing = 6
        stack.alignment = .center
        stack.isUserInteractionEnabled = false
        stack.addArrangedSubview(iconView)
        stack.addArrangedSubview(titleLabel)
        face.addAutoLayout(stack)
        NSLayoutConstraint.activate([
            stack.centerXAnchor.constraint(equalTo: face.centerXAnchor),
            stack.centerYAnchor.constraint(equalTo: face.centerYAnchor),
            stack.leadingAnchor.constraint(greaterThanOrEqualTo: face.leadingAnchor, constant: 8),
            stack.trailingAnchor.constraint(lessThanOrEqualTo: face.trailingAnchor, constant: -8)
        ])

        self.title = title
        if let icon = icon {
            setIcon(icon, size: iconSize ?? fontSize * 0.95)
        } else {
            setIcon(nil)
        }

        addTarget(self, action: #selector(handleTap), for: .touchUpInside)
        isAccessibilityElement = true
        accessibilityTraits = .button
        accessibilityLabel = title
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override var intrinsicContentSize: CGSize {
        let fit = stack.systemLayoutSizeFitting(UIView.layoutFittingCompressedSize)
        return CGSize(width: fit.width + 36, height: 50)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        var frame = bounds
        if art.asset == .iconCircle {
            let side = min(bounds.width, bounds.height)
            frame = CGRect(x: bounds.midX - side / 2, y: bounds.midY - side / 2, width: side, height: side)
        }
        art.frame = frame
        // Centre the label on the coloured face, not the glow around it.
        let insets = art.asset.contentInsets(for: frame.size, framePoints: 7)
        face.frame = CGRect(x: frame.minX, y: frame.minY + insets.top,
                            width: frame.width, height: frame.height - insets.top - insets.bottom)
    }

    override var isHighlighted: Bool {
        didSet {
            guard oldValue != isHighlighted else { return }
            let pressed = isHighlighted
            guard animatesPress else {
                art.alpha = pressed ? 0.8 : 1
                return
            }
            UIView.animate(withDuration: pressed ? 0.08 : 0.4, delay: 0,
                           usingSpringWithDamping: pressed ? 1 : 0.45,
                           initialSpringVelocity: pressed ? 0 : 0.9,
                           options: [.allowUserInteraction, .beginFromCurrentState]) {
                self.transform = pressed ? CGAffineTransform(scaleX: 0.93, y: 0.9) : .identity
                self.art.alpha = pressed ? 0.88 : 1
            }
        }
    }

    override var isEnabled: Bool {
        didSet { updateAlpha() }
    }

    private func updateAlpha() {
        alpha = (isEnabled ? 1 : 0.45) * (dimmed ? 0.6 : 1)
    }

    @objc private func handleTap() {
        if playsTapFeedback {
            Haptics.tap()
            AudioManager.shared.play(.tap)
        }
        onTap?()
    }
}

/// Compact chip used for filters and options, drawn with the `button` art.
/// Selected chips are bright; the rest are faded.
class GradientButton: UIControl {
    private let art = SkinView(.button)
    private let label = UILabel()
    var onTap: (() -> Void)?

    var isOn: Bool = false {
        didSet { applyStyle() }
    }

    init(title: String, fontSize: CGFloat = 13) {
        super.init(frame: .zero)
        addSubview(art)
        label.text = title
        label.font = Theme.rounded(fontSize, .heavy)
        label.textColor = .white
        label.textAlignment = .center
        label.layer.shadowColor = UIColor(hex: 0x0B2A6B).cgColor
        label.layer.shadowOpacity = 0.5
        label.layer.shadowRadius = 1
        label.layer.shadowOffset = CGSize(width: 0, height: 1)
        addSubview(label)
        addTarget(self, action: #selector(handleTap), for: .touchUpInside)
        isAccessibilityElement = true
        accessibilityTraits = .button
        accessibilityLabel = title
        applyStyle()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override var intrinsicContentSize: CGSize {
        let s = label.intrinsicContentSize
        return CGSize(width: s.width + 40, height: 36)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        art.frame = bounds
        let insets = art.asset.contentInsets(for: bounds.size, framePoints: 7)
        label.frame = CGRect(x: 0, y: insets.top, width: bounds.width, height: bounds.height - insets.top - insets.bottom)
    }

    private func applyStyle() {
        art.alpha = isOn ? 1 : 0.42
        label.alpha = isOn ? 1 : 0.85
        accessibilityTraits = isOn ? [.button, .selected] : .button
    }

    override var isHighlighted: Bool {
        didSet {
            UIView.animate(withDuration: 0.15) {
                self.transform = self.isHighlighted ? CGAffineTransform(scaleX: 0.94, y: 0.92) : .identity
            }
        }
    }

    @objc private func handleTap() {
        Haptics.selection()
        AudioManager.shared.play(.tap, volume: 0.7)
        onTap?()
    }
}
