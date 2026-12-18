//
//  PlanetCardCell.swift
//  Timber Orbit Pro
//
//  One planet in the cover-flow carousel: a live spinning 3D planet above
//  three level bubbles showing earned stars.
//

import UIKit

/// Raised level bubble ("1-2") with its stars underneath.
final class LevelBubbleView: UIView {
    let button: DepthButton
    private let stars = StarsView(size: 10, spacing: 1, onLight: true)
    var onTap: (() -> Void)?

    init() {
        button = DepthButton(title: "1-1", icon: nil, shape: .circle, fontSize: 16)
        super.init(frame: .zero)
        let stack = UIStackView(arrangedSubviews: [button, stars])
        stack.axis = .vertical
        stack.alignment = .center
        stack.spacing = 4
        addAutoLayout(stack)
        stack.pinEdges(to: self)
        NSLayoutConstraint.activate([
            button.widthAnchor.constraint(equalToConstant: 60),
            button.heightAnchor.constraint(equalToConstant: 60),
            stars.heightAnchor.constraint(equalToConstant: 12)
        ])
        button.onTap = { [weak self] in self?.onTap?() }
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func configure(level: Level, stars count: Int, unlocked: Bool) {
        button.title = unlocked ? level.id : nil
        button.setIcon(unlocked ? nil : "lock.fill", size: 16)
        button.dimmed = !unlocked
        button.accessibilityLabel = unlocked ? "Play level \(level.id), \(count) stars" : "Level \(level.id), locked"
        stars.set(count)
        stars.alpha = unlocked ? 1 : 0.4
    }
}

final class PlanetCardCell: UICollectionViewCell {
    static let reuseID = "PlanetCardCell"

    let scene = MiniSceneView()
    /// Level tapped, plus the view to zoom from.
    var onPlay: ((Level, UIView) -> Void)?
    var onLocked: ((String) -> Void)?

    private let tiltView = Card3DView()
    private let card = GlassCardView(skin: .verticalBoard)
    private let glow = GradientView(colors: Theme.sprout)
    private let nameLabel = UILabel.make(font: Theme.title(24), color: Theme.ink)
    private let lookLabel = UILabel.make(font: Theme.rounded(11, .bold), color: Theme.inkSoft)
    private let starsLabel = UILabel.make(font: Theme.number(13, .heavy), color: Theme.inkOrange)
    private let twistIcon = UIImageView()
    private let twistLabel = UILabel.make(font: Theme.rounded(12, .heavy), color: Theme.ink)
    private let bubbles = [LevelBubbleView(), LevelBubbleView(), LevelBubbleView()]
    private let hintLabel = UILabel.make(font: Theme.rounded(11, .bold), color: Theme.inkSoft, alignment: .center)
    private let lockBadge = IconBadgeView(icon: "lock.fill", colors: Theme.glass)
    private var levels: [Level] = []

    override init(frame: CGRect) {
        super.init(frame: frame)
        contentView.addAutoLayout(tiltView)
        tiltView.pinEdges(to: contentView)
        tiltView.addAutoLayout(card)
        card.pinEdges(to: tiltView)

        let content = card.contentView
        // The planet sits in a rounded "window" inside the board.
        glow.alpha = 0.85
        glow.layer.cornerRadius = 18
        glow.layer.cornerCurve = .continuous
        glow.clipsToBounds = true
        let starIcon = UIImageView(image: Theme.starImage(size: 12, filled: true))
        let starRow = UIStackView(arrangedSubviews: [starIcon, starsLabel])
        starRow.axis = .horizontal
        starRow.spacing = 3
        starRow.alignment = .center
        twistIcon.tintColor = Theme.inkOrange
        twistIcon.contentMode = .center
        let twistRow = UIStackView(arrangedSubviews: [twistIcon, twistLabel])
        twistRow.axis = .horizontal
        twistRow.spacing = 5
        twistRow.alignment = .center
        let bubbleRow = UIStackView(arrangedSubviews: bubbles)
        bubbleRow.axis = .horizontal
        bubbleRow.distribution = .equalSpacing
        bubbleRow.alignment = .top

        content.addAutoLayout(glow, scene, nameLabel, starRow, lookLabel, twistRow, bubbleRow, hintLabel, lockBadge)
        NSLayoutConstraint.activate([
            glow.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 6),
            glow.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -6),
            glow.topAnchor.constraint(equalTo: content.topAnchor, constant: 6),
            glow.bottomAnchor.constraint(equalTo: scene.bottomAnchor),

            scene.topAnchor.constraint(equalTo: content.topAnchor, constant: 8),
            scene.leadingAnchor.constraint(equalTo: glow.leadingAnchor),
            scene.trailingAnchor.constraint(equalTo: glow.trailingAnchor),
            scene.bottomAnchor.constraint(equalTo: nameLabel.topAnchor, constant: -4),

            nameLabel.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 18),
            nameLabel.bottomAnchor.constraint(equalTo: lookLabel.topAnchor, constant: 0),
            starRow.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -18),
            starRow.centerYAnchor.constraint(equalTo: nameLabel.centerYAnchor),

            lookLabel.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 18),
            lookLabel.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -18),
            lookLabel.bottomAnchor.constraint(equalTo: twistRow.topAnchor, constant: -4),

            twistRow.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 18),
            twistRow.trailingAnchor.constraint(lessThanOrEqualTo: content.trailingAnchor, constant: -18),
            twistRow.bottomAnchor.constraint(equalTo: bubbleRow.topAnchor, constant: -10),

            bubbleRow.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 22),
            bubbleRow.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -22),
            bubbleRow.bottomAnchor.constraint(equalTo: hintLabel.topAnchor, constant: -6),

            hintLabel.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 12),
            hintLabel.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -12),
            hintLabel.bottomAnchor.constraint(equalTo: content.bottomAnchor, constant: -8),
            hintLabel.heightAnchor.constraint(equalToConstant: 14),

            lockBadge.centerXAnchor.constraint(equalTo: scene.centerXAnchor),
            lockBadge.centerYAnchor.constraint(equalTo: scene.centerYAnchor),
            lockBadge.widthAnchor.constraint(equalToConstant: 52),
            lockBadge.heightAnchor.constraint(equalToConstant: 55)
        ])

        for (i, bubble) in bubbles.enumerated() {
            bubble.onTap = { [weak self] in self?.bubbleTapped(i) }
        }
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func configure(planet: PlanetTheme) {
        let store = GameStore.shared
        levels = LevelCatalog.levels(for: planet)
        let unlocked = store.isUnlocked(planet)
        nameLabel.text = planet.name
        lookLabel.text = planet.look
        starsLabel.text = "\(store.stars(for: planet))/9"
        twistIcon.image = UIImage.symbol(planet.twistIcon, size: 12, weight: .bold)
        twistLabel.text = planet.twist
        glow.colors = planet.gradient
        scene.show(.planet(levels[0]))
        scene.alpha = unlocked ? 1 : 0.35
        lockBadge.isHidden = unlocked

        for (i, level) in levels.enumerated() {
            bubbles[i].configure(level: level, stars: store.stars(for: level), unlocked: store.isUnlocked(level))
        }

        // What unlocks the next locked thing on this card.
        if !unlocked, let first = levels.first, let previous = LevelCatalog.previous(before: first) {
            hintLabel.text = "Finish \(previous.title) to unlock"
        } else if let locked = levels.first(where: { !store.isUnlocked($0) }),
                  let previous = LevelCatalog.previous(before: locked) {
            hintLabel.text = "Earn 1★ on \(previous.id) to unlock \(locked.id)"
        } else {
            let total = store.stars(for: planet)
            hintLabel.text = total == 9 ? "Planet mastered!" : "3★ = par time + 60% eco"
        }
        accessibilityLabel = "\(planet.name). \(planet.twist)"
    }

    private func bubbleTapped(_ index: Int) {
        guard levels.indices.contains(index) else { return }
        let level = levels[index]
        if GameStore.shared.isUnlocked(level) {
            onPlay?(level, scene)
        } else {
            Haptics.warning()
            bubbles[index].shake()
            onLocked?(hintLabel.text ?? "Locked")
        }
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        scene.setActive(false)
    }
}
