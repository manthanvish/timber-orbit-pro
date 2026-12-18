//
//  InfoViewController.swift
//  Timber Orbit Pro
//
//  About Us and Privacy Policy pages, opened from Settings.
//

import UIKit

final class InfoViewController: UIViewController {
    enum Kind { case about, privacy }

    private let kind: Kind

    init(kind: Kind) {
        self.kind = kind
        super.init(nibName: nil, bundle: nil)
        modalPresentationStyle = .fullScreen
        modalTransitionStyle = .crossDissolve
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override var prefersStatusBarHidden: Bool { true }
    override var supportedInterfaceOrientations: UIInterfaceOrientationMask { .landscape }

    override func viewDidLoad() {
        super.viewDidLoad()
        let background = SpaceBackgroundView(parallax: false)
        view.addSubview(background)
        background.pinEdges(to: view)

        let header = ScreenHeaderView(title: kind == .about ? "About Us" : "Privacy Policy",
                                      subtitle: kind == .about ? "The story of Timber Orbit Pro"
                                                               : "Last updated November 2026")
        header.crystalPill.isHidden = true
        header.titleLabel.textColor = .white
        header.backButton.accessibilityLabel = "Back to Settings"
        header.onBack = { [weak self] in self?.dismiss(animated: true) }

        // Left: badge
        let badgeCard = GlassCardView(skin: .squareBoard)
        let badge = UIStackView()
        badge.axis = .vertical
        badge.alignment = .center
        badge.spacing = 8
        if kind == .about {
            let logo = UIImageView(image: UIImage(named: "Logo"))
            logo.contentMode = .scaleAspectFit
            logo.setContentCompressionResistancePriority(.defaultLow, for: .vertical)
            logo.setContentHuggingPriority(.defaultLow, for: .vertical)
            badge.addArrangedSubview(logo)
            logo.widthAnchor.constraint(equalTo: logo.heightAnchor).isActive = true
            badge.addArrangedSubview(UILabel.make(versionText, font: Theme.rounded(13, .heavy),
                                                  color: Theme.inkSoft, alignment: .center))
        } else {
            let shield = UIImageView(image: UIImage.symbol("lock.shield.fill", size: 54, weight: .bold))
            shield.tintColor = Theme.inkTeal
            shield.contentMode = .center
            shield.setContentHuggingPriority(.required, for: .vertical)
            // Equal spacers keep the group centred vertically.
            let top = UIView(), bottom = UIView()
            let caption = UILabel.make("No data collected", font: Theme.title(17),
                                       color: Theme.ink, alignment: .center, lines: 2)
            [top, shield, caption, bottom].forEach { badge.addArrangedSubview($0) }
            top.heightAnchor.constraint(equalTo: bottom.heightAnchor).isActive = true
        }
        badgeCard.contentView.addAutoLayout(badge)
        badge.pinEdges(to: badgeCard.contentView, insets: UIEdgeInsets(top: 14, left: 12, bottom: 14, right: 12))

        // Right: text
        let textCard = GlassCardView(skin: .landscapeBoard)
        let textView = UITextView()
        textView.isEditable = false
        textView.backgroundColor = .clear
        textView.textContainerInset = UIEdgeInsets(top: 6, left: 4, bottom: 6, right: 4)
        textView.attributedText = Self.document(kind == .about ? Self.aboutSections : Self.privacySections)
        textView.indicatorStyle = .black
        textView.adjustsFontForContentSizeCategory = false
        textCard.contentView.addAutoLayout(textView)
        textView.pinEdges(to: textCard.contentView, insets: UIEdgeInsets(top: 8, left: 12, bottom: 8, right: 8))

        view.addAutoLayout(header, badgeCard, textCard)
        let safe = view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            header.topAnchor.constraint(equalTo: safe.topAnchor, constant: 12),
            header.leadingAnchor.constraint(equalTo: safe.leadingAnchor, constant: 16),
            header.trailingAnchor.constraint(equalTo: safe.trailingAnchor, constant: -16),
            header.heightAnchor.constraint(equalToConstant: 52),

            badgeCard.leadingAnchor.constraint(equalTo: safe.leadingAnchor, constant: 16),
            badgeCard.topAnchor.constraint(equalTo: header.bottomAnchor, constant: 12),
            badgeCard.bottomAnchor.constraint(equalTo: safe.bottomAnchor, constant: -14),
            badgeCard.widthAnchor.constraint(equalTo: safe.widthAnchor, multiplier: 0.3),

            textCard.leadingAnchor.constraint(equalTo: badgeCard.trailingAnchor, constant: 14),
            textCard.trailingAnchor.constraint(equalTo: safe.trailingAnchor, constant: -16),
            textCard.topAnchor.constraint(equalTo: badgeCard.topAnchor),
            textCard.bottomAnchor.constraint(equalTo: badgeCard.bottomAnchor)
        ])
    }

    // MARK: Content

    private var versionText: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = info?["CFBundleVersion"] as? String ?? "1"
        return "Version \(version) (\(build))"
    }

    private static let aboutSections: [(String, String)] = [
        ("Our game", "Timber Orbit Pro is a calm, colourful game made for people who love cosy games, tiny worlds and forests. Looking after nature is the whole point: every tree you chop can be planted again."),
        ("Our idea", "What if a whole forest fitted on a planet you could drive around in a minute? Every level is a tiny low-poly world. You chop trees for wood, but you also replant, so each planet stays green while you finish your job."),
        ("How to play", "Drive your saw-truck with the joystick and touch trees with the saw to chop them. Carry the logs to the glowing launch pad before your truck is full, and tap Plant beside a stump to grow a new sapling. Golden trees give bonus wood, and quick chops in a row build a combo."),
        ("Stars and planets", "Finish a level for one star, beat the par time for two, and keep the eco balance high for three. Sprout, Dune, Frost and Ember each have three levels, and stars unlock the next planet."),
        ("Garage", "Spend the crystals you earn in the Garage on a longer-reaching saw, a faster engine and a bigger cargo bed."),
        ("Seed Drop", "Our one-tap arcade game. Drop seeds from the drone onto the stumps of a spinning planet, avoid the rocks and chain plants for combos. How many planets can you restore?"),
        ("History", "Every finished level is saved with its time, wood, eco balance and a picture of your planet."),
        ("Made with care", "Every 3D model and sound in the game is generated in code on your iPhone. There are no ads, no in-app purchases and no accounts. It plays fully offline, anywhere."),
        ("Thank you", "Thanks for playing and for planting. If you enjoy Timber Orbit Pro, a rating on the App Store helps us a lot.")
    ]

    private static let privacySections: [(String, String)] = [
        ("Overview", "This Privacy Policy explains how Timber Orbit Pro (\"the app\") handles your information. In short: the app does not collect, store on any server, share or sell any personal information."),
        ("Information we collect", "None. The app has no sign-up or account, and it does not ask for your name, email, phone number or any other personal details. The pilot name shown in the game is only a label inside the app."),
        ("Information stored on your device", "To keep your game going, the app saves the following only on your iPhone: crystals, stars, best times, upgrades, totals such as trees chopped and planted, your Seed Drop best score, your settings, and your level history with planet pictures. This data never leaves your device, except as part of your own iCloud or computer backups."),
        ("Planet pictures", "The pictures in History are screenshots of the game world, taken inside the app. The app does not use your camera and cannot see your Photos library."),
        ("Permissions", "The app does not ask for any permissions. It does not use the internet, camera, microphone, location, contacts, Bluetooth, Health data or your photo library."),
        ("Analytics, ads and tracking", "The app contains no analytics, no advertising, no third-party SDKs and no tracking of any kind, and it does not track you across other apps or websites."),
        ("Sound and haptics", "Sounds are generated on your iPhone and haptics use the built-in vibration motor. Neither records or sends anything."),
        ("Children's privacy", "The app is suitable for all ages. Because it collects no information from anyone, it collects no information from children under 13."),
        ("Deleting your data", "Tap Reset progress in Settings to delete all saved progress, history and pictures from this iPhone. Deleting the app also removes everything it saved."),
        ("Security", "Your data stays inside the app's private storage on your iPhone, protected by iOS and your device passcode."),
        ("Changes to this policy", "If this policy changes, the new version will be included in an app update and the date at the top of this page will change."),
        ("Contact us", "If you have any question about this policy or your privacy, please contact us through the support link on the app's App Store page.")
    ]

    private static func document(_ sections: [(String, String)]) -> NSAttributedString {
        let result = NSMutableAttributedString()
        let body = NSMutableParagraphStyle()
        body.lineSpacing = 3
        body.paragraphSpacing = 12
        let heading = NSMutableParagraphStyle()
        heading.paragraphSpacing = 3
        for (title, text) in sections {
            result.append(NSAttributedString(string: title + "\n", attributes: [
                .font: Theme.title(17), .foregroundColor: Theme.ink, .paragraphStyle: heading
            ]))
            result.append(NSAttributedString(string: text + "\n", attributes: [
                .font: Theme.rounded(14, .semibold), .foregroundColor: Theme.inkSoft, .paragraphStyle: body
            ]))
        }
        return result
    }
}
