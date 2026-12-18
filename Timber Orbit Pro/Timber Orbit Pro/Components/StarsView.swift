//
//  StarsView.swift
//  Timber Orbit Pro
//

import UIKit

/// Three stars in a row. Gold 3D stars for earned, dim outlines for the rest.
final class StarsView: UIView {
    private let stack = UIStackView()
    private var imageViews: [UIImageView] = []
    private let starSize: CGFloat
    private let onLight: Bool

    /// `onLight` for stars on the cream boards.
    init(size: CGFloat = 14, spacing: CGFloat = 2, onLight: Bool = false) {
        starSize = size
        self.onLight = onLight
        super.init(frame: .zero)
        isUserInteractionEnabled = false
        stack.axis = .horizontal
        stack.spacing = spacing
        stack.alignment = .center
        stack.distribution = .equalSpacing
        for _ in 0..<3 {
            let iv = UIImageView(image: Theme.starImage(size: size, filled: false, onLight: onLight))
            iv.contentMode = .scaleAspectFit
            imageViews.append(iv)
            stack.addArrangedSubview(iv)
        }
        addAutoLayout(stack)
        stack.pinEdges(to: self)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func set(_ count: Int) {
        for (i, iv) in imageViews.enumerated() {
            iv.image = Theme.starImage(size: starSize, filled: i < count, onLight: onLight)
            iv.transform = .identity
            iv.alpha = 1
            iv.layer.shadowOpacity = 0
        }
    }

    /// Stars drop in and bounce one by one.
    func animateDrop(_ count: Int, delay: TimeInterval = 0, onEachStar: ((Int) -> Void)? = nil) {
        set(0)
        for i in 0..<3 {
            let iv = imageViews[i]
            guard i < count else { continue }
            iv.alpha = 0
            iv.transform = CGAffineTransform(translationX: 0, y: -60).scaledBy(x: 1.8, y: 1.8)
            let start = delay + Double(i) * 0.35
            DispatchQueue.main.asyncAfter(deadline: .now() + start) {
                iv.image = Theme.starImage(size: self.starSize, filled: true)
                iv.layer.shadowColor = Theme.goldSolid.cgColor
                iv.layer.shadowRadius = 8
                iv.layer.shadowOffset = .zero
                iv.layer.shadowOpacity = 0.6
                onEachStar?(i)
                if Motion.reduced {
                    UIView.animate(withDuration: 0.25) {
                        iv.alpha = 1
                        iv.transform = .identity
                    }
                } else {
                    UIView.animate(withDuration: 0.55, delay: 0, usingSpringWithDamping: 0.45,
                                   initialSpringVelocity: 0.6, options: []) {
                        iv.alpha = 1
                        iv.transform = .identity
                    }
                }
            }
        }
    }
}
