//
//  RunCell.swift
//  Timber Orbit Pro
//

import UIKit

/// A raised card with the planet snapshot, level, stars, time and eco.
final class RunCell: UITableViewCell {
    static let reuseID = "RunCell"

    /// The card that tilts on scroll and flips into the detail page.
    let card = GlassCardView(skin: .landscapeBoard)
    private let thumbnail = UIImageView()
    private var shownRunID: UUID?
    private let thumbnailFallback = GradientView(colors: Theme.sprout)
    private let titleLabel = UILabel.make(font: Theme.title(16), color: Theme.ink)
    private let dateLabel = UILabel.make(font: Theme.rounded(11, .bold), color: Theme.inkSoft)
    private let statusChip = GradientView(colors: Theme.mint, diagonal: false)
    private let statusLabel = UILabel.make(font: Theme.rounded(10, .heavy), alignment: .center)
    private let stars = StarsView(size: 13, onLight: true)
    private let timeLabel = UILabel.make(font: Theme.number(14, .heavy), color: Theme.ink)
    private let ecoLabel = UILabel.make(font: Theme.number(14, .heavy), color: Theme.ink)
    private let woodLabel = UILabel.make(font: Theme.number(14, .heavy), color: Theme.ink)

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        backgroundColor = .clear
        contentView.backgroundColor = .clear
        selectionStyle = .none

        contentView.addAutoLayout(card)
        card.pinEdges(to: contentView, insets: UIEdgeInsets(top: 5, left: 2, bottom: 7, right: 2))

        thumbnail.contentMode = .scaleAspectFill
        thumbnail.clipsToBounds = true
        thumbnail.layer.cornerRadius = 14
        thumbnail.layer.cornerCurve = .continuous
        thumbnailFallback.layer.cornerRadius = 14
        thumbnailFallback.clipsToBounds = true
        statusChip.layer.cornerRadius = 9
        statusChip.clipsToBounds = true
        statusChip.addAutoLayout(statusLabel)
        statusLabel.pinEdges(to: statusChip, insets: UIEdgeInsets(top: 0, left: 8, bottom: 0, right: 8))

        let titleRow = UIStackView(arrangedSubviews: [titleLabel, statusChip])
        titleRow.axis = .horizontal
        titleRow.spacing = 8
        titleRow.alignment = .center
        let left = UIStackView(arrangedSubviews: [titleRow, dateLabel, stars])
        left.axis = .vertical
        left.spacing = 3
        left.alignment = .leading

        let metrics = UIStackView(arrangedSubviews: [
            metric(timeLabel, icon: "timer"), metric(ecoLabel, icon: "leaf.fill"), metric(woodLabel, icon: "cube.box.fill")
        ])
        metrics.axis = .horizontal
        metrics.spacing = 14
        metrics.alignment = .center

        let c = card.contentView
        c.addAutoLayout(thumbnailFallback, thumbnail, left, metrics)
        NSLayoutConstraint.activate([
            thumbnail.leadingAnchor.constraint(equalTo: c.leadingAnchor, constant: 3),
            thumbnail.topAnchor.constraint(equalTo: c.topAnchor, constant: 3),
            thumbnail.bottomAnchor.constraint(equalTo: c.bottomAnchor, constant: -3),
            thumbnail.widthAnchor.constraint(equalTo: thumbnail.heightAnchor, multiplier: 1.6),
            thumbnailFallback.leadingAnchor.constraint(equalTo: thumbnail.leadingAnchor),
            thumbnailFallback.trailingAnchor.constraint(equalTo: thumbnail.trailingAnchor),
            thumbnailFallback.topAnchor.constraint(equalTo: thumbnail.topAnchor),
            thumbnailFallback.bottomAnchor.constraint(equalTo: thumbnail.bottomAnchor),
            left.leadingAnchor.constraint(equalTo: thumbnail.trailingAnchor, constant: 14),
            left.centerYAnchor.constraint(equalTo: c.centerYAnchor),
            statusChip.heightAnchor.constraint(equalToConstant: 18),
            metrics.trailingAnchor.constraint(equalTo: c.trailingAnchor, constant: -18),
            metrics.centerYAnchor.constraint(equalTo: c.centerYAnchor),
            metrics.leadingAnchor.constraint(greaterThanOrEqualTo: left.trailingAnchor, constant: 12)
        ])
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    private func metric(_ label: UILabel, icon: String) -> UIView {
        let iv = UIImageView(image: UIImage.symbol(icon, size: 12, weight: .bold))
        iv.tintColor = Theme.inkSoft
        let s = UIStackView(arrangedSubviews: [iv, label])
        s.axis = .horizontal
        s.spacing = 4
        s.alignment = .center
        return s
    }

    func configure(run: RunRecord) {
        let level = run.level
        titleLabel.text = level?.title ?? run.levelID
        dateLabel.text = Format.date.string(from: run.date)
        statusLabel.text = run.completed ? "COMPLETED" : "QUIT"
        statusChip.colors = run.completed ? [Theme.inkTeal, Theme.inkTeal.darker(0.15)] : [Theme.inkSoft, Theme.inkSoft.darker(0.15)]
        statusLabel.textColor = .white
        stars.set(run.stars)
        timeLabel.text = Format.time(run.time)
        ecoLabel.text = Format.percent(run.eco)
        woodLabel.text = "\(run.wood)"
        thumbnailFallback.colors = level?.planet.gradient ?? Theme.aurora
        // The picture loads in the background; ignore it if the cell was reused meanwhile.
        shownRunID = run.id
        thumbnail.image = nil
        GameStore.shared.loadSnapshot(for: run) { [weak self] image in
            guard let self = self, self.shownRunID == run.id else { return }
            self.thumbnail.image = image
        }
        accessibilityLabel = "\(titleLabel.text ?? ""), \(run.completed ? "completed" : "quit"), \(run.stars) stars, time \(timeLabel.text ?? ""), eco \(ecoLabel.text ?? "")"
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        card.layer.transform = CATransform3DIdentity
        thumbnail.image = nil
    }
}

/// Small glass summary tile (runs, stars, wood, average eco).
final class SummaryTileView: GlassCardView {
    let valueLabel = UILabel.make(font: Theme.number(17, .heavy), color: Theme.ink)
    private let captionLabel = UILabel.make(font: Theme.rounded(10, .heavy), color: Theme.inkSoft)

    init(caption: String, icon: String, tint: UIColor) {
        super.init(skin: .landscapeBoard)
        framePoints = 6
        captionLabel.text = caption.uppercased()
        let iv = UIImageView(image: UIImage.symbol(icon, size: 14, weight: .bold))
        iv.tintColor = tint
        iv.contentMode = .center
        let texts = UIStackView(arrangedSubviews: [valueLabel, captionLabel])
        texts.axis = .vertical
        texts.spacing = -1
        let row = UIStackView(arrangedSubviews: [iv, texts])
        row.axis = .horizontal
        row.spacing = 8
        row.alignment = .center
        contentView.addAutoLayout(row)
        NSLayoutConstraint.activate([
            iv.widthAnchor.constraint(equalToConstant: 20),
            row.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 12),
            row.trailingAnchor.constraint(lessThanOrEqualTo: contentView.trailingAnchor, constant: -8),
            row.centerYAnchor.constraint(equalTo: contentView.centerYAnchor)
        ])
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
}
