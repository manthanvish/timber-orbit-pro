//
//  RunDetailViewController.swift
//  Timber Orbit Pro
//
//  The back of a History card: the full-size planet snapshot and all stats.
//

import UIKit

final class RunDetailViewController: UIViewController {
    var onPlayAgain: ((Level) -> Void)?
    private let run: RunRecord

    init(run: RunRecord) {
        self.run = run
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override var prefersStatusBarHidden: Bool { true }
    override var supportedInterfaceOrientations: UIInterfaceOrientationMask { .landscape }

    override func viewDidLoad() {
        super.viewDidLoad()
        let level = run.level
        let background = SpaceBackgroundView()
        view.addSubview(background)
        background.pinEdges(to: view)

        // Snapshot
        let photoFrame = GlassCardView(skin: .squareBoard)
        let photo = UIImageView(image: GameStore.shared.snapshot(for: run))
        photo.contentMode = .scaleAspectFill
        photo.clipsToBounds = true
        photo.layer.cornerRadius = 18
        photo.layer.cornerCurve = .continuous
        let fallback = GradientView(colors: level?.planet.gradient ?? Theme.aurora)
        fallback.layer.cornerRadius = 18
        fallback.clipsToBounds = true
        let noPhoto = UILabel.make("No snapshot", font: Theme.rounded(14, .bold), color: .white, alignment: .center)
        noPhoto.isHidden = photo.image != nil
        photoFrame.contentView.addAutoLayout(fallback, photo, noPhoto)
        fallback.pinEdges(to: photoFrame.contentView, insets: UIEdgeInsets(top: 2, left: 2, bottom: 2, right: 2))
        photo.pinEdges(to: photoFrame.contentView, insets: UIEdgeInsets(top: 2, left: 2, bottom: 2, right: 2))
        noPhoto.center(in: photoFrame.contentView)

        // Stats
        let statsCard = GlassCardView(skin: .landscapeBoard)
        let title = UILabel.make(level?.title ?? run.levelID, font: Theme.title(24), color: Theme.ink)
        let date = UILabel.make(Format.date.string(from: run.date), font: Theme.rounded(12, .bold), color: Theme.inkSoft)
        let stars = StarsView(size: 22, spacing: 4, onLight: true)
        stars.set(run.stars)
        let status = UILabel.make(run.completed ? "Completed" : "Quit before the goal",
                                  font: Theme.rounded(13, .heavy), color: run.completed ? Theme.inkTeal : Theme.inkSoft)
        let par = level.map { Format.time(Double($0.parTime)) } ?? "–"
        let rows: [(String, String, String)] = [
            ("timer", "Time", "\(Format.time(run.time))  (par \(par))"),
            ("cube.box.fill", "Wood delivered", "\(run.wood)\(level.map { " / \($0.goal)" } ?? "")"),
            ("leaf.fill", "Eco balance", Format.percent(run.eco)),
            ("scissors", "Trees chopped", "\(run.chopped)"),
            ("arrow.up.circle.fill", "Trees planted", "\(run.planted)"),
            ("bolt.fill", "Best combo", run.bestCombo >= 2 ? "×\(run.bestCombo)" : "–"),
            ("diamond.fill", "Crystals earned", "+\(run.crystals)")
        ]
        let rowViews = rows.map { detailRow(icon: $0.0, title: $0.1, value: $0.2) }
        let list = UIStackView(arrangedSubviews: rowViews)
        list.axis = .vertical
        list.spacing = 2
        list.distribution = .fillEqually

        let titleBlock = UIStackView(arrangedSubviews: [title, date])
        titleBlock.axis = .vertical
        let headerRow = UIStackView(arrangedSubviews: [titleBlock, UIView(), stars])
        headerRow.axis = .horizontal
        headerRow.alignment = .center
        let statsStack = UIStackView(arrangedSubviews: [headerRow, status, list])
        statsStack.axis = .vertical
        statsStack.spacing = 6
        statsStack.setCustomSpacing(10, after: status)
        statsCard.contentView.addAutoLayout(statsStack)
        statsStack.pinEdges(to: statsCard.contentView, insets: UIEdgeInsets(top: 10, left: 14, bottom: 10, right: 14))

        let close = DepthButton(title: nil, icon: "xmark", shape: .circle, iconSize: 15)
        close.accessibilityLabel = "Close"
        close.onTap = { [weak self] in self?.dismiss(animated: true) }
        let again = DepthButton(title: "Play again", icon: "play.fill", fontSize: 15)
        again.isHidden = level == nil || !(level.map { GameStore.shared.isUnlocked($0) } ?? false)
        again.onTap = { [weak self] in
            guard let self = self, let level = level else { return }
            let play = self.onPlayAgain
            self.dismiss(animated: true) { play?(level) }
        }

        view.addAutoLayout(photoFrame, statsCard, close, again)
        let safe = view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            // Same margins as the other screens: inside the safe area on both sides.
            close.leadingAnchor.constraint(equalTo: safe.leadingAnchor, constant: 16),
            close.topAnchor.constraint(equalTo: view.topAnchor, constant: 12),
            close.widthAnchor.constraint(equalToConstant: 48),
            close.heightAnchor.constraint(equalToConstant: 48),

            photoFrame.leadingAnchor.constraint(equalTo: close.trailingAnchor, constant: 14),
            photoFrame.topAnchor.constraint(equalTo: view.topAnchor, constant: 12),
            photoFrame.bottomAnchor.constraint(equalTo: safe.bottomAnchor, constant: -8),
            photoFrame.widthAnchor.constraint(equalTo: safe.widthAnchor, multiplier: 0.47),

            statsCard.leadingAnchor.constraint(equalTo: photoFrame.trailingAnchor, constant: 14),
            statsCard.trailingAnchor.constraint(equalTo: safe.trailingAnchor, constant: -16),
            statsCard.topAnchor.constraint(equalTo: view.topAnchor, constant: 12),
            statsCard.bottomAnchor.constraint(equalTo: again.topAnchor, constant: -10),

            again.leadingAnchor.constraint(equalTo: statsCard.leadingAnchor),
            again.trailingAnchor.constraint(equalTo: statsCard.trailingAnchor),
            again.bottomAnchor.constraint(equalTo: safe.bottomAnchor, constant: -8),
            again.heightAnchor.constraint(equalToConstant: again.isHidden ? 0 : 54)
        ])
    }

    private func detailRow(icon: String, title: String, value: String) -> UIView {
        let iv = UIImageView(image: UIImage.symbol(icon, size: 13, weight: .bold))
        iv.tintColor = Theme.inkSoft
        iv.contentMode = .center
        iv.widthAnchor.constraint(equalToConstant: 20).isActive = true
        let t = UILabel.make(title, font: Theme.rounded(13, .bold), color: Theme.inkSoft)
        let v = UILabel.make(value, font: Theme.number(14, .heavy), color: Theme.ink, alignment: .right)
        let row = UIStackView(arrangedSubviews: [iv, t, v])
        row.axis = .horizontal
        row.spacing = 8
        row.alignment = .center
        return row
    }
}
