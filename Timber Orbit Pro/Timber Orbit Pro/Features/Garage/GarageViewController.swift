//
//  GarageViewController.swift
//  Timber Orbit Pro
//
//  A live 3D turntable of the truck on the left; Saw, Engine and Cargo upgrade
//  cards on the right. Each upgrade changes the 3D truck right away.
//

import UIKit

final class UpgradeCardView: GlassCardView {
    var onBuy: (() -> Void)?
    let kind: UpgradeKind
    private let badge: IconBadgeView
    private let titleLabel = UILabel.make(font: Theme.title(17), color: Theme.ink)
    private let pips = UIStackView()
    private let effectLabel = UILabel.make(font: Theme.rounded(12, .bold), color: Theme.inkSoft)
    private let nextLabel = UILabel.make(font: Theme.rounded(11, .heavy), color: Theme.ink, lines: 2)
    let buyButton = DepthButton(title: "0", icon: "diamond.fill", fontSize: 16, iconSize: 15)

    init(kind: UpgradeKind) {
        self.kind = kind
        badge = IconBadgeView(icon: kind.icon, colors: kind.colors)
        super.init(skin: .landscapeBoard)
        framePoints = 6
        pips.axis = .horizontal
        pips.spacing = 3
        for _ in 0..<UpgradeKind.maxLevel {
            let pip = GradientView(colors: kind.colors, diagonal: false)
            pip.layer.cornerRadius = 3
            pip.clipsToBounds = true
            pip.translatesAutoresizingMaskIntoConstraints = false
            pip.widthAnchor.constraint(equalToConstant: 14).isActive = true
            pip.heightAnchor.constraint(equalToConstant: 6).isActive = true
            pips.addArrangedSubview(pip)
        }
        // The title never shrinks; the pips sit right after it and a spacer takes the rest.
        titleLabel.setContentCompressionResistancePriority(.required, for: .horizontal)
        titleLabel.setContentHuggingPriority(.required, for: .horizontal)
        pips.setContentHuggingPriority(.required, for: .horizontal)
        pips.setContentCompressionResistancePriority(.required, for: .horizontal)
        let titleRow = UIStackView(arrangedSubviews: [titleLabel, pips, UIView()])
        titleRow.axis = .horizontal
        titleRow.spacing = 8
        titleRow.alignment = .center
        effectLabel.adjustsFontSizeToFitWidth = true
        effectLabel.minimumScaleFactor = 0.8
        let texts = UIStackView(arrangedSubviews: [titleRow, effectLabel, nextLabel])
        texts.axis = .vertical
        texts.spacing = 1
        texts.alignment = .fill

        contentView.addAutoLayout(badge, texts, buyButton)
        NSLayoutConstraint.activate([
            badge.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 10),
            badge.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            badge.widthAnchor.constraint(equalToConstant: 46),
            badge.heightAnchor.constraint(equalToConstant: 49),
            texts.leadingAnchor.constraint(equalTo: badge.trailingAnchor, constant: 12),
            texts.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            texts.trailingAnchor.constraint(equalTo: buyButton.leadingAnchor, constant: -10),
            texts.topAnchor.constraint(greaterThanOrEqualTo: contentView.topAnchor, constant: 2),
            texts.bottomAnchor.constraint(lessThanOrEqualTo: contentView.bottomAnchor, constant: -2),
            buyButton.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -8),
            buyButton.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            buyButton.widthAnchor.constraint(equalToConstant: 104),
            buyButton.heightAnchor.constraint(equalToConstant: 48)
        ])
        buyButton.playsTapFeedback = false
        buyButton.onTap = { [weak self] in self?.onBuy?() }
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func configure(level: Int, crystals: Int) {
        titleLabel.text = kind.title
        for (i, pip) in pips.arrangedSubviews.enumerated() {
            (pip as? GradientView)?.colors = i < level ? kind.colors : [Theme.inkTrack, Theme.inkTrack]
        }
        effectLabel.text = "Now: \(kind.effect(at: level))"
        if let next = kind.nextEffect(after: level) {
            let cost = kind.cost(toReach: level + 1)
            nextLabel.text = "Next: \(next)"
            nextLabel.textColor = Theme.ink
            buyButton.title = Format.count(cost)
            buyButton.setIcon("diamond.fill", size: 15)
            buyButton.dimmed = crystals < cost
            buyButton.accessibilityLabel = "Upgrade \(kind.title) for \(cost) crystals"
        } else {
            nextLabel.text = "Fully upgraded"
            nextLabel.textColor = Theme.inkTeal
            buyButton.title = "MAX"
            buyButton.setIcon("checkmark.seal.fill", size: 15)
            buyButton.dimmed = false
            buyButton.accessibilityLabel = "\(kind.title) fully upgraded"
        }
    }
}

final class GarageViewController: UIViewController {
    private let header = ScreenHeaderView(title: "Garage", subtitle: "Upgrade your saw-truck with crystals")
    private let turntableCard = GlassCardView(skin: .squareBoard)
    private let turntableGlow = GradientView(colors: Theme.aurora)
    private let truckScene = MiniSceneView()
    private let hint = UILabel.make("Drag to turn", font: Theme.rounded(11, .bold), color: Theme.inkSoft, alignment: .center)
    private let statsLabel = UILabel.make(font: Theme.rounded(12, .heavy), color: Theme.ink, alignment: .center, lines: 2)
    private let toast = UILabel.make(font: Theme.rounded(12, .bold), color: Theme.pinkSolid, alignment: .center)
    private lazy var cards = UpgradeKind.allCases.map { UpgradeCardView(kind: $0) }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .clear
        turntableGlow.alpha = 0.75
        turntableGlow.layer.cornerRadius = 18
        turntableGlow.layer.cornerCurve = .continuous
        turntableGlow.clipsToBounds = true
        turntableCard.contentView.addAutoLayout(turntableGlow, truckScene, hint, statsLabel)
        let tc = turntableCard.contentView
        NSLayoutConstraint.activate([
            turntableGlow.leadingAnchor.constraint(equalTo: tc.leadingAnchor, constant: 6),
            turntableGlow.trailingAnchor.constraint(equalTo: tc.trailingAnchor, constant: -6),
            turntableGlow.topAnchor.constraint(equalTo: tc.topAnchor, constant: 6),
            turntableGlow.bottomAnchor.constraint(equalTo: truckScene.bottomAnchor),
            truckScene.leadingAnchor.constraint(equalTo: turntableGlow.leadingAnchor),
            truckScene.trailingAnchor.constraint(equalTo: turntableGlow.trailingAnchor),
            truckScene.topAnchor.constraint(equalTo: turntableGlow.topAnchor),
            truckScene.bottomAnchor.constraint(equalTo: statsLabel.topAnchor, constant: -4),
            statsLabel.leadingAnchor.constraint(equalTo: tc.leadingAnchor, constant: 12),
            statsLabel.trailingAnchor.constraint(equalTo: tc.trailingAnchor, constant: -12),
            statsLabel.bottomAnchor.constraint(equalTo: hint.topAnchor, constant: -2),
            hint.leadingAnchor.constraint(equalTo: tc.leadingAnchor),
            hint.trailingAnchor.constraint(equalTo: tc.trailingAnchor),
            hint.bottomAnchor.constraint(equalTo: tc.bottomAnchor, constant: -6)
        ])
        let pan = UIPanGestureRecognizer(target: self, action: #selector(handlePan(_:)))
        turntableCard.addGestureRecognizer(pan)

        let cardStack = UIStackView(arrangedSubviews: cards)
        cardStack.axis = .vertical
        cardStack.spacing = 10
        cardStack.distribution = .fillEqually

        view.addAutoLayout(header, turntableCard, cardStack, toast)
        NSLayoutConstraint.activate([
            header.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            header.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            header.topAnchor.constraint(equalTo: view.topAnchor),
            header.heightAnchor.constraint(equalToConstant: 44),
            turntableCard.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            turntableCard.topAnchor.constraint(equalTo: header.bottomAnchor, constant: 10),
            turntableCard.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            turntableCard.widthAnchor.constraint(equalTo: view.widthAnchor, multiplier: 0.46),
            cardStack.leadingAnchor.constraint(equalTo: turntableCard.trailingAnchor, constant: 12),
            cardStack.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            cardStack.topAnchor.constraint(equalTo: header.bottomAnchor, constant: 10),
            cardStack.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            toast.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            toast.bottomAnchor.constraint(equalTo: header.bottomAnchor, constant: 4)
        ])
        header.onBack = { [weak self] in self?.rootController?.show(.home, animated: true) }
        toast.alpha = 0

        for card in cards {
            card.onBuy = { [weak self, weak card] in
                guard let card = card else { return }
                self?.buy(card.kind, from: card)
            }
        }
        truckScene.show(.truck)
        NotificationCenter.default.addObserver(self, selector: #selector(reload), name: GameStore.didChange, object: nil)
    }

    deinit { NotificationCenter.default.removeObserver(self) }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        truckScene.show(.truck, force: true)
        reload()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        truckScene.setActive(true)
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        truckScene.setActive(false)
    }

    @objc private func reload() {
        let profile = GameStore.shared.profile
        header.crystalPill.setCrystals(profile.crystals)
        for card in cards {
            card.configure(level: profile.upgradeLevel(card.kind), crystals: profile.crystals)
        }
        let saw = profile.upgradeLevel(.saw)
        let engine = profile.upgradeLevel(.engine)
        let cargo = profile.upgradeLevel(.cargo)
        statsLabel.text = "Reach ×\(String(format: "%.1f", 1 + 0.3 * Double(saw)))  ·  Speed +\(engine * 12)%  ·  \(UpgradeStats.capacity(level: cargo)) logs"
    }

    private func buy(_ kind: UpgradeKind, from card: UpgradeCardView) {
        let store = GameStore.shared
        let level = store.upgradeLevel(kind)
        guard level < UpgradeKind.maxLevel else {
            Haptics.selection()
            AudioManager.shared.play(.tap)
            return
        }
        let cost = kind.cost(toReach: level + 1)
        if store.buyUpgrade(kind) {
            Haptics.success()
            AudioManager.shared.play(.upgrade)
            truckScene.refreshTruck(animated: true)
            card.pop(scale: 1.04)
            header.crystalPill.pop(scale: 1.1)
        } else {
            Haptics.warning()
            AudioManager.shared.play(.error)
            card.buyButton.shake()
            flash("Need \(cost - store.profile.crystals) more crystals: finish levels to earn them")
        }
    }

    @objc private func handlePan(_ g: UIPanGestureRecognizer) {
        let t = g.translation(in: view)
        truckScene.rotateBy(dx: t.x)
        g.setTranslation(.zero, in: view)
    }

    private func flash(_ message: String) {
        toast.text = message
        toast.layer.removeAllAnimations()
        UIView.animate(withDuration: 0.2, animations: { self.toast.alpha = 1 }, completion: { _ in
            UIView.animate(withDuration: 0.4, delay: 1.8, options: [], animations: { self.toast.alpha = 0 })
        })
    }
}
