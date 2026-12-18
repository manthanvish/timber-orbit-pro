//
//  HistoryViewController.swift
//  Timber Orbit Pro
//
//  Runs newest first with a filter (All / Completed / Quit) and a summary row.
//  Tapping a row flips it over into a detail page; rows swipe to delete.
//

import UIKit

final class HistoryViewController: UIViewController, UITableViewDataSource, UITableViewDelegate {
    enum Filter: Int, CaseIterable {
        case all, completed, quit

        var title: String {
            switch self {
            case .all: return "All"
            case .completed: return "Completed"
            case .quit: return "Quit"
            }
        }
    }

    private let header = ScreenHeaderView(title: "History")
    private let filterButtons = Filter.allCases.map { GradientButton(title: $0.title) }
    private let runsTile = SummaryTileView(caption: "Runs", icon: "flag.fill", tint: Theme.inkBlue)
    private let starsTile = SummaryTileView(caption: "Stars", icon: "star.fill", tint: Theme.inkOrange)
    private let woodTile = SummaryTileView(caption: "Wood", icon: "cube.box.fill", tint: Theme.inkRed)
    private let ecoTile = SummaryTileView(caption: "Avg eco", icon: "leaf.fill", tint: Theme.inkTeal)
    private let tableView = UITableView(frame: .zero, style: .plain)
    private let emptyLabel = UILabel.make("No runs yet. Play a level and your planet snapshots land here.",
                                          font: Theme.rounded(14, .semibold), color: Theme.caption,
                                          alignment: .center, lines: 2)
    private let flip = FlipTransition()
    private var filter: Filter = .all
    private var runs: [RunRecord] = []
    private var lastOffset: CGFloat = 0
    /// True while this screen is the one changing the store (e.g. swipe-delete),
    /// so the change notification doesn't reload the table mid-animation.
    private var applyingOwnChange = false

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .clear

        for (i, button) in filterButtons.enumerated() {
            button.onTap = { [weak self] in self?.setFilter(Filter(rawValue: i) ?? .all) }
            header.accessoryStack.insertArrangedSubview(button, at: i)
            button.heightAnchor.constraint(equalToConstant: 32).isActive = true
        }
        header.accessoryStack.setCustomSpacing(16, after: filterButtons.last!)

        let summary = UIStackView(arrangedSubviews: [runsTile, starsTile, woodTile, ecoTile])
        summary.axis = .horizontal
        summary.spacing = 10
        summary.distribution = .fillEqually

        tableView.backgroundColor = .clear
        tableView.separatorStyle = .none
        tableView.showsVerticalScrollIndicator = false
        tableView.rowHeight = 96
        tableView.dataSource = self
        tableView.delegate = self
        tableView.register(RunCell.self, forCellReuseIdentifier: RunCell.reuseID)
        tableView.contentInset = UIEdgeInsets(top: 2, left: 0, bottom: 12, right: 0)
        tableView.clipsToBounds = true

        view.addAutoLayout(header, summary, tableView, emptyLabel)
        NSLayoutConstraint.activate([
            header.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            header.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            header.topAnchor.constraint(equalTo: view.topAnchor),
            header.heightAnchor.constraint(equalToConstant: 44),
            summary.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            summary.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            summary.topAnchor.constraint(equalTo: header.bottomAnchor, constant: 10),
            summary.heightAnchor.constraint(equalToConstant: 56),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: -4),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: 4),
            tableView.topAnchor.constraint(equalTo: summary.bottomAnchor, constant: 8),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            emptyLabel.centerXAnchor.constraint(equalTo: tableView.centerXAnchor),
            emptyLabel.centerYAnchor.constraint(equalTo: tableView.centerYAnchor),
            emptyLabel.widthAnchor.constraint(lessThanOrEqualToConstant: 360)
        ])
        header.onBack = { [weak self] in self?.rootController?.show(.home, animated: true) }
        NotificationCenter.default.addObserver(self, selector: #selector(reload), name: GameStore.didChange, object: nil)
        setFilter(.all)
    }

    deinit { NotificationCenter.default.removeObserver(self) }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        reload()
    }

    private func setFilter(_ f: Filter) {
        filter = f
        for (i, b) in filterButtons.enumerated() { b.isOn = i == f.rawValue }
        reload()
    }

    @objc private func reload() {
        refresh(reloadTable: !applyingOwnChange)
    }

    private func refresh(reloadTable: Bool) {
        let all = GameStore.shared.runs
        switch filter {
        case .all: runs = all
        case .completed: runs = all.filter { $0.completed }
        case .quit: runs = all.filter { !$0.completed }
        }
        header.crystalPill.setCrystals(GameStore.shared.profile.crystals)
        runsTile.valueLabel.text = "\(runs.count)"
        starsTile.valueLabel.text = "\(runs.reduce(0) { $0 + $1.stars })"
        woodTile.valueLabel.text = Format.count(runs.reduce(0) { $0 + $1.wood })
        let avgEco = runs.isEmpty ? 0 : runs.reduce(0) { $0 + $1.eco } / Double(runs.count)
        ecoTile.valueLabel.text = runs.isEmpty ? "–" : Format.percent(avgEco)
        emptyLabel.isHidden = !runs.isEmpty
        emptyLabel.text = filter == .all
            ? "No runs yet. Play a level and your planet snapshots land here."
            : "No \(filter.title.lowercased()) runs yet."
        if reloadTable { tableView.reloadData() }
    }

    // MARK: Table

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        runs.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: RunCell.reuseID, for: indexPath)
        (cell as? RunCell)?.configure(run: runs[indexPath.row])
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        guard let cell = tableView.cellForRow(at: indexPath) as? RunCell else { return }
        Haptics.tap()
        let detail = RunDetailViewController(run: runs[indexPath.row])
        flip.sourceView = cell.card
        detail.transitioningDelegate = flip
        detail.modalPresentationStyle = .fullScreen
        detail.onPlayAgain = { [weak self] level in
            self?.rootController?.play(level, from: nil)
        }
        present(detail, animated: true)
    }

    func tableView(_ tableView: UITableView,
                   trailingSwipeActionsConfigurationForRowAt indexPath: IndexPath) -> UISwipeActionsConfiguration? {
        let run = runs[indexPath.row]
        let delete = UIContextualAction(style: .destructive, title: "Delete") { [weak self] _, _, done in
            guard let self = self, let row = self.runs.firstIndex(where: { $0.id == run.id }) else { return done(false) }
            // The store update refreshes `runs` and the summary; the row animates out.
            self.applyingOwnChange = true
            GameStore.shared.deleteRun(run)
            self.applyingOwnChange = false
            tableView.deleteRows(at: [IndexPath(row: row, section: 0)], with: .automatic)
            Haptics.tap()
            done(true)
        }
        delete.image = UIImage.symbol("trash.fill", size: 16)
        delete.backgroundColor = UIColor(hex: 0xFC2C77)
        return UISwipeActionsConfiguration(actions: [delete])
    }

    // MARK: Scroll tilt (up to 8° while scrolling)

    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        guard !Motion.reduced else { return }
        let delta = scrollView.contentOffset.y - lastOffset
        lastOffset = scrollView.contentOffset.y
        guard scrollView.isDragging || scrollView.isDecelerating else { return }
        let angle = clamp(delta * 0.6, -8, 8) * .pi / 180
        var t = CATransform3D.perspective()
        t = CATransform3DRotate(t, -angle, 1, 0, 0)
        for case let cell as RunCell in tableView.visibleCells {
            cell.card.layer.transform = t
        }
    }

    func scrollViewDidEndDecelerating(_ scrollView: UIScrollView) { settleCards() }

    func scrollViewDidEndDragging(_ scrollView: UIScrollView, willDecelerate decelerate: Bool) {
        if !decelerate { settleCards() }
    }

    private func settleCards() {
        for case let cell as RunCell in tableView.visibleCells {
            cell.card.resetTilt()
        }
    }
}
