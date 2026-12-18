//
//  GradientProgressBar.swift
//  Timber Orbit Pro
//

import UIKit

final class GradientProgressBar: UIView {
    private let track = UIView()
    private let fill: GradientView
    private let gloss = GlossLayer()
    private(set) var progress: CGFloat = 0

    var trackColor: UIColor = Theme.track {
        didSet {
            track.backgroundColor = trackColor
            track.layer.borderWidth = 0
        }
    }

    var colors: [UIColor] {
        get { fill.colors }
        set { fill.colors = newValue }
    }

    init(colors: [UIColor]) {
        fill = GradientView(colors: colors, diagonal: false)
        super.init(frame: .zero)
        isUserInteractionEnabled = false
        track.backgroundColor = Theme.track
        track.layer.borderWidth = 0.5
        track.layer.borderColor = UIColor(white: 1, alpha: 0.1).cgColor
        addSubview(track)
        addSubview(fill)
        fill.clipsToBounds = true
        fill.layer.addSublayer(gloss)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func setProgress(_ value: CGFloat, animated: Bool) {
        let clamped = clamp(value, 0, 1)
        guard abs(clamped - progress) > 0.0005 else { return }
        progress = clamped
        if animated {
            UIView.animate(withDuration: 0.35, delay: 0, options: [.curveEaseOut, .beginFromCurrentState]) {
                self.layoutFill()
            }
        } else {
            layoutFill()
        }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        track.frame = bounds
        track.layer.cornerRadius = bounds.height / 2
        layoutFill()
    }

    private func layoutFill() {
        let width = progress > 0 ? max(bounds.height, bounds.width * progress) : 0
        fill.frame = CGRect(x: 0, y: 0, width: width, height: bounds.height)
        fill.layer.cornerRadius = bounds.height / 2
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        gloss.frame = fill.bounds
        gloss.cornerRadiusForGloss = bounds.height / 2
        CATransaction.commit()
    }
}
