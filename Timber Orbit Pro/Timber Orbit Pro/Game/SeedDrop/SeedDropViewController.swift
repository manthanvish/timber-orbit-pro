//
//  SeedDropViewController.swift
//  Timber Orbit Pro
//
//  Full-screen Seed Drop: the spinning planet, a yellow HUD bar (score, planet,
//  seeds, best), pause, a big Drop button (tapping anywhere also drops), and a
//  game-over board with crystals earned.
//

import SceneKit
import UIKit
import simd

final class SeedDropViewController: UIViewController {
    /// Called after the screen has been dismissed.
    var onClose: (() -> Void)?

    private var game: SeedDropGame!
    private let scnView = SCNView(frame: .zero, options: nil)
    private let ticker = FrameTicker()
    private var recorded = false

    // HUD
    private let topBar = GlassCardView(skin: .topBar)
    private let scoreLabel = UILabel.make(font: Theme.number(20, .heavy), color: Theme.ink)
    private let planetLabel = UILabel.make(font: Theme.number(17, .heavy), color: Theme.ink)
    private let seedsLabel = UILabel.make(font: Theme.number(17, .heavy), color: Theme.ink)
    private let bestLabel = UILabel.make(font: Theme.number(17, .heavy), color: Theme.ink)
    private let pauseButton = DepthButton(title: nil, icon: "pause.fill", shape: .circle, iconSize: 18)
    private let dropButton = DepthButton(title: "Drop", icon: "arrow.down", shape: .circle, fontSize: 15, iconSize: 26)
    private let hintLabel = UILabel.make("Tap anywhere to drop a seed", font: Theme.rounded(13, .bold),
                                         color: Theme.caption, alignment: .center)
    private let toast = GlassCardView(skin: .topBar)
    private let toastLabel = UILabel.make(font: Theme.rounded(14, .heavy), color: Theme.ink, alignment: .center)
    private let banner = GlassCardView(skin: .landscapeBoard)
    private var pauseOverlay: PauseOverlayView?
    private var resultView: SeedDropResultView?
    private var howToPlay: HowToPlayView?
    private var shown = (score: -1, planet: -1, seeds: -1)

    init() {
        super.init(nibName: nil, bundle: nil)
        modalPresentationStyle = .fullScreen
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override var prefersStatusBarHidden: Bool { true }
    override var prefersHomeIndicatorAutoHidden: Bool { true }
    override var preferredScreenEdgesDeferringSystemGestures: UIRectEdge { .all }
    override var supportedInterfaceOrientations: UIInterfaceOrientationMask { .landscape }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        let high = GameStore.shared.profile.settings.highGraphics
        scnView.backgroundColor = .black
        scnView.antialiasingMode = high ? .multisampling4X : .multisampling2X
        scnView.preferredFramesPerSecond = 60
        scnView.rendersContinuously = true
        scnView.isPlaying = true
        view.addSubview(scnView)
        scnView.pinEdges(to: view)
        let tap = UITapGestureRecognizer(target: self, action: #selector(screenTapped))
        scnView.addGestureRecognizer(tap)

        setupHUD()
        ticker.onFrame = { [weak self] dt in self?.tick(dt) }
        startNewRun()
        NotificationCenter.default.addObserver(self, selector: #selector(appWillResignActive),
                                               name: UIApplication.willResignActiveNotification, object: nil)
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        Haptics.prepare()
        guard !showHowToPlayIfNeeded() else { return }
        ticker.start()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        ticker.stop()
    }

    deinit {
        ticker.stop()
        NotificationCenter.default.removeObserver(self)
    }

    // MARK: How to Play

    /// The first time this game is opened, shows How to Play and holds the game
    /// (no frame updates) until "Got it!" is tapped. Returns true while it is showing.
    private func showHowToPlayIfNeeded() -> Bool {
        if howToPlay != nil { return true }
        guard !GameStore.shared.hasSeenTutorial(.seedDrop) else { return false }
        let board = HowToPlayView.seedDrop()
        board.onDone = { [weak self] in
            GameStore.shared.markTutorialSeen(.seedDrop)
            guard let self = self else { return }
            self.howToPlay = nil
            self.ticker.resetClock()
            self.ticker.start()
        }
        view.addSubview(board)
        board.pinEdges(to: view)
        board.animateIn()
        howToPlay = board
        return true
    }

    // MARK: Setup

    private func caption(_ text: String) -> UILabel {
        UILabel.make(text, font: Theme.rounded(10, .heavy), color: Theme.inkSoft, alignment: .center)
    }

    private func group(_ value: UILabel, _ title: String) -> UIStackView {
        let s = UIStackView(arrangedSubviews: [value, caption(title)])
        s.axis = .vertical
        s.alignment = .center
        s.spacing = -2
        return s
    }

    private func divider() -> UIView {
        let v = UIView()
        v.backgroundColor = Theme.inkTrack
        v.translatesAutoresizingMaskIntoConstraints = false
        v.widthAnchor.constraint(equalToConstant: 1).isActive = true
        v.heightAnchor.constraint(equalToConstant: 30).isActive = true
        return v
    }

    private func setupHUD() {
        let bar = UIStackView(arrangedSubviews: [
            group(scoreLabel, "SCORE"), divider(), group(planetLabel, "PLANET"), divider(),
            group(seedsLabel, "SEEDS"), divider(), group(bestLabel, "BEST")
        ])
        bar.axis = .horizontal
        bar.alignment = .center
        bar.spacing = 18
        topBar.contentView.addAutoLayout(bar)
        NSLayoutConstraint.activate([
            bar.centerXAnchor.constraint(equalTo: topBar.contentView.centerXAnchor),
            bar.centerYAnchor.constraint(equalTo: topBar.contentView.centerYAnchor)
        ])

        view.addAutoLayout(topBar, pauseButton, dropButton, hintLabel)
        let safe = view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            pauseButton.leadingAnchor.constraint(equalTo: safe.leadingAnchor, constant: 14),
            pauseButton.topAnchor.constraint(equalTo: view.topAnchor, constant: 12),
            pauseButton.widthAnchor.constraint(equalToConstant: 54),
            pauseButton.heightAnchor.constraint(equalToConstant: 54),

            topBar.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            topBar.topAnchor.constraint(equalTo: view.topAnchor, constant: 10),
            topBar.heightAnchor.constraint(equalToConstant: 62),
            topBar.widthAnchor.constraint(equalToConstant: 470).withPriority(.defaultHigh),
            topBar.leadingAnchor.constraint(greaterThanOrEqualTo: pauseButton.trailingAnchor, constant: 12),
            topBar.trailingAnchor.constraint(lessThanOrEqualTo: safe.trailingAnchor, constant: -14),

            dropButton.trailingAnchor.constraint(equalTo: safe.trailingAnchor, constant: -26),
            dropButton.bottomAnchor.constraint(equalTo: safe.bottomAnchor, constant: -16),
            dropButton.widthAnchor.constraint(equalToConstant: 108),
            dropButton.heightAnchor.constraint(equalToConstant: 108),

            hintLabel.leadingAnchor.constraint(equalTo: safe.leadingAnchor, constant: 20),
            hintLabel.bottomAnchor.constraint(equalTo: safe.bottomAnchor, constant: -20)
        ])
        dropButton.contentAxis = .vertical
        dropButton.accessibilityLabel = "Drop seed"
        pauseButton.accessibilityLabel = "Pause"
        dropButton.playsTapFeedback = false
        dropButton.onTap = { [weak self] in self?.dropSeed() }
        pauseButton.onTap = { [weak self] in self?.pause() }

        toast.contentView.addAutoLayout(toastLabel)
        toastLabel.pinEdges(to: toast.contentView, insets: UIEdgeInsets(top: 9, left: 28, bottom: 9, right: 28))
        toast.alpha = 0
        toast.isUserInteractionEnabled = false
        view.addAutoLayout(toast)
        NSLayoutConstraint.activate([
            toast.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            toast.topAnchor.constraint(equalTo: topBar.bottomAnchor, constant: 10)
        ])

        let title = UILabel.make("Seed Drop", font: Theme.title(22), color: Theme.ink, alignment: .center)
        let subtitle = UILabel.make("Drop seeds on the stumps. Trees and rocks bounce them away!",
                                    font: Theme.rounded(13, .bold), color: Theme.inkSoft, alignment: .center)
        let stack = UIStackView(arrangedSubviews: [title, subtitle])
        stack.axis = .vertical
        stack.spacing = 2
        banner.contentView.addAutoLayout(stack)
        stack.pinEdges(to: banner.contentView, insets: UIEdgeInsets(top: 14, left: 30, bottom: 14, right: 30))
        banner.isUserInteractionEnabled = false
        view.addAutoLayout(banner)
        NSLayoutConstraint.activate([
            banner.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            banner.bottomAnchor.constraint(equalTo: safe.bottomAnchor, constant: -24)
        ])
    }

    // MARK: Runs

    private func startNewRun() {
        resultView?.removeFromSuperview()
        resultView = nil
        pauseOverlay?.removeFromSuperview()
        pauseOverlay = nil
        recorded = false
        let game = SeedDropGame(highQuality: GameStore.shared.profile.settings.highGraphics)
        game.delegate = self
        self.game = game
        scnView.scene = game.scene
        scnView.pointOfView = game.cameraNode
        shown = (-1, -1, -1)
        bestLabel.text = Format.count(GameStore.shared.profile.seedDropBest)
        updateHUD()
        setControls(visible: true)
        topBar.alpha = 1
        hintLabel.alpha = 0
        banner.alpha = 1
        // Scheduled (not a delayed animation) so it also works before the screen is on display.
        // The hint takes the banner's place unless the player has already dropped a seed.
        DispatchQueue.main.asyncAfter(deadline: .now() + 3.2) { [weak self] in
            guard let self = self else { return }
            let showHint = self.game.stats.seeds == SeedDropRules.seeds(planet: 1) && self.resultView == nil
            UIView.animate(withDuration: 0.5) {
                self.banner.alpha = 0
                if showHint { self.hintLabel.alpha = 1 }
            }
        }
    }

    private func setControls(visible: Bool) {
        for v in [pauseButton, dropButton] as [UIView] {
            v.alpha = visible ? 1 : 0
            v.isUserInteractionEnabled = visible
        }
    }

    private func tick(_ dt: Double) {
        game?.update(dt: dt)
        updateHUD()
    }

    private func updateHUD() {
        guard let game = game else { return }
        let s = game.stats
        if s.score != shown.score {
            shown.score = s.score
            scoreLabel.text = Format.count(s.score)
            scoreLabel.pop(scale: 1.2)
        }
        if s.planet != shown.planet {
            shown.planet = s.planet
            planetLabel.text = "\(s.planet)"
        }
        if s.seeds != shown.seeds {
            shown.seeds = s.seeds
            seedsLabel.text = "\(s.seeds)"
            seedsLabel.textColor = s.seeds <= 2 ? Theme.inkRed : Theme.ink
        }
    }

    // MARK: Input

    @objc private func screenTapped() {
        dropSeed()
    }

    private func dropSeed() {
        guard pauseOverlay == nil, resultView == nil, howToPlay == nil else { return }
        if game.drop() {
            Haptics.tap()
            AudioManager.shared.play(.drop, volume: 0.8)
            if hintLabel.alpha > 0 || banner.alpha > 0 {
                UIView.animate(withDuration: 0.3) {
                    self.hintLabel.alpha = 0
                    self.banner.alpha = 0
                }
            }
        }
    }

    // MARK: Feedback

    private func showToast(_ text: String, color: UIColor = Theme.ink) {
        toastLabel.text = text
        toastLabel.textColor = color
        toast.layer.removeAllAnimations()
        UIView.animate(withDuration: 0.2, animations: { self.toast.alpha = 1 }, completion: { _ in
            UIView.animate(withDuration: 0.35, delay: 1.3, options: [.beginFromCurrentState]) {
                self.toast.alpha = 0
            }
        })
    }

    private func floatText(_ text: String, color: UIColor, at world: SIMD3<Float>, size: CGFloat = 26) {
        let p = scnView.projectPoint(SCNVector3(world))
        guard p.z > 0, p.z < 1 else { return }
        let label = UILabel.make(text, font: Theme.title(size), color: color, alignment: .center)
        label.layer.shadowColor = UIColor.black.cgColor
        label.layer.shadowOpacity = 0.45
        label.layer.shadowRadius = 3
        label.layer.shadowOffset = CGSize(width: 0, height: 2)
        label.sizeToFit()
        label.center = CGPoint(x: CGFloat(p.x), y: CGFloat(p.y))
        view.insertSubview(label, belowSubview: topBar)
        UIView.animate(withDuration: 0.9, delay: 0.1, options: [.curveEaseOut], animations: {
            label.center.y -= 50
            label.alpha = 0
        }, completion: { _ in label.removeFromSuperview() })
    }

    // MARK: Pause and results

    private func pause() {
        guard pauseOverlay == nil, resultView == nil, howToPlay == nil, !game.isOver else { return }
        game.setPaused(true)
        let overlay = PauseOverlayView(subtitle: "Seed Drop · Planet \(game.stats.planet) · Score \(game.stats.score)")
        overlay.onResume = { [weak self] in self?.resume() }
        overlay.onRestart = { [weak self] in
            self?.recordRun()
            self?.startNewRun()
        }
        overlay.onQuit = { [weak self] in
            self?.recordRun()
            self?.close()
        }
        view.addSubview(overlay)
        overlay.pinEdges(to: view)
        overlay.animateIn()
        pauseOverlay = overlay
    }

    private func resume() {
        guard let overlay = pauseOverlay else { return }
        pauseOverlay = nil
        UIView.animate(withDuration: 0.25, animations: { overlay.alpha = 0 }, completion: { _ in
            overlay.removeFromSuperview()
        })
        ticker.resetClock()
        game.setPaused(false)
    }

    @objc private func appWillResignActive() {
        pause()
    }

    /// Saves the run once (crystals, best score). Empty runs are not saved.
    @discardableResult
    private func recordRun() -> (crystals: Int, newBest: Bool) {
        guard !recorded, game.stats.score > 0 || game.stats.planted > 0 else { return (0, false) }
        recorded = true
        return GameStore.shared.recordSeedDrop(score: game.stats.score, planted: game.stats.planted)
    }

    private func showResults() {
        let previousBest = GameStore.shared.profile.seedDropBest
        let reward = recordRun()
        setControls(visible: false)
        UIView.animate(withDuration: 0.3) {
            self.topBar.alpha = 0
            self.hintLabel.alpha = 0
            self.toast.alpha = 0
        }
        let result = SeedDropResultView()
        result.onRetry = { [weak self] in self?.startNewRun() }
        result.onHome = { [weak self] in self?.close() }
        view.addSubview(result)
        result.pinEdges(to: view)
        result.present(stats: game.stats, best: max(previousBest, game.stats.score),
                       newBest: reward.newBest, crystals: reward.crystals)
        resultView = result
    }

    private func close() {
        ticker.stop()
        let onClose = self.onClose
        dismiss(animated: true) { onClose?() }
    }
}

// MARK: - SeedDropGameDelegate

extension SeedDropViewController: SeedDropGameDelegate {
    func seedDrop(_ game: SeedDropGame, didTrigger event: SeedDropGame.Event) {
        switch event {
        case let .planted(points, combo, golden, at):
            Haptics.thump(intensity: golden ? 1 : 0.7)
            AudioManager.shared.play(golden ? .golden : .plant)
            floatText("+\(points)", color: golden ? Theme.goldSolid : Theme.mintSolid, at: at, size: golden ? 32 : 26)
            if golden { showToast("Golden stump! +1 seed", color: Theme.inkOrange) }
            else if combo >= 3 { showToast("Combo ×\(min(combo, 5))", color: Theme.inkOrange) }
        case let .wasted(at):
            Haptics.selection()
            AudioManager.shared.play(.miss)
            floatText("Miss", color: Theme.caption, at: at, size: 20)
        case let .bounced(at):
            Haptics.warning()
            AudioManager.shared.play(.bump)
            floatText("Bounced!", color: Theme.pinkSolid, at: at, size: 22)
        case let .planetRestored(bonus):
            Haptics.success()
            AudioManager.shared.play(.win)
            showToast("Planet restored! +\(bonus)", color: Theme.inkTeal)
        case let .newPlanet(n):
            showToast("Planet \(n) · \(SeedDropRules.stumps(planet: n)) stumps to replant")
        case .outOfSeeds:
            Haptics.warning()
            AudioManager.shared.play(.lose)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in self?.showResults() }
        }
    }
}

// MARK: - Game over board

final class SeedDropResultView: UIView {
    var onRetry: (() -> Void)?
    var onHome: (() -> Void)?

    private let card = GlassCardView(skin: .landscapeBoard)
    private let titleLabel = UILabel.make("Out of Seeds!", font: Theme.title(26), color: Theme.ink, alignment: .center)
    private let subtitleLabel = UILabel.make(font: Theme.rounded(13, .bold), color: Theme.inkSoft, alignment: .center)
    private let scoreLabel = CountUpLabel()
    private let bestLabel = UILabel.make(font: Theme.rounded(14, .heavy), color: Theme.inkSoft, alignment: .center)
    private let planetsValue = UILabel.make(font: Theme.number(16, .heavy), color: Theme.ink, alignment: .right)
    private let plantedValue = UILabel.make(font: Theme.number(16, .heavy), color: Theme.ink, alignment: .right)
    private let crystalsValue = UILabel.make(font: Theme.number(16, .heavy), color: Theme.ink, alignment: .right)

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = UIColor(red: 0.04, green: 0.03, blue: 0.12, alpha: 0.35)
        scoreLabel.font = Theme.number(44, .heavy)
        scoreLabel.textColor = Theme.ink
        scoreLabel.textAlignment = .center

        let rows = UIStackView(arrangedSubviews: [
            row(icon: "globe", tint: Theme.inkBlue, title: "Planets restored", value: planetsValue),
            row(icon: "leaf.fill", tint: Theme.inkTeal, title: "Trees planted", value: plantedValue),
            row(icon: "diamond.fill", tint: Theme.inkTeal, title: "Crystals", value: crystalsValue)
        ])
        rows.axis = .vertical
        rows.spacing = 4

        let retry = DepthButton(title: "Retry", icon: "arrow.clockwise", fontSize: 16)
        let home = DepthButton(title: "Home", icon: "house.fill", fontSize: 16)
        retry.onTap = { [weak self] in self?.onRetry?() }
        home.onTap = { [weak self] in self?.onHome?() }
        let buttons = UIStackView(arrangedSubviews: [retry, home])
        buttons.axis = .horizontal
        buttons.spacing = 12
        buttons.distribution = .fillEqually

        let stack = UIStackView(arrangedSubviews: [titleLabel, subtitleLabel, scoreLabel, bestLabel, rows, buttons])
        stack.axis = .vertical
        stack.spacing = 4
        stack.setCustomSpacing(10, after: bestLabel)
        stack.setCustomSpacing(14, after: rows)
        card.contentView.addAutoLayout(stack)
        addAutoLayout(card)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: card.contentView.leadingAnchor, constant: 22),
            stack.trailingAnchor.constraint(equalTo: card.contentView.trailingAnchor, constant: -22),
            stack.topAnchor.constraint(equalTo: card.contentView.topAnchor, constant: 10),
            stack.bottomAnchor.constraint(equalTo: card.contentView.bottomAnchor, constant: -10),
            buttons.heightAnchor.constraint(equalToConstant: 52),
            card.trailingAnchor.constraint(equalTo: safeAreaLayoutGuide.trailingAnchor, constant: -24),
            card.centerYAnchor.constraint(equalTo: centerYAnchor),
            card.widthAnchor.constraint(equalToConstant: 380),
            card.heightAnchor.constraint(lessThanOrEqualTo: heightAnchor, constant: -16)
        ])
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    private func row(icon: String, tint: UIColor, title: String, value: UILabel) -> UIView {
        let iv = UIImageView(image: UIImage.symbol(icon, size: 13, weight: .bold))
        iv.tintColor = tint
        iv.contentMode = .center
        iv.widthAnchor.constraint(equalToConstant: 20).isActive = true
        let t = UILabel.make(title, font: Theme.rounded(13, .bold), color: Theme.inkSoft)
        let r = UIStackView(arrangedSubviews: [iv, t, value])
        r.axis = .horizontal
        r.spacing = 8
        r.alignment = .center
        return r
    }

    func present(stats: SeedDropGame.Stats, best: Int, newBest: Bool, crystals: Int) {
        subtitleLabel.text = "You reached planet \(stats.planet)"
        bestLabel.text = newBest ? "New best score!" : "Best \(Format.count(best))"
        bestLabel.textColor = newBest ? Theme.inkOrange : Theme.inkSoft
        planetsValue.text = "\(stats.planetsRestored)"
        plantedValue.text = "\(stats.planted)"
        crystalsValue.text = "+\(crystals)"
        scoreLabel.countUp(to: stats.score) { Format.count($0) }
        alpha = 0
        UIView.animate(withDuration: 0.35) { self.alpha = 1 }
        if newBest { Haptics.success() }
    }
}
