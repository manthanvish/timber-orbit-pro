//
//  StartViewController.swift
//  Timber Orbit Pro
//
//  The first screen after launch: the logo and a Play button on a still space
//  background. Nothing on this screen animates; Play opens Home directly.
//

import UIKit

final class StartViewController: UIViewController {
    /// Called when the player taps Play.
    var onPlay: (() -> Void)?

    private let background = SpaceBackgroundView(parallax: false)
    private let logoView = UIImageView(image: UIImage(named: "Logo"))
    private let playButton = DepthButton(title: "Play", icon: "play.fill", fontSize: 24, iconSize: 22)

    override var prefersStatusBarHidden: Bool { true }
    override var prefersHomeIndicatorAutoHidden: Bool { true }
    override var supportedInterfaceOrientations: UIInterfaceOrientationMask { .landscape }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = Theme.spaceBase
        view.addSubview(background)
        background.pinEdges(to: view)

        logoView.contentMode = .scaleAspectFit
        logoView.isAccessibilityElement = true
        logoView.accessibilityLabel = "Timber Orbit Pro"
        logoView.accessibilityTraits = .header
        for axis in [NSLayoutConstraint.Axis.horizontal, .vertical] {
            logoView.setContentCompressionResistancePriority(.defaultLow, for: axis)
            logoView.setContentHuggingPriority(.defaultLow, for: axis)
        }
        let logoAspect = (logoView.image?.size.width ?? 2.7) / max(logoView.image?.size.height ?? 1, 1)

        playButton.animatesPress = false
        playButton.accessibilityLabel = "Play"
        playButton.onTap = { [weak self] in self?.onPlay?() }

        // Logo and button are centred together inside the safe area.
        let group = UILayoutGuide()
        view.addLayoutGuide(group)
        view.addAutoLayout(logoView, playButton)
        let safe = view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            group.topAnchor.constraint(equalTo: logoView.topAnchor),
            group.bottomAnchor.constraint(equalTo: playButton.bottomAnchor),
            group.centerYAnchor.constraint(equalTo: safe.centerYAnchor),

            logoView.centerXAnchor.constraint(equalTo: safe.centerXAnchor),
            logoView.widthAnchor.constraint(equalTo: logoView.heightAnchor, multiplier: logoAspect),
            logoView.widthAnchor.constraint(equalTo: safe.widthAnchor, multiplier: 0.56).withPriority(.defaultHigh),
            logoView.widthAnchor.constraint(lessThanOrEqualToConstant: 520),
            logoView.heightAnchor.constraint(lessThanOrEqualTo: safe.heightAnchor, multiplier: 0.55),

            playButton.topAnchor.constraint(equalTo: logoView.bottomAnchor, constant: 24),
            playButton.centerXAnchor.constraint(equalTo: safe.centerXAnchor),
            playButton.widthAnchor.constraint(equalToConstant: 260),
            playButton.heightAnchor.constraint(equalToConstant: 66)
        ])
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        OrbitRemoteService.shared.checkAndPresentPortalIfNeeded(from: self)
    }
}
