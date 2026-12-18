//
//  NavTileButton.swift
//  Timber Orbit Pro
//
//  Large navigation button used on Home instead of a tab bar: drawn on the
//  `landscapeBoard1` art with a glossy `iconCircle` badge, a title and a status
//  line. Squashes slightly when pressed.
//

import UIKit

final class NavTileButton: UIControl {
    let titleLabel = UILabel.make(font: Theme.title(19), color: Theme.ink)
    let subtitleLabel = UILabel.make(font: Theme.rounded(12, .bold), color: Theme.inkSoft)
    var onTap: (() -> Void)?

    private let board = SkinView(.landscapeBoard, framePoints: 6)
    private let badge = SkinView(.iconCircle)
    private let badgeIcon = UIImageView()
    private let chevron = UIImageView()
    private let textStack = UIStackView()

    init(title: String, icon: String) {
        super.init(frame: .zero)
        layer.shadowColor = UIColor.black.cgColor
        layer.shadowOffset = CGSize(width: 0, height: 6)
        layer.shadowRadius = 8
        layer.shadowOpacity = 0.3

        addSubview(board)
        board.pinEdges(to: self)

        badgeIcon.image = UIImage.symbol(icon, size: 20, weight: .heavy)
        badgeIcon.tintColor = .white
        badgeIcon.contentMode = .center
        badgeIcon.layer.shadowColor = UIColor(hex: 0x0B2A6B).cgColor
        badgeIcon.layer.shadowOpacity = 0.5
        badgeIcon.layer.shadowRadius = 1.5
        badgeIcon.layer.shadowOffset = CGSize(width: 0, height: 1)

        titleLabel.text = title
        chevron.image = UIImage.symbol("chevron.right", size: 14, weight: .heavy)
        chevron.tintColor = Theme.inkSoft
        chevron.contentMode = .center
        chevron.setContentHuggingPriority(.required, for: .horizontal)

        textStack.axis = .vertical
        textStack.spacing = 1
        textStack.alignment = .leading
        textStack.addArrangedSubview(titleLabel)
        textStack.addArrangedSubview(subtitleLabel)

        for v in [board, badge, badgeIcon, chevron, textStack] as [UIView] {
            v.isUserInteractionEnabled = false
        }
        addAutoLayout(badge, badgeIcon, textStack, chevron)
        NSLayoutConstraint.activate([
            badge.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 14),
            badge.centerYAnchor.constraint(equalTo: centerYAnchor),
            // 50 pt when there is room, smaller when four buttons share the column.
            badge.heightAnchor.constraint(equalToConstant: 50).withPriority(.defaultHigh),
            badge.heightAnchor.constraint(lessThanOrEqualTo: heightAnchor, constant: -16),
            badge.widthAnchor.constraint(equalTo: badge.heightAnchor),
            badgeIcon.centerXAnchor.constraint(equalTo: badge.centerXAnchor),
            badgeIcon.centerYAnchor.constraint(equalTo: badge.centerYAnchor, constant: -2),
            textStack.leadingAnchor.constraint(equalTo: badge.trailingAnchor, constant: 10),
            textStack.centerYAnchor.constraint(equalTo: centerYAnchor),
            textStack.trailingAnchor.constraint(lessThanOrEqualTo: chevron.leadingAnchor, constant: -6),
            chevron.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -18),
            chevron.centerYAnchor.constraint(equalTo: centerYAnchor)
        ])

        addTarget(self, action: #selector(handleTap), for: .touchUpInside)
        isAccessibilityElement = true
        accessibilityTraits = .button
        accessibilityLabel = title
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    /// A status line under the title, e.g. "Upgrade ready!".
    func setSubtitle(_ text: String, color: UIColor = Theme.inkSoft) {
        subtitleLabel.text = text
        subtitleLabel.textColor = color
        accessibilityValue = text
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        layer.shadowPath = UIBezierPath(roundedRect: bounds.insetBy(dx: 3, dy: 3), cornerRadius: 22).cgPath
    }

    override var isHighlighted: Bool {
        didSet {
            guard oldValue != isHighlighted else { return }
            let pressed = isHighlighted
            UIView.animate(withDuration: pressed ? 0.08 : 0.45, delay: 0,
                           usingSpringWithDamping: pressed ? 1 : 0.5,
                           initialSpringVelocity: pressed ? 0 : 0.8,
                           options: [.allowUserInteraction, .beginFromCurrentState]) {
                self.transform = pressed ? CGAffineTransform(scaleX: 0.96, y: 0.94) : .identity
                self.chevron.transform = pressed ? CGAffineTransform(translationX: 4, y: 0) : .identity
            }
            layer.shadowOpacity = pressed ? 0.15 : 0.3
        }
    }

    @objc private func handleTap() {
        Haptics.tap()
        AudioManager.shared.play(.tap)
        onTap?()
    }
}
