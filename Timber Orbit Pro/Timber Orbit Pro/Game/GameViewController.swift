//
//  GameViewController.swift
//  Timber Orbit Pro
//
//  Full-screen game: the SceneKit planet with raised 3D HUD controls floating
//  over it. The left thumb drives and the right thumb replants.
//

import SceneKit
import UIKit
import simd

final class GameViewController: UIViewController {

    /// Called after the game screen has been dismissed.
    var onClose: (() -> Void)?

    private(set) var level: Level
    private var game: PlanetGame!
    private let scnView = SCNView(frame: .zero, options: nil)
    private let ticker = FrameTicker()
    private var ended = false

    // MARK: HUD

    private let topBar = GlassCardView(skin: .topBar)
    private let woodBadge = IconBadgeView(icon: "cube.box.fill", colors: Theme.sunset, pointScale: 0.5)
    private let woodLabel = UILabel.make(font: Theme.number(17, .heavy), color: Theme.ink)
    private let woodBar = GradientProgressBar(colors: Theme.sunset)
    private let timeLabel = UILabel.make(font: Theme.number(17, .heavy), color: Theme.ink)
    private let parLabel = UILabel.make(font: Theme.rounded(10, .heavy), color: Theme.inkSoft)
    private let cargoLabel = UILabel.make(font: Theme.number(17, .heavy), color: Theme.ink)
    private let cargoCaption = UILabel.make("CARGO", font: Theme.rounded(10, .heavy), color: Theme.inkSoft)
    private let comboLabel = UILabel.make(font: Theme.title(18), color: Theme.inkOrange)
    private let comboCaption = UILabel.make("COMBO", font: Theme.rounded(10, .heavy), color: Theme.inkSoft)
    private lazy var comboStack: UIStackView = {
        let s = UIStackView(arrangedSubviews: [comboLabel, comboCaption])
        s.axis = .vertical
        s.alignment = .center
        s.spacing = -2
        return s
    }()
    private let ecoRing = RingMeterView(colors: Theme.mint, caption: "ECO")
    private let pauseButton = DepthButton(title: nil, icon: "pause.fill", shape: .circle, iconSize: 18)
    private let joystick = JoystickView()
    private let plantButton = DepthButton(title: "Plant", icon: "leaf.fill", shape: .circle,
                                          fontSize: 14, iconSize: 26)
    private let toast = GlassCardView(skin: .topBar)
    private let toastLabel = UILabel.make(font: Theme.rounded(14, .heavy), color: Theme.ink, alignment: .center)
    private let banner = GlassCardView(skin: .landscapeBoard)
    private let bannerTitle = UILabel.make(font: Theme.title(22), color: Theme.ink, alignment: .center)
    private let bannerSubtitle = UILabel.make(font: Theme.rounded(13, .bold), color: Theme.inkSoft, alignment: .center)
    private var pauseOverlay: PauseOverlayView?
    private var resultOverlay: ResultOverlayView?
    private var howToPlay: HowToPlayView?
    private var controls: [UIView] { [pauseButton, joystick, plantButton] }

    // Last values shown, to avoid needless label updates.
    private var shown = (wood: -1, cargo: -1, seconds: -1, combo: -1, eco: -1.0)

    // MARK: Lifecycle

    init(level: Level) {
        self.level = level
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
        view.isMultipleTouchEnabled = true
        setupSceneView()
        setupHUD()
        ticker.onFrame = { [weak self] dt in self?.tick(dt) }
        loadLevel(level)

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
        guard !GameStore.shared.hasSeenTutorial(.planet) else { return false }
        let board = HowToPlayView.planetGame()
        board.onDone = { [weak self] in
            GameStore.shared.markTutorialSeen(.planet)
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

    private func setupSceneView() {
        let high = GameStore.shared.profile.settings.highGraphics
        scnView.backgroundColor = .black
        scnView.antialiasingMode = high ? .multisampling4X : .multisampling2X
        scnView.preferredFramesPerSecond = 60
        scnView.rendersContinuously = true
        scnView.isPlaying = true
        scnView.isUserInteractionEnabled = false
        view.addSubview(scnView)
        scnView.pinEdges(to: view)
    }

    private func setupHUD() {
        // Top bar: delivered wood vs goal, with time, cargo and combo beside it.
        woodBar.translatesAutoresizingMaskIntoConstraints = false
        let woodText = UIStackView(arrangedSubviews: [woodLabel, woodBar])
        woodText.axis = .vertical
        woodText.spacing = 3
        let woodGroup = UIStackView(arrangedSubviews: [woodBadge, woodText])
        woodGroup.axis = .horizontal
        woodGroup.spacing = 8
        woodGroup.alignment = .center

        let timeGroup = UIStackView(arrangedSubviews: [timeLabel, parLabel])
        timeGroup.axis = .vertical
        timeGroup.alignment = .center
        timeGroup.spacing = -2

        let cargoGroup = UIStackView(arrangedSubviews: [cargoLabel, cargoCaption])
        cargoGroup.axis = .vertical
        cargoGroup.alignment = .center
        cargoGroup.spacing = -2

        let bar = UIStackView(arrangedSubviews: [woodGroup, divider(), timeGroup, divider(), cargoGroup, comboStack])
        bar.axis = .horizontal
        bar.alignment = .center
        bar.spacing = 14
        topBar.contentView.addAutoLayout(bar)

        NSLayoutConstraint.activate([
            woodBadge.widthAnchor.constraint(equalToConstant: 30),
            woodBadge.heightAnchor.constraint(equalToConstant: 32),
            woodBar.heightAnchor.constraint(equalToConstant: 7),
            woodBar.widthAnchor.constraint(greaterThanOrEqualToConstant: 80),
            bar.leadingAnchor.constraint(equalTo: topBar.contentView.leadingAnchor, constant: 16),
            bar.trailingAnchor.constraint(equalTo: topBar.contentView.trailingAnchor, constant: -24),
            bar.centerYAnchor.constraint(equalTo: topBar.contentView.centerYAnchor)
        ])

        woodBar.trackColor = Theme.inkTrack
        ecoRing.threshold = CGFloat(LevelCatalog.ecoTarget)
        ecoRing.lineWidth = 6

        view.addAutoLayout(topBar, pauseButton, ecoRing, joystick, plantButton)
        let safe = view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            pauseButton.leadingAnchor.constraint(equalTo: safe.leadingAnchor, constant: 14),
            pauseButton.topAnchor.constraint(equalTo: view.topAnchor, constant: 12),
            pauseButton.widthAnchor.constraint(equalToConstant: 54),
            pauseButton.heightAnchor.constraint(equalToConstant: 54),

            topBar.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            topBar.topAnchor.constraint(equalTo: view.topAnchor, constant: 10),
            topBar.heightAnchor.constraint(equalToConstant: 62),
            topBar.widthAnchor.constraint(equalToConstant: 500).withPriority(.defaultHigh),
            topBar.leadingAnchor.constraint(greaterThanOrEqualTo: pauseButton.trailingAnchor, constant: 12),
            topBar.trailingAnchor.constraint(lessThanOrEqualTo: ecoRing.leadingAnchor, constant: -12),

            ecoRing.trailingAnchor.constraint(equalTo: safe.trailingAnchor, constant: -14),
            ecoRing.topAnchor.constraint(equalTo: view.topAnchor, constant: 10),
            ecoRing.widthAnchor.constraint(equalToConstant: 56),
            ecoRing.heightAnchor.constraint(equalToConstant: 56),

            joystick.leadingAnchor.constraint(equalTo: safe.leadingAnchor, constant: 0),
            joystick.bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: -2),
            joystick.widthAnchor.constraint(equalToConstant: 190),
            joystick.heightAnchor.constraint(equalToConstant: 190),

            plantButton.trailingAnchor.constraint(equalTo: safe.trailingAnchor, constant: -26),
            plantButton.bottomAnchor.constraint(equalTo: safe.bottomAnchor, constant: -16),
            plantButton.widthAnchor.constraint(equalToConstant: 108),
            plantButton.heightAnchor.constraint(equalToConstant: 108)
        ])
        plantButton.contentAxis = .vertical
        plantButton.accessibilityLabel = "Plant sapling"
        pauseButton.accessibilityLabel = "Pause"

        joystick.onChange = { [weak self] v in
            self?.game?.steerInput = Float(v.dx)
            self?.game?.throttleInput = Float(v.dy)
        }
        plantButton.playsTapFeedback = false
        plantButton.onTap = { [weak self] in
            self?.game?.plant()
        }
        pauseButton.onTap = { [weak self] in self?.pause() }

        // Toast
        toast.contentView.addAutoLayout(toastLabel)
        toastLabel.pinEdges(to: toast.contentView, insets: UIEdgeInsets(top: 9, left: 28, bottom: 9, right: 28))
        toast.alpha = 0
        toast.isUserInteractionEnabled = false
        view.addAutoLayout(toast)
        NSLayoutConstraint.activate([
            toast.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            toast.topAnchor.constraint(equalTo: topBar.bottomAnchor, constant: 12)
        ])

        // Intro banner
        let bannerStack = UIStackView(arrangedSubviews: [bannerTitle, bannerSubtitle])
        bannerStack.axis = .vertical
        bannerStack.spacing = 2
        banner.contentView.addAutoLayout(bannerStack)
        bannerStack.pinEdges(to: banner.contentView, insets: UIEdgeInsets(top: 14, left: 30, bottom: 14, right: 30))
        banner.isUserInteractionEnabled = false
        view.addAutoLayout(banner)
        NSLayoutConstraint.activate([
            banner.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            banner.centerYAnchor.constraint(equalTo: view.centerYAnchor, constant: -20)
        ])
    }

    private func divider() -> UIView {
        let v = UIView()
        v.backgroundColor = Theme.inkTrack
        v.translatesAutoresizingMaskIntoConstraints = false
        v.widthAnchor.constraint(equalToConstant: 1).isActive = true
        v.heightAnchor.constraint(equalToConstant: 30).isActive = true
        return v
    }

    // MARK: Level lifecycle

    private func loadLevel(_ level: Level) {
        self.level = level
        resultOverlay?.removeFromSuperview()
        resultOverlay = nil
        pauseOverlay?.removeFromSuperview()
        pauseOverlay = nil
        ended = false
        joystick.reset()

        let profile = GameStore.shared.profile
        let game = PlanetGame(level: level, upgrades: profile.upgradeLevels, highQuality: profile.settings.highGraphics)
        game.delegate = self
        self.game = game
        scnView.scene = game.scene
        scnView.pointOfView = game.cameraNode
        scnView.isPlaying = true

        shown = (-1, -1, -1, -1, -1)
        parLabel.text = "PAR \(Format.time(Double(level.parTime)))"
        woodBar.setProgress(0, animated: false)
        updateHUD()
        setControls(visible: false, animated: false)
        topBar.alpha = 0
        ecoRing.alpha = 0

        bannerTitle.text = level.title
        bannerSubtitle.text = "Deliver \(level.goal) wood to the launch pad · Par \(Format.time(Double(level.parTime)))"
        banner.alpha = 0
        banner.transform = CGAffineTransform(scaleX: 0.9, y: 0.9)
        UIView.animate(withDuration: 0.4, delay: 0.15, options: [.curveEaseOut]) {
            self.banner.alpha = 1
            self.banner.transform = .identity
        }

        game.playIntro { [weak self] in
            guard let self = self else { return }
            self.setControls(visible: true, animated: true)
            UIView.animate(withDuration: 0.4) {
                self.topBar.alpha = 1
                self.ecoRing.alpha = 1
            }
            UIView.animate(withDuration: 0.5, delay: 0.8, options: []) {
                self.banner.alpha = 0
            }
        }
    }

    private func setControls(visible: Bool, animated: Bool) {
        let apply = {
            for c in self.controls { c.alpha = visible ? 1 : 0 }
        }
        for c in controls { c.isUserInteractionEnabled = visible }
        if animated {
            UIView.animate(withDuration: 0.35, animations: apply)
        } else {
            apply()
        }
    }

    // MARK: Frame loop

    private func tick(_ dt: Double) {
        game?.update(dt: dt)
        updateHUD()
    }

    // MARK: HUD

    private func updateHUD() {
        guard let game = game else { return }
        let s = game.stats
        if s.delivered != shown.wood {
            shown.wood = s.delivered
            woodLabel.text = "\(s.delivered) / \(level.goal)"
            woodBar.setProgress(CGFloat(s.delivered) / CGFloat(max(1, level.goal)), animated: true)
        }
        if s.cargo != shown.cargo {
            shown.cargo = s.cargo
            cargoLabel.text = "\(s.cargo)/\(game.capacity)"
            cargoLabel.textColor = s.cargo >= game.capacity ? Theme.inkRed : Theme.ink
        }
        let seconds = Int(s.elapsed)
        if seconds != shown.seconds {
            shown.seconds = seconds
            timeLabel.text = Format.time(s.elapsed)
            timeLabel.textColor = s.elapsed > Double(level.parTime) ? Theme.inkRed : Theme.ink
        }
        if s.combo != shown.combo {
            let grew = s.combo > shown.combo
            shown.combo = s.combo
            comboLabel.text = "×\(max(s.combo, 1))"
            let visible = s.combo >= 2
            comboStack.alpha = visible ? 1 : 0.25
            if visible && grew { comboLabel.pop(scale: 1.35) }
        }
        if abs(s.eco - shown.eco) > 0.001 {
            shown.eco = s.eco
            ecoRing.valueLabel.text = Format.percent(s.eco)
            ecoRing.colors = s.eco >= LevelCatalog.ecoTarget ? Theme.mint : Theme.gold
            ecoRing.setProgress(CGFloat(s.eco), animated: true)
        }
    }

    private func showToast(_ text: String, color: UIColor = Theme.ink) {
        toastLabel.text = text
        toastLabel.textColor = color
        toast.layer.removeAllAnimations()
        toast.transform = CGAffineTransform(translationX: 0, y: -8)
        UIView.animate(withDuration: 0.25, animations: {
            self.toast.alpha = 1
            self.toast.transform = .identity
        }, completion: { _ in
            UIView.animate(withDuration: 0.35, delay: 1.6, options: [.beginFromCurrentState, .allowUserInteraction]) {
                self.toast.alpha = 0
            }
        })
    }

    /// Floating "+12" text that rises from a point in the 3D world.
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
        label.transform = CGAffineTransform(scaleX: 0.5, y: 0.5)
        UIView.animate(withDuration: 0.25, delay: 0, usingSpringWithDamping: 0.5, initialSpringVelocity: 0.8,
                       options: []) {
            label.transform = CGAffineTransform(scaleX: 1.15, y: 1.15)
        }
        UIView.animate(withDuration: 1.0, delay: 0.2, options: [.curveEaseOut], animations: {
            label.center.y -= 60
            label.alpha = 0
        }, completion: { _ in label.removeFromSuperview() })
    }

    // MARK: Actions

    private func pause() {
        guard !ended, game.isRunning, pauseOverlay == nil else { return }
        game.setPaused(true)
        joystick.reset()
        let overlay = PauseOverlayView(level: level)
        overlay.onResume = { [weak self] in self?.resume() }
        overlay.onRestart = { [weak self] in
            guard let self = self else { return }
            self.recordQuitIfNeeded()
            self.loadLevel(self.level)
        }
        overlay.onQuit = { [weak self] in
            self?.recordQuitIfNeeded()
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
        if game?.isRunning == true { pause() }
    }

    /// Quit runs are saved to History once something happened. They earn no XP or
    /// crystals; their chopped, planted and wood still count in lifetime totals.
    private func recordQuitIfNeeded() {
        guard !ended, let game = game else { return }
        ended = true
        let s = game.stats
        guard s.chopped > 0 || s.delivered > 0 || s.elapsed > 15 else { return }
        GameStore.shared.record(game.summary(completed: false), snapshot: scnView.snapshot())
    }

    private func close() {
        ticker.stop()
        let onClose = self.onClose
        dismiss(animated: true) { onClose?() }
    }

    // MARK: Finish

    private func handleGoalReached() {
        ended = true
        setControls(visible: false, animated: true)
        joystick.reset()
        Haptics.success()
        AudioManager.shared.play(.win)
        showToast("Goal reached! Launching the last rocket…", color: Theme.inkTeal)
        game.playFinishCamera { [weak self] in
            self?.showResults()
        }
    }

    private func showResults() {
        let summary = game.summary(completed: true)
        let store = GameStore.shared
        let previousStars = store.stars(for: level)
        let previousBest = store.bestTime(for: level)
        // Every level finish saves a picture of the whole planet for History.
        store.record(summary, snapshot: scnView.snapshot())

        let isNewBest = summary.stars > previousStars || (previousBest.map { summary.time < $0 } ?? true)
        let next = LevelCatalog.next(after: level)
        let overlay = ResultOverlayView()
        overlay.onRetry = { [weak self] in
            guard let self = self else { return }
            self.loadLevel(self.level)
        }
        overlay.onHome = { [weak self] in self?.close() }
        overlay.onNext = { [weak self] in
            guard let self = self else { return }
            if let next = next, store.isUnlocked(next) {
                self.loadLevel(next)
            } else {
                self.close()
            }
        }
        UIView.animate(withDuration: 0.3) {
            self.topBar.alpha = 0
            self.ecoRing.alpha = 0
        }
        let size = scnView.bounds.size
        game.panForResults(aspect: Float(size.width / max(size.height, 1)))
        view.addSubview(overlay)
        overlay.pinEdges(to: view)
        overlay.present(summary: summary, isNewBest: isNewBest, nextLevel: next,
                        nextUnlocked: next.map { store.isUnlocked($0) } ?? false)
        resultOverlay = overlay
    }
}

// MARK: - PlanetGameDelegate

extension GameViewController: PlanetGameDelegate {
    func game(_ game: PlanetGame, didTrigger event: PlanetGame.Event) {
        switch event {
        case let .chopped(wood, combo, at, kind):
            Haptics.thump(intensity: kind == .golden ? 1 : 0.75)
            AudioManager.shared.play(kind == .golden ? .golden : .chop)
            let color = kind == .golden ? Theme.goldSolid : (kind == .big ? Theme.pinkSolid : .white)
            floatText("+\(wood)", color: color, at: at, size: kind == .golden ? 30 : 24)
            if combo >= 2 {
                floatText("×\(combo)", color: Theme.goldSolid, at: at + game.cameraNode.simdWorldUp * 1.2, size: 18)
            }
            if kind == .golden { showToast("Golden tree! +5 wood", color: Theme.inkOrange) }
        case let .delivered(amount, at):
            Haptics.success()
            AudioManager.shared.play(.deliver)
            floatText("+\(amount)", color: Theme.mintSolid, at: at, size: 34)
            woodLabel.pop(scale: 1.25)
        case let .planted(at):
            Haptics.tap()
            AudioManager.shared.play(.plant)
            floatText("Sapling", color: Theme.mintSolid, at: at + game.cameraNode.simdWorldUp * 1.0, size: 16)
        case .cargoFull:
            Haptics.warning()
            AudioManager.shared.play(.error)
            showToast("No room on the truck: deliver at the glowing launch pad", color: Theme.inkRed)
            cargoLabel.shake()
        case .noStumpNearby:
            Haptics.warning()
            AudioManager.shared.play(.error)
            showToast("Drive closer to a stump to replant", color: Theme.inkSoft)
            plantButton.shake()
        case .bumped:
            Haptics.bump()
            AudioManager.shared.play(.bump, volume: 0.8)
        }
    }

    func gameDidReachGoal(_ game: PlanetGame) {
        handleGoalReached()
    }
}
