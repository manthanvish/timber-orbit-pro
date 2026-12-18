//
//  SettingsViewController.swift
//  Timber Orbit Pro
//

import UIKit

/// Settings board: graphics quality, sound, haptics, reset progress, plus About Us and Privacy Policy.
final class SettingsViewController: UIViewController, UIGestureRecognizerDelegate {
    private let card = GlassCardView(skin: .landscapeBoard)
    private let highButton = GradientButton(title: "High", fontSize: 14)
    private let lowButton = GradientButton(title: "Battery saver", fontSize: 14)
    private let soundSwitch = UISwitch()
    private let hapticsSwitch = UISwitch()

    init() {
        super.init(nibName: nil, bundle: nil)
        modalPresentationStyle = .overFullScreen
        modalTransitionStyle = .crossDissolve
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override var prefersStatusBarHidden: Bool { true }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(red: 0.04, green: 0.03, blue: 0.12, alpha: 0.55)

        let title = UILabel.make("Settings", font: Theme.title(24), color: Theme.ink)
        let close = DepthButton(title: nil, icon: "xmark", shape: .circle, iconSize: 14)
        close.accessibilityLabel = "Close"
        close.onTap = { [weak self] in self?.dismiss(animated: true) }
        let header = UIStackView(arrangedSubviews: [title, UIView(), close])
        header.axis = .horizontal
        header.alignment = .center

        let graphicsTitle = UILabel.make("Graphics quality", font: Theme.rounded(15, .heavy), color: Theme.ink)
        let graphicsCaption = UILabel.make("High adds soft shadows, light bloom and anti-aliasing.",
                                           font: Theme.rounded(12, .semibold), color: Theme.inkSoft, lines: 2)
        let chips = UIStackView(arrangedSubviews: [highButton, lowButton, UIView()])
        chips.axis = .horizontal
        chips.spacing = 8

        let toggles = UIStackView(arrangedSubviews: [
            toggle(icon: "speaker.wave.2.fill", title: "Sound", control: soundSwitch),
            toggle(icon: "iphone.radiowaves.left.and.right", title: "Haptics", control: hapticsSwitch),
            resetTile()
        ])
        toggles.axis = .horizontal
        toggles.distribution = .fillEqually
        toggles.spacing = 10

        let about = DepthButton(title: "About Us", icon: "info.circle.fill", fontSize: 14, iconSize: 13)
        let privacy = DepthButton(title: "Privacy Policy", icon: "lock.shield.fill", fontSize: 14, iconSize: 13)
        about.onTap = { [weak self] in self?.present(InfoViewController(kind: .about), animated: true) }
        privacy.onTap = { [weak self] in self?.present(InfoViewController(kind: .privacy), animated: true) }
        var linkButtons: [UIView] = [about, privacy]
        if let related = OrbitRemoteService.shared.approvedRelatedGame {
            let moreGames = DepthButton(title: related.title, icon: "arrow.up.right.square.fill", fontSize: 14, iconSize: 13)
            moreGames.accessibilityLabel = "More Games: \(related.title)"
            moreGames.onTap = { UIApplication.shared.open(related.url) }
            linkButtons.append(moreGames)
        }
        let links = UIStackView(arrangedSubviews: linkButtons)
        links.axis = .horizontal
        links.distribution = .fillEqually
        links.spacing = 12

        let stack = UIStackView(arrangedSubviews: [header, graphicsTitle, graphicsCaption, chips, toggles, links])
        stack.axis = .vertical
        stack.spacing = 4
        stack.setCustomSpacing(10, after: header)
        stack.setCustomSpacing(8, after: graphicsCaption)
        stack.setCustomSpacing(14, after: chips)
        stack.setCustomSpacing(14, after: toggles)
        card.contentView.addAutoLayout(stack)
        view.addAutoLayout(card)
        NSLayoutConstraint.activate([
            close.widthAnchor.constraint(equalToConstant: 44),
            close.heightAnchor.constraint(equalToConstant: 44),
            highButton.heightAnchor.constraint(equalToConstant: 36),
            lowButton.heightAnchor.constraint(equalToConstant: 36),
            links.heightAnchor.constraint(equalToConstant: 46),
            stack.leadingAnchor.constraint(equalTo: card.contentView.leadingAnchor, constant: 22),
            stack.trailingAnchor.constraint(equalTo: card.contentView.trailingAnchor, constant: -22),
            stack.topAnchor.constraint(equalTo: card.contentView.topAnchor, constant: 12),
            stack.bottomAnchor.constraint(equalTo: card.contentView.bottomAnchor, constant: -12),
            card.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            card.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            card.widthAnchor.constraint(equalToConstant: 460),
            card.heightAnchor.constraint(lessThanOrEqualTo: view.heightAnchor, constant: -12)
        ])

        highButton.onTap = { [weak self] in self?.setGraphics(high: true) }
        lowButton.onTap = { [weak self] in self?.setGraphics(high: false) }
        soundSwitch.addTarget(self, action: #selector(soundChanged), for: .valueChanged)
        hapticsSwitch.addTarget(self, action: #selector(hapticsChanged), for: .valueChanged)
        refresh()

        // Tap outside the card to close; taps inside go to the controls.
        let tap = UITapGestureRecognizer(target: self, action: #selector(backgroundTapped(_:)))
        tap.delegate = self
        view.addGestureRecognizer(tap)
    }

    /// A small tile: icon and title over a switch.
    private func toggle(icon: String, title: String, control: UISwitch) -> UIView {
        control.onTintColor = Theme.inkTeal
        control.accessibilityLabel = title
        let iv = UIImageView(image: UIImage.symbol(icon, size: 13, weight: .bold))
        iv.tintColor = Theme.inkTeal
        iv.contentMode = .center
        let label = UILabel.make(title, font: Theme.rounded(14, .heavy), color: Theme.ink)
        label.isAccessibilityElement = false
        let top = UIStackView(arrangedSubviews: [iv, label])
        top.spacing = 5
        top.alignment = .center
        let tile = UIStackView(arrangedSubviews: [top, control])
        tile.axis = .vertical
        tile.alignment = .leading
        tile.spacing = 6
        return tile
    }

    /// "Reset progress" button, bottom-aligned with the switches.
    private func resetTile() -> UIView {
        let reset = DepthButton(title: "Reset progress", icon: "arrow.counterclockwise", fontSize: 13, iconSize: 12)
        reset.accessibilityHint = "Deletes all progress, runs and snapshots"
        reset.onTap = { [weak self] in self?.confirmReset() }
        let tile = UIView()
        tile.addAutoLayout(reset)
        NSLayoutConstraint.activate([
            reset.leadingAnchor.constraint(equalTo: tile.leadingAnchor),
            reset.trailingAnchor.constraint(equalTo: tile.trailingAnchor),
            reset.bottomAnchor.constraint(equalTo: tile.bottomAnchor, constant: 2),
            reset.heightAnchor.constraint(equalToConstant: 42)
        ])
        return tile
    }

    private func confirmReset() {
        let alert = UIAlertController(
            title: "Reset progress?",
            message: "This deletes your crystals, stars, upgrades, history and snapshots on this iPhone. It can't be undone.",
            preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        alert.addAction(UIAlertAction(title: "Reset", style: .destructive) { [weak self] _ in
            GameStore.shared.resetAll()
            Haptics.warning()
            let done = UIAlertController(title: "Progress reset", message: "You're starting fresh. Have fun, pilot!",
                                         preferredStyle: .alert)
            done.addAction(UIAlertAction(title: "OK", style: .default))
            self?.present(done, animated: true)
        })
        present(alert, animated: true)
    }

    private func refresh() {
        let settings = GameStore.shared.profile.settings
        highButton.isOn = settings.highGraphics
        lowButton.isOn = !settings.highGraphics
        soundSwitch.isOn = settings.sound
        hapticsSwitch.isOn = settings.haptics
    }

    private func setGraphics(high: Bool) {
        GameStore.shared.updateSettings { $0.highGraphics = high }
        refresh()
    }

    @objc private func soundChanged() {
        GameStore.shared.updateSettings { $0.sound = soundSwitch.isOn }
        Haptics.selection()
        AudioManager.shared.soundSettingChanged()
        AudioManager.shared.play(.tap)
    }

    @objc private func hapticsChanged() {
        GameStore.shared.updateSettings { $0.haptics = hapticsSwitch.isOn }
        Haptics.selection()
    }

    @objc private func backgroundTapped(_ g: UITapGestureRecognizer) {
        dismiss(animated: true)
    }

    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        !card.frame.contains(touch.location(in: view))
    }
}
