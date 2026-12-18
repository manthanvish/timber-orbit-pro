//
//  DashboardViewController.swift
//  Timber Orbit Pro
//
//  Home, the hub of the app (no tab bar):
//  - top row: pilot chip (level + XP), the game logo, crystals and settings
//  - left: large raised buttons for Planets, Garage and History
//  - centre: the next level's planet floating in space, with Play
//  - right: compact stats tiles
//

import UIKit

final class DashboardViewController: UIViewController {

    // MARK: Top row

    private let pilotChip = GlassCardView(skin: .topBar)
    private let avatar = IconBadgeView(icon: "person.fill", colors: Theme.aurora)
    private let nameLabel = UILabel.make(font: Theme.title(16), color: Theme.ink)
    private let levelLabel = UILabel.make(font: Theme.rounded(11, .heavy), color: Theme.inkSoft)
    private let xpBar = GradientProgressBar(colors: Theme.aurora)
    private let xpLabel = UILabel.make(font: Theme.number(10, .bold), color: Theme.inkSoft)
    private let logoView = UIImageView(image: UIImage(named: "Logo"))
    private let crystalPill = CrystalPillView()
    private let settingsButton = DepthButton(title: nil, icon: "gearshape.fill", shape: .circle, iconSize: 16)

    // MARK: Navigation buttons

    private let planetsButton = NavTileButton(title: "Planets", icon: "globe")
    private let garageButton = NavTileButton(title: "Garage", icon: "wrench.and.screwdriver.fill")
    private let historyButton = NavTileButton(title: "History", icon: "clock.arrow.circlepath")
    private let seedDropButton = NavTileButton(title: "Seed Drop", icon: "arrow.down.circle.fill")

    // MARK: Hero

    private let heroGlow = RadialGlowView()
    private let heroChip = GradientView(colors: Theme.aurora, diagonal: false)
    private let heroChipLabel = UILabel.make(font: Theme.rounded(10, .heavy), alignment: .center)
    private let heroTitle = UILabel.make(font: Theme.title(28), alignment: .center)
    private let heroDetail = UILabel.make(font: Theme.rounded(12, .semibold), color: Theme.caption, alignment: .center)
    private let heroStars = StarsView(size: 16, spacing: 3)
    private let playButton = DepthButton(title: "Play", icon: "play.fill", fontSize: 20, iconSize: 18)

    // MARK: Stats

    private let choppedTile = StatTileView(icon: "scissors", colors: Theme.sunset, caption: "Chopped")
    private let plantedTile = StatTileView(icon: "leaf.fill", colors: Theme.mint, caption: "Replanted")
    private let woodTile = StatTileView(icon: "cube.box.fill", colors: Theme.gold, caption: "Wood")
    private let ecoTile = StatTileView(icon: "globe", colors: Theme.aurora, caption: "Best eco")

    private var continueLevel: Level = LevelCatalog.all[0]
    private var didAnimateIn = false
    private lazy var navStack = UIStackView(arrangedSubviews: [planetsButton, garageButton, historyButton, seedDropButton])
    private lazy var statsStack = UIStackView(arrangedSubviews: [choppedTile, plantedTile, woodTile, ecoTile])

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .clear
        buildTopRow()
        buildHero()
        buildSides()
        wireActions()
        NotificationCenter.default.addObserver(self, selector: #selector(reload), name: GameStore.didChange, object: nil)
        reload()
    }

    deinit { NotificationCenter.default.removeObserver(self) }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        reload()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        animateInIfNeeded()
    }

    // MARK: Build

    private func buildTopRow() {
        let names = UIStackView(arrangedSubviews: [nameLabel, levelLabel])
        names.axis = .vertical
        names.spacing = -1
        let xp = UIStackView(arrangedSubviews: [xpBar, xpLabel])
        xp.axis = .vertical
        xp.spacing = 3
        let row = UIStackView(arrangedSubviews: [avatar, names, xp])
        row.axis = .horizontal
        row.spacing = 10
        row.alignment = .center
        row.setCustomSpacing(14, after: names)
        pilotChip.contentView.addAutoLayout(row)
        NSLayoutConstraint.activate([
            avatar.widthAnchor.constraint(equalToConstant: 36),
            avatar.heightAnchor.constraint(equalToConstant: 38),
            xpBar.widthAnchor.constraint(equalToConstant: 76),
            xpBar.heightAnchor.constraint(equalToConstant: 6),
            row.leadingAnchor.constraint(equalTo: pilotChip.contentView.leadingAnchor, constant: 10),
            row.trailingAnchor.constraint(equalTo: pilotChip.contentView.trailingAnchor, constant: -22),
            row.centerYAnchor.constraint(equalTo: pilotChip.contentView.centerYAnchor)
        ])
        pilotChip.isAccessibilityElement = true
        xpBar.trackColor = Theme.inkTrack
        pilotChip.addParallax(shift: 4, tiltDegrees: 3)

        settingsButton.accessibilityLabel = "Settings"

        view.addAutoLayout(pilotChip, crystalPill, settingsButton)
        NSLayoutConstraint.activate([
            pilotChip.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            pilotChip.topAnchor.constraint(equalTo: view.topAnchor),
            pilotChip.heightAnchor.constraint(equalToConstant: 54),

            settingsButton.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            settingsButton.centerYAnchor.constraint(equalTo: pilotChip.centerYAnchor),
            settingsButton.widthAnchor.constraint(equalToConstant: 50),
            settingsButton.heightAnchor.constraint(equalToConstant: 50),
            crystalPill.trailingAnchor.constraint(equalTo: settingsButton.leadingAnchor, constant: -10),
            crystalPill.centerYAnchor.constraint(equalTo: pilotChip.centerYAnchor)
        ])
    }

    private func buildHero() {
        heroChip.layer.cornerRadius = 11
        heroChip.clipsToBounds = true
        heroChip.addAutoLayout(heroChipLabel)
        heroChipLabel.pinEdges(to: heroChip, insets: UIEdgeInsets(top: 0, left: 12, bottom: 0, right: 12))
        heroStars.setContentHuggingPriority(.required, for: .horizontal)
        // The big logo fills the space above the level title.
        logoView.contentMode = .scaleAspectFit
        logoView.isAccessibilityElement = true
        logoView.accessibilityLabel = "Timber Orbit Pro"
        logoView.accessibilityTraits = .header
        logoView.layer.shadowColor = UIColor.black.cgColor
        logoView.layer.shadowOpacity = 0.35
        logoView.layer.shadowRadius = 8
        logoView.layer.shadowOffset = CGSize(width: 0, height: 4)
        for axis in [NSLayoutConstraint.Axis.horizontal, .vertical] {
            logoView.setContentCompressionResistancePriority(.defaultLow, for: axis)
            logoView.setContentHuggingPriority(.defaultLow, for: axis)
        }
        logoView.addParallax(shift: 6, tiltDegrees: 0)
        heroTitle.layer.shadowColor = UIColor.black.cgColor
        heroTitle.layer.shadowOpacity = 0.35
        heroTitle.layer.shadowRadius = 4
        heroTitle.layer.shadowOffset = CGSize(width: 0, height: 2)
        heroGlow.addParallax(shift: 4, tiltDegrees: 0)
        playButton.accessibilityLabel = "Play"
    }

    private func buildSides() {
        navStack.axis = .vertical
        navStack.spacing = 9
        navStack.distribution = .fillEqually
        statsStack.axis = .vertical
        statsStack.spacing = 10
        statsStack.distribution = .fillEqually

        let hero = UILayoutGuide()
        view.addLayoutGuide(hero)
        view.addAutoLayout(navStack, statsStack, heroGlow, logoView, heroChip, heroTitle, heroDetail, heroStars, playButton)
        NSLayoutConstraint.activate([
            navStack.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            navStack.topAnchor.constraint(equalTo: pilotChip.bottomAnchor, constant: 16),
            navStack.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            navStack.widthAnchor.constraint(equalTo: view.widthAnchor, multiplier: 0.33),

            statsStack.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            statsStack.topAnchor.constraint(equalTo: pilotChip.bottomAnchor, constant: 16),
            statsStack.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            statsStack.widthAnchor.constraint(equalTo: view.widthAnchor, multiplier: 0.2),

            hero.leadingAnchor.constraint(equalTo: navStack.trailingAnchor, constant: 14),
            hero.trailingAnchor.constraint(equalTo: statsStack.leadingAnchor, constant: -14),
            hero.topAnchor.constraint(equalTo: pilotChip.bottomAnchor),
            hero.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            // Square logo from the top of the screen down to the level chip.
            logoView.centerXAnchor.constraint(equalTo: hero.centerXAnchor),
            logoView.topAnchor.constraint(equalTo: view.topAnchor, constant: 4),
            logoView.bottomAnchor.constraint(equalTo: heroChip.topAnchor, constant: -8),
            logoView.widthAnchor.constraint(equalTo: logoView.heightAnchor),
            logoView.widthAnchor.constraint(lessThanOrEqualTo: hero.widthAnchor),

            heroGlow.centerXAnchor.constraint(equalTo: logoView.centerXAnchor),
            heroGlow.centerYAnchor.constraint(equalTo: logoView.centerYAnchor),
            heroGlow.widthAnchor.constraint(equalTo: logoView.heightAnchor, multiplier: 1.5),
            heroGlow.heightAnchor.constraint(equalTo: logoView.heightAnchor, multiplier: 1.5),

            heroChip.centerXAnchor.constraint(equalTo: hero.centerXAnchor),
            heroChip.bottomAnchor.constraint(equalTo: heroTitle.topAnchor, constant: -2),
            heroChip.heightAnchor.constraint(equalToConstant: 22),

            heroTitle.centerXAnchor.constraint(equalTo: hero.centerXAnchor),
            heroTitle.leadingAnchor.constraint(greaterThanOrEqualTo: hero.leadingAnchor),
            heroTitle.trailingAnchor.constraint(lessThanOrEqualTo: hero.trailingAnchor),
            heroTitle.bottomAnchor.constraint(equalTo: heroDetail.topAnchor, constant: 0),

            heroDetail.centerXAnchor.constraint(equalTo: hero.centerXAnchor),
            heroDetail.leadingAnchor.constraint(greaterThanOrEqualTo: hero.leadingAnchor),
            heroDetail.trailingAnchor.constraint(lessThanOrEqualTo: hero.trailingAnchor),
            heroDetail.bottomAnchor.constraint(equalTo: heroStars.topAnchor, constant: -6),

            heroStars.centerXAnchor.constraint(equalTo: hero.centerXAnchor),
            heroStars.bottomAnchor.constraint(equalTo: playButton.topAnchor, constant: -12),

            playButton.centerXAnchor.constraint(equalTo: hero.centerXAnchor),
            playButton.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            playButton.heightAnchor.constraint(equalToConstant: 56),
            playButton.widthAnchor.constraint(equalToConstant: 240).withPriority(.defaultHigh),
            playButton.widthAnchor.constraint(lessThanOrEqualTo: hero.widthAnchor)
        ])
    }

    private func wireActions() {
        planetsButton.onTap = { [weak self] in self?.rootController?.show(.planets, animated: true) }
        garageButton.onTap = { [weak self] in self?.rootController?.show(.garage, animated: true) }
        historyButton.onTap = { [weak self] in self?.rootController?.show(.history, animated: true) }
        seedDropButton.onTap = { [weak self] in
            guard let self = self else { return }
            self.rootController?.playSeedDrop(from: self.seedDropButton)
        }
        settingsButton.onTap = { [weak self] in self?.present(SettingsViewController(), animated: true) }
        playButton.onTap = { [weak self] in
            guard let self = self else { return }
            self.rootController?.play(self.continueLevel, from: self.playButton)
        }
    }

    /// Buttons slide in from the sides the first time Home appears.
    private func animateInIfNeeded() {
        guard !didAnimateIn else { return }
        didAnimateIn = true
        guard !Motion.reduced else { return }
        for (i, v) in navStack.arrangedSubviews.enumerated() {
            v.alpha = 0
            v.transform = CGAffineTransform(translationX: -40, y: 0)
            UIView.animate(withDuration: 0.55, delay: 0.05 + Double(i) * 0.07, usingSpringWithDamping: 0.75,
                           initialSpringVelocity: 0.4, options: [.allowUserInteraction]) {
                v.alpha = 1
                v.transform = .identity
            }
        }
        for (i, v) in statsStack.arrangedSubviews.enumerated() {
            v.alpha = 0
            v.transform = CGAffineTransform(translationX: 40, y: 0)
            UIView.animate(withDuration: 0.55, delay: 0.1 + Double(i) * 0.06, usingSpringWithDamping: 0.75,
                           initialSpringVelocity: 0.4, options: [.allowUserInteraction]) {
                v.alpha = 1
                v.transform = .identity
            }
        }
        playButton.transform = CGAffineTransform(scaleX: 0.85, y: 0.85)
        playButton.alpha = 0
        UIView.animate(withDuration: 0.6, delay: 0.25, usingSpringWithDamping: 0.55, initialSpringVelocity: 0.5,
                       options: [.allowUserInteraction]) {
            self.playButton.transform = .identity
            self.playButton.alpha = 1
        }
    }

    // MARK: Data

    @objc private func reload() {
        let store = GameStore.shared
        let profile = store.profile
        let progress = profile.levelProgress

        // Top row
        nameLabel.text = profile.name
        levelLabel.text = "Level \(progress.level)"
        xpBar.setProgress(CGFloat(progress.current) / CGFloat(max(1, progress.needed)), animated: true)
        xpLabel.text = "\(progress.current)/\(progress.needed) XP"
        pilotChip.accessibilityLabel = "\(profile.name), pilot level \(progress.level), \(progress.current) of \(progress.needed) XP"
        crystalPill.setCrystals(profile.crystals)

        // Hero
        let level = store.continueLevel
        continueLevel = level
        let stars = store.stars(for: level)
        heroChipLabel.text = store.allLevelsComplete ? "REPLAY" : (stars == 0 ? "CONTINUE" : "IMPROVE")
        heroChip.colors = level.planet.gradient.map { $0.darker(level.planet == .frost ? 0.3 : 0.05) }
        heroTitle.text = level.title
        heroDetail.text = "Goal \(level.goal) wood · Par \(Format.time(Double(level.parTime)))"
        heroStars.set(stars)
        heroGlow.color = level.planet.gradient[0]

        // Navigation buttons
        let unlockedPlanets = PlanetTheme.allCases.filter { store.isUnlocked($0) }.count
        planetsButton.setSubtitle("\(profile.totalStars)/36 stars · \(unlockedPlanets)/4 planets")

        let maxed = UpgradeKind.allCases.allSatisfy { profile.upgradeLevel($0) >= UpgradeKind.maxLevel }
        if maxed {
            garageButton.setSubtitle("Fully upgraded", color: Theme.inkTeal)
        } else if UpgradeKind.allCases.contains(where: { store.canAfford($0) }) {
            garageButton.setSubtitle("Upgrade ready!", color: Theme.inkOrange)
        } else {
            let s = profile.upgradeLevel(.saw), e = profile.upgradeLevel(.engine), c = profile.upgradeLevel(.cargo)
            garageButton.setSubtitle("Saw \(s) · Engine \(e) · Cargo \(c)")
        }

        let runs = store.runs
        if runs.isEmpty {
            historyButton.setSubtitle("No runs yet")
        } else {
            let completed = runs.filter { $0.completed }.count
            historyButton.setSubtitle("\(runs.count) run\(runs.count == 1 ? "" : "s") · \(completed) completed")
        }
        let best = profile.seedDropBest
        seedDropButton.setSubtitle(best > 0 ? "Arcade · Best \(Format.count(best))" : "New arcade game",
                                   color: best > 0 ? Theme.inkSoft : Theme.inkOrange)

        // Stats
        choppedTile.setValue(Format.count(profile.totalChopped))
        plantedTile.setValue(Format.count(profile.totalPlanted))
        woodTile.setValue(Format.count(profile.totalWood))
        let hasCompleted = store.runs.contains { $0.completed } || profile.totalStars > 0
        ecoTile.setValue(hasCompleted ? Format.percent(profile.bestEco) : "–")
    }
}
