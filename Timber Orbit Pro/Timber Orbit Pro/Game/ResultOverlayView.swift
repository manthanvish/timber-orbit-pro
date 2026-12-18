//
//  ResultOverlayView.swift
//  Timber Orbit Pro
//
//  Results: a glass overlay over the frozen 3D planet. Three gold stars drop in
//  one by one, then the numbers count up. Also the pause overlay.
//

import UIKit

/// Label that counts up to a value.
final class CountUpLabel: UILabel {
    private var timer: Timer?

    func countUp(to value: Int, format: @escaping (Int) -> String) {
        let duration: TimeInterval = 0.8
        timer?.invalidate()
        guard value > 0, !Motion.reduced else {
            text = format(value)
            return
        }
        let start = Date()
        text = format(0)
        timer = Timer.scheduledTimer(withTimeInterval: 1.0 / 60, repeats: true) { [weak self] t in
            let p = min(1, Date().timeIntervalSince(start) / duration)
            let eased = 1 - pow(1 - p, 3)
            self?.text = format(Int((Double(value) * eased).rounded()))
            if p >= 1 { t.invalidate() }
        }
    }

    deinit { timer?.invalidate() }
}

private final class ResultStatRow: UIView {
    let valueLabel = CountUpLabel()
    private let check = UIImageView()

    init(icon: String, title: String, tint: UIColor) {
        super.init(frame: .zero)
        let iconView = UIImageView(image: UIImage.symbol(icon, size: 13, weight: .bold))
        iconView.tintColor = tint
        iconView.contentMode = .center
        let titleLabel = UILabel.make(title, font: Theme.rounded(13, .bold), color: Theme.inkSoft)
        valueLabel.font = Theme.number(16, .heavy)
        valueLabel.textColor = Theme.ink
        valueLabel.textAlignment = .right
        check.image = UIImage.symbol("checkmark.circle.fill", size: 13, weight: .bold)
        check.tintColor = Theme.inkTeal
        check.isHidden = true
        addAutoLayout(iconView, titleLabel, valueLabel, check)
        NSLayoutConstraint.activate([
            iconView.leadingAnchor.constraint(equalTo: leadingAnchor),
            iconView.centerYAnchor.constraint(equalTo: centerYAnchor),
            iconView.widthAnchor.constraint(equalToConstant: 20),
            titleLabel.leadingAnchor.constraint(equalTo: iconView.trailingAnchor, constant: 6),
            titleLabel.centerYAnchor.constraint(equalTo: centerYAnchor),
            check.trailingAnchor.constraint(equalTo: trailingAnchor),
            check.centerYAnchor.constraint(equalTo: centerYAnchor),
            check.widthAnchor.constraint(equalToConstant: 16),
            valueLabel.trailingAnchor.constraint(equalTo: check.leadingAnchor, constant: -4),
            valueLabel.centerYAnchor.constraint(equalTo: centerYAnchor),
            valueLabel.leadingAnchor.constraint(greaterThanOrEqualTo: titleLabel.trailingAnchor, constant: 6),
            heightAnchor.constraint(equalToConstant: 24)
        ])
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func setChecked(_ on: Bool?) {
        check.isHidden = on != true
    }
}

final class ResultOverlayView: UIView {
    var onRetry: (() -> Void)?
    var onNext: (() -> Void)?
    var onHome: (() -> Void)?

    private let dim = UIView()
    private let card = GlassCardView(skin: .landscapeBoard)
    private let titleLabel = UILabel.make(font: Theme.title(26), color: Theme.ink, alignment: .center)
    private let subtitleLabel = UILabel.make(font: Theme.rounded(13, .bold), color: Theme.inkSoft, alignment: .center)
    private let stars = StarsView(size: 38, spacing: 12, onLight: true)
    private let woodRow = ResultStatRow(icon: "cube.box.fill", title: "Wood", tint: Theme.inkOrange)
    private let timeRow = ResultStatRow(icon: "timer", title: "Time", tint: Theme.inkSoft)
    private let ecoRow = ResultStatRow(icon: "leaf.fill", title: "Eco", tint: Theme.inkTeal)
    private let comboRow = ResultStatRow(icon: "bolt.fill", title: "Best combo", tint: Theme.inkOrange)
    private let crystalsRow = ResultStatRow(icon: "diamond.fill", title: "Crystals", tint: Theme.inkTeal)
    private let xpRow = ResultStatRow(icon: "star.circle.fill", title: "XP", tint: Theme.inkBlue)
    private let retryButton = DepthButton(title: "Retry", icon: "arrow.clockwise", fontSize: 16)
    private let homeButton = DepthButton(title: "Home", icon: "house.fill", fontSize: 16)
    private let nextButton = DepthButton(title: "Next", icon: "arrow.right", fontSize: 16)

    override init(frame: CGRect) {
        super.init(frame: frame)
        dim.backgroundColor = UIColor(red: 0.04, green: 0.03, blue: 0.12, alpha: 0.2)
        addSubview(dim)
        addSubview(card)

        let left = UIStackView(arrangedSubviews: [woodRow, timeRow, ecoRow])
        left.axis = .vertical
        left.spacing = 4
        let right = UIStackView(arrangedSubviews: [comboRow, crystalsRow, xpRow])
        right.axis = .vertical
        right.spacing = 4
        let grid = UIStackView(arrangedSubviews: [left, right])
        grid.axis = .horizontal
        grid.spacing = 22
        grid.distribution = .fillEqually

        let buttons = UIStackView(arrangedSubviews: [retryButton, homeButton, nextButton])
        buttons.axis = .horizontal
        buttons.spacing = 12
        buttons.distribution = .fillEqually

        let starsHolder = UIView()
        starsHolder.addAutoLayout(stars)
        NSLayoutConstraint.activate([
            stars.centerXAnchor.constraint(equalTo: starsHolder.centerXAnchor),
            stars.topAnchor.constraint(equalTo: starsHolder.topAnchor),
            stars.bottomAnchor.constraint(equalTo: starsHolder.bottomAnchor)
        ])
        let stack = UIStackView(arrangedSubviews: [titleLabel, subtitleLabel, starsHolder, grid, buttons])
        stack.axis = .vertical
        stack.alignment = .fill
        stack.spacing = 6
        stack.setCustomSpacing(10, after: starsHolder)
        stack.setCustomSpacing(16, after: grid)
        card.contentView.addAutoLayout(stack)

        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: card.contentView.leadingAnchor, constant: 20),
            stack.trailingAnchor.constraint(equalTo: card.contentView.trailingAnchor, constant: -20),
            stack.topAnchor.constraint(equalTo: card.contentView.topAnchor, constant: 10),
            stack.bottomAnchor.constraint(equalTo: card.contentView.bottomAnchor, constant: -10),
            stars.heightAnchor.constraint(equalToConstant: 44),
            buttons.heightAnchor.constraint(equalToConstant: 52)
        ])
        card.translatesAutoresizingMaskIntoConstraints = false
        // The card sits on the right; the finished planet stays visible on the left.
        NSLayoutConstraint.activate([
            card.trailingAnchor.constraint(equalTo: safeAreaLayoutGuide.trailingAnchor, constant: -24),
            card.centerYAnchor.constraint(equalTo: centerYAnchor),
            card.widthAnchor.constraint(equalToConstant: 460).withPriority(.defaultHigh),
            card.widthAnchor.constraint(lessThanOrEqualTo: widthAnchor, multiplier: 0.56),
            card.heightAnchor.constraint(lessThanOrEqualTo: heightAnchor, constant: -16)
        ])

        retryButton.onTap = { [weak self] in self?.onRetry?() }
        homeButton.onTap = { [weak self] in self?.onHome?() }
        nextButton.onTap = { [weak self] in self?.onNext?() }
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func layoutSubviews() {
        super.layoutSubviews()
        dim.frame = bounds
    }

    func present(summary: RunSummary, isNewBest: Bool, nextLevel: Level?, nextUnlocked: Bool) {
        let s = summary.stars
        titleLabel.text = s == 3 ? "Perfect Orbit!" : (s == 2 ? "Planet Saved!" : "Goal Reached!")
        var subtitle = "\(summary.level.title) · \(s) star\(s == 1 ? "" : "s")"
        if isNewBest { subtitle += " · New best!" }
        subtitleLabel.text = subtitle

        let par = summary.level.parTime
        woodRow.valueLabel.text = "\(summary.wood) / \(summary.level.goal)"
        timeRow.valueLabel.text = "\(Format.time(summary.time)) / \(Format.time(Double(par)))"
        timeRow.setChecked(summary.time <= Double(par))
        ecoRow.setChecked(summary.eco >= LevelCatalog.ecoTarget)
        comboRow.valueLabel.text = summary.bestCombo >= 2 ? "×\(summary.bestCombo)" : "–"
        crystalsRow.valueLabel.text = "+0"
        xpRow.valueLabel.text = "+0"
        ecoRow.valueLabel.text = "0%"

        if let next = nextLevel {
            nextButton.title = "Next"
            nextButton.isEnabled = nextUnlocked
            nextButton.accessibilityLabel = "Next level \(next.id)"
        } else {
            nextButton.title = "Done"
            nextButton.isEnabled = true
        }

        // Entrance
        alpha = 0
        card.transform = CGAffineTransform(translationX: 80, y: 0).scaledBy(x: 0.9, y: 0.9)
        UIView.animate(withDuration: 0.5, delay: 0, usingSpringWithDamping: 0.75, initialSpringVelocity: 0.4,
                       options: []) {
            self.alpha = 1
            self.card.transform = .identity
        }

        stars.animateDrop(s, delay: 0.35) { _ in
            Haptics.thump(intensity: 0.6)
            AudioManager.shared.play(.star)
        }
        let countDelay = 0.35 + Double(max(1, s)) * 0.35 + 0.2
        DispatchQueue.main.asyncAfter(deadline: .now() + countDelay) { [weak self] in
            guard let self = self else { return }
            let ecoPercent = Int((summary.eco * 100).rounded())
            self.ecoRow.valueLabel.countUp(to: ecoPercent) { "\($0)%" }
            self.crystalsRow.valueLabel.countUp(to: summary.crystals) { "+\($0)" }
            self.xpRow.valueLabel.countUp(to: summary.xp) { "+\($0)" }
        }
    }
}

/// Pause menu over the game.
final class PauseOverlayView: UIView {
    var onResume: (() -> Void)?
    var onRestart: (() -> Void)?
    var onQuit: (() -> Void)?

    private let card = GlassCardView(skin: .landscapeBoard)

    convenience init(level: Level) {
        self.init(subtitle: "\(level.title) · Goal \(level.goal) wood · Par \(Format.time(Double(level.parTime)))")
    }

    init(subtitle text: String) {
        super.init(frame: .zero)
        backgroundColor = UIColor(red: 0.04, green: 0.03, blue: 0.12, alpha: 0.5)
        let title = UILabel.make("Paused", font: Theme.title(28), color: Theme.ink, alignment: .center)
        let subtitle = UILabel.make(text, font: Theme.rounded(13, .bold), color: Theme.inkSoft, alignment: .center)
        let resume = DepthButton(title: "Resume", icon: "play.fill", fontSize: 17)
        let restart = DepthButton(title: "Restart", icon: "arrow.clockwise", fontSize: 16)
        let quit = DepthButton(title: "Quit", icon: "xmark", fontSize: 16)
        resume.onTap = { [weak self] in self?.onResume?() }
        restart.onTap = { [weak self] in self?.onRestart?() }
        quit.onTap = { [weak self] in self?.onQuit?() }
        let row = UIStackView(arrangedSubviews: [restart, quit])
        row.axis = .horizontal
        row.spacing = 12
        row.distribution = .fillEqually
        let stack = UIStackView(arrangedSubviews: [title, subtitle, resume, row])
        stack.axis = .vertical
        stack.spacing = 10
        stack.setCustomSpacing(18, after: subtitle)
        card.contentView.addAutoLayout(stack)
        addAutoLayout(card)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: card.contentView.leadingAnchor, constant: 22),
            stack.trailingAnchor.constraint(equalTo: card.contentView.trailingAnchor, constant: -22),
            stack.topAnchor.constraint(equalTo: card.contentView.topAnchor, constant: 20),
            stack.bottomAnchor.constraint(equalTo: card.contentView.bottomAnchor, constant: -20),
            resume.heightAnchor.constraint(equalToConstant: 58),
            row.heightAnchor.constraint(equalToConstant: 52),
            card.centerXAnchor.constraint(equalTo: centerXAnchor),
            card.centerYAnchor.constraint(equalTo: centerYAnchor),
            card.widthAnchor.constraint(equalToConstant: 380)
        ])
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func animateIn() {
        alpha = 0
        card.transform = CGAffineTransform(scaleX: 0.9, y: 0.9)
        UIView.animate(withDuration: 0.35, delay: 0, usingSpringWithDamping: 0.8, initialSpringVelocity: 0.3,
                       options: []) {
            self.alpha = 1
            self.card.transform = .identity
        }
    }
}

extension NSLayoutConstraint {
    func withPriority(_ priority: UILayoutPriority) -> NSLayoutConstraint {
        self.priority = priority
        return self
    }
}
