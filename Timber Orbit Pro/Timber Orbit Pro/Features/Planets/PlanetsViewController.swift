//
//  PlanetsViewController.swift
//  Timber Orbit Pro
//
//  Level select: a 3D cover-flow carousel of planets. Only the centred planet
//  animates; the others show a still render.
//

import UIKit

final class PlanetsViewController: UIViewController, UICollectionViewDataSource, UICollectionViewDelegate {
    private let header = ScreenHeaderView(title: "Planets", subtitle: "4 planets · 12 levels")
    private let layout = Carousel3DLayout()
    private lazy var collectionView = UICollectionView(frame: .zero, collectionViewLayout: layout)
    private let toast = UILabel.make(font: Theme.rounded(12, .bold), color: Theme.caption, alignment: .center)
    private var activeIndex = -1
    private var didInitialScroll = false
    private let planets = PlanetTheme.allCases

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .clear
        collectionView.backgroundColor = .clear
        collectionView.showsHorizontalScrollIndicator = false
        collectionView.clipsToBounds = false
        collectionView.dataSource = self
        collectionView.delegate = self
        collectionView.register(PlanetCardCell.self, forCellWithReuseIdentifier: PlanetCardCell.reuseID)

        view.addAutoLayout(header, collectionView, toast)
        NSLayoutConstraint.activate([
            header.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            header.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            header.topAnchor.constraint(equalTo: view.topAnchor),
            header.heightAnchor.constraint(equalToConstant: 44),
            collectionView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            collectionView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            collectionView.topAnchor.constraint(equalTo: header.bottomAnchor, constant: 6),
            collectionView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            toast.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            toast.bottomAnchor.constraint(equalTo: header.bottomAnchor, constant: 2)
        ])
        header.onBack = { [weak self] in self?.rootController?.show(.home, animated: true) }
        toast.alpha = 0
        NotificationCenter.default.addObserver(self, selector: #selector(reload), name: GameStore.didChange, object: nil)
    }

    deinit { NotificationCenter.default.removeObserver(self) }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        let h = collectionView.bounds.height
        guard h > 0 else { return }
        let size = CGSize(width: min(300, max(230, h * 0.86)), height: h - 12)
        if layout.itemSize != size {
            layout.itemSize = size
            layout.invalidateLayout()
        }
        if !didInitialScroll {
            didInitialScroll = true
            collectionView.layoutIfNeeded()
            scrollToContinuePlanet(animated: false)
        }
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        reload()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        activeIndex = -1
        updateActiveCard(haptic: false)
    }

    @objc private func reload() {
        let store = GameStore.shared
        header.crystalPill.setCrystals(store.profile.crystals)
        header.subtitleLabel.text = "\(store.profile.totalStars)/36 stars · 12 levels"
        for cell in collectionView.visibleCells {
            if let card = cell as? PlanetCardCell, let ip = collectionView.indexPath(for: cell) {
                card.configure(planet: planets[ip.item])
            }
        }
    }

    private func scrollToContinuePlanet(animated: Bool) {
        let planet = GameStore.shared.continueLevel.planet
        guard let index = planets.firstIndex(of: planet) else { return }
        let step = layout.itemSize.width + layout.minimumLineSpacing
        collectionView.setContentOffset(CGPoint(x: CGFloat(index) * step, y: 0), animated: animated)
    }

    // MARK: Data source

    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        planets.count
    }

    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        let cell = collectionView.dequeueReusableCell(withReuseIdentifier: PlanetCardCell.reuseID, for: indexPath)
        if let card = cell as? PlanetCardCell {
            card.configure(planet: planets[indexPath.item])
            card.onPlay = { [weak self] level, source in
                self?.rootController?.play(level, from: source)
            }
            card.onLocked = { [weak self] message in self?.flash(message) }
            card.scene.setActive(indexPath.item == activeIndex && view.window != nil)
        }
        return cell
    }

    // MARK: Scrolling

    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        // Only buzz when the player moves the carousel, not on programmatic scrolls.
        updateActiveCard(haptic: scrollView.isTracking || scrollView.isDecelerating)
    }

    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        // Tapping a side card brings it to the centre.
        let step = layout.itemSize.width + layout.minimumLineSpacing
        collectionView.setContentOffset(CGPoint(x: CGFloat(indexPath.item) * step, y: 0), animated: true)
    }

    private func updateActiveCard(haptic: Bool) {
        let index = layout.centeredIndex()
        guard index != activeIndex else { return }
        activeIndex = index
        if haptic { Haptics.selection() }
        for cell in collectionView.visibleCells {
            guard let card = cell as? PlanetCardCell, let ip = collectionView.indexPath(for: cell) else { continue }
            card.scene.setActive(ip.item == index && view.window != nil)
        }
    }

    private func flash(_ message: String) {
        toast.text = message
        toast.layer.removeAllAnimations()
        UIView.animate(withDuration: 0.2, animations: { self.toast.alpha = 1 }, completion: { _ in
            UIView.animate(withDuration: 0.4, delay: 1.6, options: [], animations: { self.toast.alpha = 0 })
        })
    }
}
