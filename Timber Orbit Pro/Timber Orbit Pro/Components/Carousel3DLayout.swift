//
//  Carousel3DLayout.swift
//  Timber Orbit Pro
//
//  Cover-flow layout: the centred card faces you, side cards turn away in perspective.
//

import UIKit

final class Carousel3DLayout: UICollectionViewFlowLayout {
    var maxRotationDegrees: CGFloat = 40
    var minScale: CGFloat = 0.82
    var minAlpha: CGFloat = 0.55

    override init() {
        super.init()
        scrollDirection = .horizontal
        minimumLineSpacing = 0
        minimumInteritemSpacing = 0
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func prepare() {
        if let cv = collectionView {
            let inset = max(0, (cv.bounds.width - itemSize.width) / 2)
            let vertical = max(0, (cv.bounds.height - itemSize.height) / 2)
            sectionInset = UIEdgeInsets(top: vertical, left: inset, bottom: vertical, right: inset)
            cv.decelerationRate = .fast
        }
        super.prepare()
    }

    override func shouldInvalidateLayout(forBoundsChange newBounds: CGRect) -> Bool { true }

    override func layoutAttributesForElements(in rect: CGRect) -> [UICollectionViewLayoutAttributes]? {
        guard let cv = collectionView,
              let base = super.layoutAttributesForElements(in: rect.insetBy(dx: -itemSize.width, dy: 0)) else { return nil }
        let centerX = cv.contentOffset.x + cv.bounds.width / 2
        let step = itemSize.width + minimumLineSpacing
        return base.compactMap { original in
            guard let a = original.copy() as? UICollectionViewLayoutAttributes else { return nil }
            let d = (a.center.x - centerX) / max(step, 1)
            apply(distance: d, to: a)
            return a
        }
    }

    override func layoutAttributesForItem(at indexPath: IndexPath) -> UICollectionViewLayoutAttributes? {
        guard let cv = collectionView,
              let a = super.layoutAttributesForItem(at: indexPath)?.copy() as? UICollectionViewLayoutAttributes else { return nil }
        let centerX = cv.contentOffset.x + cv.bounds.width / 2
        let d = (a.center.x - centerX) / max(itemSize.width + minimumLineSpacing, 1)
        apply(distance: d, to: a)
        return a
    }

    private func apply(distance d: CGFloat, to a: UICollectionViewLayoutAttributes) {
        let clamped = clamp(d, -1.5, 1.5)
        let amount = min(abs(d), 1)
        let angle = clamped * maxRotationDegrees * .pi / 180
        let scale = 1 - amount * (1 - minScale)
        var t = CATransform3D.perspective(800)
        // Pull side cards toward the centre a little so they tuck behind it.
        t = CATransform3DTranslate(t, -clamped * itemSize.width * 0.12, 0, -amount * 60)
        t = CATransform3DScale(t, scale, scale, 1)
        t = CATransform3DRotate(t, angle, 0, 1, 0)
        a.transform3D = t
        a.zIndex = 100 - Int(abs(d) * 10)
        a.alpha = 1 - min(abs(d), 1.5) / 1.5 * (1 - minAlpha)
    }

    override func targetContentOffset(forProposedContentOffset proposed: CGPoint,
                                      withScrollingVelocity velocity: CGPoint) -> CGPoint {
        guard let cv = collectionView else { return proposed }
        let step = itemSize.width + minimumLineSpacing
        guard step > 0 else { return proposed }
        let count = cv.numberOfItems(inSection: 0)
        var index = (proposed.x / step).rounded()
        // Respect flick direction for short swipes.
        let current = (cv.contentOffset.x / step).rounded()
        if abs(velocity.x) > 0.3 && index == current {
            index += velocity.x > 0 ? 1 : -1
        }
        index = clamp(index, 0, CGFloat(max(0, count - 1)))
        return CGPoint(x: index * step, y: proposed.y)
    }

    /// Index of the card nearest the centre.
    func centeredIndex() -> Int {
        guard let cv = collectionView else { return 0 }
        let step = itemSize.width + minimumLineSpacing
        guard step > 0 else { return 0 }
        let count = cv.numberOfItems(inSection: 0)
        return clamp(Int((cv.contentOffset.x / step).rounded()), 0, max(0, count - 1))
    }
}
