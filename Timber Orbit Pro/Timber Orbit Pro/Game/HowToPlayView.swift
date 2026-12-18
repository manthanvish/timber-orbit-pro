//
//  HowToPlayView.swift
//  Timber Orbit Pro
//
//  The How to Play board shown the first time each game is opened: four
//  illustrated steps, a short goal line and a "Got it!" button.
//

import UIKit

final class HowToPlayView: UIView {
    struct Step {
        let icon: String
        let colors: [UIColor]
        let title: String
        let text: String
    }

    /// Called after the board has faded out.
    var onDone: (() -> Void)?

    private let card = GlassCardView(skin: .landscapeBoard)

    init(subtitle: String, steps: [Step], goal: String) {
        super.init(frame: .zero)
        backgroundColor = UIColor(red: 0.04, green: 0.03, blue: 0.12, alpha: 0.6)

        let title = UILabel.make("How to Play", font: Theme.title(26), color: Theme.ink, alignment: .center)
        title.accessibilityTraits = .header
        let subtitleLabel = UILabel.make(subtitle, font: Theme.rounded(13, .bold), color: Theme.inkSoft,
                                         alignment: .center)

        // Steps in a 2 × 2 grid.
        let views = steps.map(stepView)
        var rows: [UIStackView] = []
        for start in stride(from: 0, to: views.count, by: 2) {
            let row = UIStackView(arrangedSubviews: Array(views[start..<min(start + 2, views.count)]))
            row.axis = .horizontal
            row.spacing = 16
            row.distribution = .fillEqually
            row.alignment = .top
            rows.append(row)
        }
        let grid = UIStackView(arrangedSubviews: rows)
        grid.axis = .vertical
        grid.spacing = 12

        let goalLabel = UILabel.make(goal, font: Theme.rounded(13, .heavy), color: Theme.inkTeal,
                                     alignment: .center, lines: 2)

        let gotIt = DepthButton(title: "Got it!", icon: "checkmark", fontSize: 17)
        gotIt.accessibilityHint = "Closes How to Play and starts the game"
        gotIt.onTap = { [weak self] in self?.dismiss() }
        let buttonRow = UIStackView(arrangedSubviews: [UIView(), gotIt, UIView()])
        buttonRow.axis = .horizontal
        buttonRow.distribution = .equalCentering

        let stack = UIStackView(arrangedSubviews: [title, subtitleLabel, grid, goalLabel, buttonRow])
        stack.axis = .vertical
        stack.spacing = 2
        stack.setCustomSpacing(14, after: subtitleLabel)
        stack.setCustomSpacing(12, after: grid)
        stack.setCustomSpacing(12, after: goalLabel)
        card.contentView.addAutoLayout(stack)
        addAutoLayout(card)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: card.contentView.leadingAnchor, constant: 22),
            stack.trailingAnchor.constraint(equalTo: card.contentView.trailingAnchor, constant: -22),
            stack.topAnchor.constraint(equalTo: card.contentView.topAnchor, constant: 12),
            stack.bottomAnchor.constraint(equalTo: card.contentView.bottomAnchor, constant: -12),
            gotIt.widthAnchor.constraint(equalToConstant: 200),
            gotIt.heightAnchor.constraint(equalToConstant: 50),
            card.centerXAnchor.constraint(equalTo: centerXAnchor),
            card.centerYAnchor.constraint(equalTo: centerYAnchor),
            card.widthAnchor.constraint(equalToConstant: 580).withPriority(.defaultHigh),
            card.widthAnchor.constraint(lessThanOrEqualTo: safeAreaLayoutGuide.widthAnchor, constant: -24),
            card.heightAnchor.constraint(lessThanOrEqualTo: heightAnchor, constant: -12)
        ])
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    private func stepView(_ step: Step) -> UIView {
        let badge = IconBadgeView(icon: step.icon, colors: step.colors, pointScale: 0.44)
        let title = UILabel.make(step.title, font: Theme.rounded(15, .heavy), color: Theme.ink)
        let text = UILabel.make(step.text, font: Theme.rounded(12, .semibold), color: Theme.inkSoft, lines: 3)
        let texts = UIStackView(arrangedSubviews: [title, text])
        texts.axis = .vertical
        texts.spacing = 1
        let row = UIStackView(arrangedSubviews: [badge, texts])
        row.axis = .horizontal
        row.spacing = 10
        row.alignment = .top
        NSLayoutConstraint.activate([
            badge.widthAnchor.constraint(equalToConstant: 42),
            badge.heightAnchor.constraint(equalToConstant: 45)
        ])
        row.isAccessibilityElement = true
        row.accessibilityLabel = "\(step.title). \(step.text)"
        return row
    }

    func animateIn() {
        alpha = 0
        card.transform = CGAffineTransform(scaleX: 0.9, y: 0.9)
        UIView.animate(withDuration: 0.35, delay: 0.1, usingSpringWithDamping: 0.8, initialSpringVelocity: 0.3,
                       options: []) {
            self.alpha = 1
            self.card.transform = .identity
        }
    }

    private func dismiss() {
        isUserInteractionEnabled = false
        UIView.animate(withDuration: 0.25, animations: {
            self.alpha = 0
            self.card.transform = CGAffineTransform(scaleX: 0.95, y: 0.95)
        }, completion: { _ in
            self.removeFromSuperview()
            self.onDone?()
        })
    }
}

// MARK: - Content for each game

extension HowToPlayView {
    static func planetGame() -> HowToPlayView {
        HowToPlayView(
            subtitle: "Chop, deliver and replant to grow the forest",
            steps: [
                Step(icon: "car.fill", colors: Theme.aurora, title: "Drive",
                     text: "Use the joystick on the left to steer and drive around the planet."),
                Step(icon: "scissors", colors: Theme.sunset, title: "Chop",
                     text: "Touch trees with the saw. The logs stack up on your truck."),
                Step(icon: "arrow.up.circle.fill", colors: Theme.gold, title: "Deliver",
                     text: "Drive onto the glowing launch pad to unload your logs."),
                Step(icon: "leaf.fill", colors: Theme.mint, title: "Replant",
                     text: "Tap Plant near a stump to grow a new tree and keep Eco high.")
            ],
            goal: "Deliver the wood goal to win. Beat par time and keep Eco at 60% for 3 stars!")
    }

    static func seedDrop() -> HowToPlayView {
        HowToPlayView(
            subtitle: "Seed Drop · replant the spinning planet",
            steps: [
                Step(icon: "arrow.down.circle.fill", colors: Theme.aurora, title: "Drop",
                     text: "Tap anywhere or press Drop to release a seed from the drone."),
                Step(icon: "leaf.fill", colors: Theme.mint, title: "Hit the stumps",
                     text: "A seed that lands on a stump grows into a new tree."),
                Step(icon: "exclamationmark.triangle.fill", colors: Theme.sunset, title: "Avoid rocks",
                     text: "Rocks and trees bounce seeds away, and a miss wastes your seed."),
                Step(icon: "star.circle.fill", colors: Theme.gold, title: "Combos & gold",
                     text: "Plant in a row for combos. Golden stumps give an extra seed.")
            ],
            goal: "Replant every stump to restore the planet. The run ends when you run out of seeds.")
    }
}
