//
//  Card3DView.swift
//  Timber Orbit Pro
//
//  Perspective tilt on touch (m34 = −1/800, up to 8°) plus the two 3D
//  transitions: the card flip for details and the zoom into a planet.
//

import UIKit

/// A container that tilts toward the finger while it is pressed. Touches still
/// reach buttons inside it.
class Card3DView: UIView, UIGestureRecognizerDelegate {
    private let maxTilt: CGFloat = 8

    private lazy var press: UILongPressGestureRecognizer = {
        let g = UILongPressGestureRecognizer(target: self, action: #selector(handlePress(_:)))
        g.minimumPressDuration = 0
        g.cancelsTouchesInView = false
        g.delaysTouchesBegan = false
        g.delegate = self
        return g
    }()

    override init(frame: CGRect) {
        super.init(frame: frame)
        addGestureRecognizer(press)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    @objc private func handlePress(_ g: UILongPressGestureRecognizer) {
        guard !Motion.reduced, bounds.width > 0 else { return }
        switch g.state {
        case .began, .changed:
            let p = g.location(in: self)
            let nx = clamp((p.x / bounds.width) * 2 - 1, -1, 1)
            let ny = clamp((p.y / bounds.height) * 2 - 1, -1, 1)
            UIView.animate(withDuration: 0.15, delay: 0, options: [.beginFromCurrentState, .allowUserInteraction]) {
                // Press the touched side down: tilt away from the finger.
                self.applyTilt(x: nx, y: ny, maxDegrees: self.maxTilt)
            }
        default:
            resetTilt()
        }
    }

    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                           shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool {
        true
    }
}

// MARK: - Zoom into the planet (game launch)

final class ZoomTransition: NSObject, UIViewControllerTransitioningDelegate, UIViewControllerAnimatedTransitioning {
    /// Where the zoom starts, in window coordinates.
    var sourceFrame: CGRect = .zero
    private var presenting = true

    func animationController(forPresented presented: UIViewController, presenting: UIViewController,
                             source: UIViewController) -> UIViewControllerAnimatedTransitioning? {
        self.presenting = true
        return self
    }

    func animationController(forDismissed dismissed: UIViewController) -> UIViewControllerAnimatedTransitioning? {
        presenting = false
        return self
    }

    func transitionDuration(using ctx: UIViewControllerContextTransitioning?) -> TimeInterval {
        presenting ? 0.7 : 0.45
    }

    func animateTransition(using ctx: UIViewControllerContextTransitioning) {
        let container = ctx.containerView
        let duration = transitionDuration(using: ctx)

        if presenting {
            guard let toVC = ctx.viewController(forKey: .to), let toView = ctx.view(forKey: .to) else {
                ctx.completeTransition(false)
                return
            }
            toView.frame = ctx.finalFrame(for: toVC)
            container.addSubview(toView)

            if Motion.reduced || sourceFrame.isEmpty {
                toView.alpha = 0
                UIView.animate(withDuration: 0.3, animations: { toView.alpha = 1 }) { _ in
                    ctx.completeTransition(!ctx.transitionWasCancelled)
                }
                return
            }

            // The menu zooms past the camera while the game grows out of the planet.
            let fromSnapshot = ctx.view(forKey: .from)?.snapshotView(afterScreenUpdates: false)
                ?? ctx.viewController(forKey: .from)?.view.snapshotView(afterScreenUpdates: false)
            let source = container.convert(sourceFrame, from: nil)
            if let snap = fromSnapshot {
                snap.frame = container.bounds
                container.insertSubview(snap, belowSubview: toView)
            }
            let scale = max(source.width / container.bounds.width, 0.15)
            let dx = source.midX - container.bounds.midX
            let dy = source.midY - container.bounds.midY
            toView.transform = CGAffineTransform(translationX: dx, y: dy).scaledBy(x: scale, y: scale)
            toView.alpha = 0
            toView.layer.cornerRadius = 40
            toView.clipsToBounds = true

            let snapScaleX = 1 / scale
            UIView.animate(withDuration: duration, delay: 0, usingSpringWithDamping: 0.92,
                           initialSpringVelocity: 0.2, options: [.curveEaseInOut], animations: {
                toView.transform = .identity
                toView.alpha = 1
                toView.layer.cornerRadius = 0
                fromSnapshot?.transform = CGAffineTransform(translationX: -dx * snapScaleX * 0.5, y: -dy * snapScaleX * 0.5)
                    .scaledBy(x: 2.4, y: 2.4)
                fromSnapshot?.alpha = 0
            }, completion: { _ in
                fromSnapshot?.removeFromSuperview()
                toView.clipsToBounds = false
                ctx.completeTransition(!ctx.transitionWasCancelled)
            })
        } else {
            guard let fromView = ctx.view(forKey: .from) else {
                ctx.completeTransition(false)
                return
            }
            if let toView = ctx.view(forKey: .to) {
                if let toVC = ctx.viewController(forKey: .to) { toView.frame = ctx.finalFrame(for: toVC) }
                container.insertSubview(toView, belowSubview: fromView)
                toView.alpha = 0
                toView.transform = CGAffineTransform(scaleX: 1.08, y: 1.08)
                UIView.animate(withDuration: duration, delay: 0, options: [.curveEaseOut], animations: {
                    toView.alpha = 1
                    toView.transform = .identity
                })
            }
            UIView.animate(withDuration: duration, delay: 0, options: [.curveEaseIn], animations: {
                fromView.alpha = 0
                if !Motion.reduced { fromView.transform = CGAffineTransform(scaleX: 0.85, y: 0.85) }
            }, completion: { _ in
                ctx.completeTransition(!ctx.transitionWasCancelled)
            })
        }
    }
}

// MARK: - Card flip (history details)

final class FlipTransition: NSObject, UIViewControllerTransitioningDelegate, UIViewControllerAnimatedTransitioning {
    weak var sourceView: UIView?
    private var presenting = true

    func animationController(forPresented presented: UIViewController, presenting: UIViewController,
                             source: UIViewController) -> UIViewControllerAnimatedTransitioning? {
        self.presenting = true
        return self
    }

    func animationController(forDismissed dismissed: UIViewController) -> UIViewControllerAnimatedTransitioning? {
        presenting = false
        return self
    }

    func transitionDuration(using ctx: UIViewControllerContextTransitioning?) -> TimeInterval { 0.6 }

    /// Rotate about Y, then scale, then translate, then project.
    private func transform(angle: CGFloat, scaleX: CGFloat, scaleY: CGFloat, dx: CGFloat, dy: CGFloat) -> CATransform3D {
        var t = CATransform3D.perspective(900)
        t = CATransform3DTranslate(t, dx, dy, 0)
        t = CATransform3DScale(t, scaleX, scaleY, 1)
        t = CATransform3DRotate(t, angle, 0, 1, 0)
        return t
    }

    func animateTransition(using ctx: UIViewControllerContextTransitioning) {
        let container = ctx.containerView
        let duration = transitionDuration(using: ctx)
        let half = duration / 2

        // The "card" side is the source cell, the "full" side is the detail screen.
        let detailView: UIView? = presenting ? ctx.view(forKey: .to) : ctx.view(forKey: .from)
        let otherView: UIView? = presenting ? nil : ctx.view(forKey: .to)
        guard let detail = detailView else {
            ctx.completeTransition(false)
            return
        }
        if presenting, let toVC = ctx.viewController(forKey: .to) {
            detail.frame = ctx.finalFrame(for: toVC)
            container.addSubview(detail)
        }
        if let other = otherView {
            if let toVC = ctx.viewController(forKey: .to) { other.frame = ctx.finalFrame(for: toVC) }
            container.insertSubview(other, belowSubview: detail)
        }

        guard let source = sourceView, source.window != nil || !presenting, !Motion.reduced else {
            // Flips become fades with Reduce Motion.
            if presenting { detail.alpha = 0 }
            UIView.animate(withDuration: 0.3, animations: {
                detail.alpha = self.presenting ? 1 : 0
            }, completion: { _ in
                ctx.completeTransition(!ctx.transitionWasCancelled)
            })
            return
        }

        let full = container.bounds
        let card = source.convert(source.bounds, to: container)
        let mid = CGRect(x: (card.minX + full.minX) / 2, y: (card.minY + full.minY) / 2,
                         width: (card.width + full.width) / 2, height: (card.height + full.height) / 2)
        let cardSnap = source.snapshotView(afterScreenUpdates: false) ?? UIView()
        cardSnap.frame = card
        container.addSubview(cardSnap)
        source.alpha = 0

        // Card side transforms (relative to the card's own frame)
        let cardToMid = transform(angle: .pi / 2, scaleX: mid.width / card.width, scaleY: mid.height / card.height,
                                  dx: mid.midX - card.midX, dy: mid.midY - card.midY)
        // Detail side transforms (relative to the full frame)
        let fullAtMid = transform(angle: -.pi / 2, scaleX: mid.width / full.width, scaleY: mid.height / full.height,
                                  dx: mid.midX - full.midX, dy: mid.midY - full.midY)

        // Only snapshots are turned in 3D. The real detail screen always stays
        // untransformed, so it lays out with the correct safe area.
        if presenting {
            detail.layoutIfNeeded()
            let detailSnap = detail.snapshotView(afterScreenUpdates: true) ?? UIView()
            detailSnap.frame = full
            container.addSubview(detailSnap)
            detail.alpha = 0
            detailSnap.layer.transform = fullAtMid
            detailSnap.isHidden = true
            UIView.animate(withDuration: half, delay: 0, options: [.curveEaseIn], animations: {
                cardSnap.layer.transform = cardToMid
            }, completion: { _ in
                cardSnap.isHidden = true
                detailSnap.isHidden = false
                UIView.animate(withDuration: half, delay: 0, options: [.curveEaseOut], animations: {
                    detailSnap.layer.transform = CATransform3DIdentity
                }, completion: { _ in
                    detail.alpha = 1
                    detailSnap.removeFromSuperview()
                    cardSnap.removeFromSuperview()
                    source.alpha = 1
                    ctx.completeTransition(!ctx.transitionWasCancelled)
                })
            })
        } else {
            let detailSnap = detail.snapshotView(afterScreenUpdates: false) ?? UIView()
            detailSnap.frame = full
            container.addSubview(detailSnap)
            container.bringSubviewToFront(cardSnap)
            detail.alpha = 0
            cardSnap.layer.transform = cardToMid
            cardSnap.isHidden = true
            UIView.animate(withDuration: half, delay: 0, options: [.curveEaseIn], animations: {
                detailSnap.layer.transform = fullAtMid
            }, completion: { _ in
                detailSnap.isHidden = true
                cardSnap.isHidden = false
                UIView.animate(withDuration: half, delay: 0, options: [.curveEaseOut], animations: {
                    cardSnap.layer.transform = CATransform3DIdentity
                }, completion: { _ in
                    detailSnap.removeFromSuperview()
                    cardSnap.removeFromSuperview()
                    source.alpha = 1
                    let cancelled = ctx.transitionWasCancelled
                    if cancelled { detail.alpha = 1 }
                    ctx.completeTransition(!cancelled)
                })
            })
        }
    }
}
