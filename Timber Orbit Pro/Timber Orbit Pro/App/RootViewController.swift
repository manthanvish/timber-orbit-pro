//
//  RootViewController.swift
//  Timber Orbit Pro
//
//  Space background and the current screen. Home is the hub: its custom
//  buttons open Planets, Garage and History, which return with their back
//  button or a swipe from the left edge. Also launches the game.
//

import UIKit

final class RootViewController: UIViewController {
    enum Screen {
        case home, planets, garage, history
    }

    private let background = SpaceBackgroundView()
    private let container = UIView()
    private var screens: [Screen: UIViewController] = [:]
    private(set) var current: Screen?
    private let zoomTransition = ZoomTransition()
    private var isTransitioning = false

    override var prefersStatusBarHidden: Bool { true }
    override var supportedInterfaceOrientations: UIInterfaceOrientationMask { .landscape }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = Theme.spaceBase
        view.addSubview(background)
        background.pinEdges(to: view)

        view.addAutoLayout(container)
        let safe = view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            container.leadingAnchor.constraint(equalTo: safe.leadingAnchor, constant: 16),
            container.trailingAnchor.constraint(equalTo: safe.trailingAnchor, constant: -16),
            container.topAnchor.constraint(equalTo: view.topAnchor, constant: 12),
            container.bottomAnchor.constraint(equalTo: safe.bottomAnchor, constant: -8)
        ])

        // Swipe in from the left edge to go back Home.
        let edge = UIScreenEdgePanGestureRecognizer(target: self, action: #selector(edgeSwipe(_:)))
        edge.edges = .left
        view.addGestureRecognizer(edge)

        show(.home, animated: false)
    }

    // MARK: Navigation

    private func controller(for screen: Screen) -> UIViewController {
        if let vc = screens[screen] { return vc }
        let vc: UIViewController
        switch screen {
        case .home: vc = DashboardViewController()
        case .planets: vc = PlanetsViewController()
        case .garage: vc = GarageViewController()
        case .history: vc = HistoryViewController()
        }
        screens[screen] = vc
        return vc
    }

    func show(_ screen: Screen, animated: Bool) {
        guard screen != current, !isTransitioning else { return }
        let old = current.flatMap { screens[$0] }
        // Opening a screen from Home pushes forward; returning Home goes back.
        let forward = screen != .home
        current = screen

        let new = controller(for: screen)
        addChild(new)
        new.view.frame = container.bounds
        new.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        container.addSubview(new.view)

        guard animated, let oldVC = old else {
            new.didMove(toParent: self)
            if let oldVC = old { remove(oldVC) }
            return
        }

        isTransitioning = true
        oldVC.willMove(toParent: nil)
        let direction: CGFloat = forward ? 1 : -1
        new.view.alpha = 0
        if !Motion.reduced {
            new.view.layer.transform = pushTransform(dx: 90 * direction, degrees: -14 * direction, scale: 0.92)
        }
        UIView.animate(withDuration: 0.5, delay: 0, usingSpringWithDamping: 0.86, initialSpringVelocity: 0.3,
                       options: [.allowUserInteraction], animations: {
            new.view.alpha = 1
            new.view.layer.transform = CATransform3DIdentity
            oldVC.view.alpha = 0
            if !Motion.reduced {
                oldVC.view.layer.transform = self.pushTransform(dx: -60 * direction, degrees: 10 * direction, scale: 0.95)
            }
        }, completion: { _ in
            oldVC.view.alpha = 1
            oldVC.view.layer.transform = CATransform3DIdentity
            oldVC.view.removeFromSuperview()
            oldVC.removeFromParent()
            new.didMove(toParent: self)
            self.isTransitioning = false
        })
    }

    /// Translate, scale and turn about the vertical axis, in perspective.
    private func pushTransform(dx: CGFloat, degrees: CGFloat, scale: CGFloat) -> CATransform3D {
        var t = CATransform3D.perspective(900)
        t = CATransform3DTranslate(t, dx, 0, 0)
        t = CATransform3DScale(t, scale, scale, 1)
        t = CATransform3DRotate(t, degrees * .pi / 180, 0, 1, 0)
        return t
    }

    private func remove(_ vc: UIViewController) {
        vc.willMove(toParent: nil)
        vc.view.removeFromSuperview()
        vc.removeFromParent()
    }

    @objc private func edgeSwipe(_ g: UIScreenEdgePanGestureRecognizer) {
        guard g.state == .began, current != .home, presentedViewController == nil else { return }
        Haptics.selection()
        show(.home, animated: true)
    }

    // MARK: Game

    /// Opens the game full screen with a zoom-into-the-planet transition.
    func play(_ level: Level, from source: UIView?) {
        guard GameStore.shared.isUnlocked(level), presentedViewController == nil else { return }
        let game = GameViewController(level: level)
        if let source = source, source.window != nil {
            zoomTransition.sourceFrame = source.convert(source.bounds, to: nil)
        } else {
            zoomTransition.sourceFrame = CGRect(x: view.bounds.midX - 60, y: view.bounds.midY - 60, width: 120, height: 120)
        }
        game.transitioningDelegate = zoomTransition
        game.onClose = { [weak self] in
            self?.refreshCurrent()
        }
        Haptics.thump(intensity: 0.5)
        present(game, animated: true)
    }

    /// Opens Seed Drop, the one-tap arcade game, full screen.
    func playSeedDrop(from source: UIView?) {
        guard presentedViewController == nil else { return }
        let game = SeedDropViewController()
        if let source = source, source.window != nil {
            zoomTransition.sourceFrame = source.convert(source.bounds, to: nil)
        } else {
            zoomTransition.sourceFrame = CGRect(x: view.bounds.midX - 60, y: view.bounds.midY - 60, width: 120, height: 120)
        }
        game.transitioningDelegate = zoomTransition
        game.onClose = { [weak self] in
            self?.refreshCurrent()
        }
        Haptics.thump(intensity: 0.5)
        present(game, animated: true)
    }

    private func refreshCurrent() {
        NotificationCenter.default.post(name: GameStore.didChange, object: GameStore.shared)
    }
}
