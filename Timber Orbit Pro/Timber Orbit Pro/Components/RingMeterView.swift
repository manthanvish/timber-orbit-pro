//
//  RingMeterView.swift
//  Timber Orbit Pro
//
//  Conic-gradient ring used for Eco Balance.
//

import UIKit

final class RingMeterView: UIView {
    let valueLabel = UILabel()
    let captionLabel = UILabel()
    private let trackLayer = CAShapeLayer()
    private let gradient = CAGradientLayer()
    private let maskLayer = CAShapeLayer()
    private let tickLayer = CAShapeLayer()
    private(set) var progress: CGFloat = 0
    var lineWidth: CGFloat = 6 { didSet { setNeedsLayout() } }
    /// Optional threshold marker (e.g. 0.6 for the 3-star eco target).
    var threshold: CGFloat? { didSet { setNeedsLayout() } }

    var colors: [UIColor] = Theme.mint {
        didSet { gradient.colors = (colors + [colors[0]]).map { $0.cgColor } }
    }

    init(colors: [UIColor] = Theme.mint, caption: String? = nil) {
        super.init(frame: .zero)
        isUserInteractionEnabled = false
        trackLayer.fillColor = UIColor.clear.cgColor
        trackLayer.strokeColor = Theme.track.cgColor
        layer.addSublayer(trackLayer)

        gradient.type = .conic
        gradient.startPoint = CGPoint(x: 0.5, y: 0.5)
        gradient.endPoint = CGPoint(x: 0.5, y: 0)
        self.colors = colors
        gradient.colors = (colors + [colors[0]]).map { $0.cgColor }
        maskLayer.fillColor = UIColor.clear.cgColor
        maskLayer.strokeColor = UIColor.black.cgColor
        maskLayer.lineCap = .round
        maskLayer.strokeEnd = 0
        gradient.mask = maskLayer
        layer.addSublayer(gradient)

        tickLayer.strokeColor = UIColor(white: 1, alpha: 0.75).cgColor
        tickLayer.lineWidth = 1.5
        layer.addSublayer(tickLayer)

        valueLabel.font = Theme.number(14, .heavy)
        valueLabel.textColor = .white
        valueLabel.textAlignment = .center
        valueLabel.adjustsFontSizeToFitWidth = true
        valueLabel.minimumScaleFactor = 0.5
        captionLabel.font = Theme.rounded(8, .heavy)
        captionLabel.textColor = Theme.caption
        captionLabel.textAlignment = .center
        captionLabel.text = caption
        captionLabel.isHidden = caption == nil
        addSubview(valueLabel)
        addSubview(captionLabel)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func setProgress(_ value: CGFloat, animated: Bool) {
        let clamped = clamp(value, 0, 1)
        guard abs(clamped - progress) > 0.001 else { return }
        CATransaction.begin()
        CATransaction.setDisableActions(!animated)
        CATransaction.setAnimationDuration(0.35)
        maskLayer.strokeEnd = clamped
        CATransaction.commit()
        progress = clamped
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let rect = bounds.insetBy(dx: lineWidth / 2, dy: lineWidth / 2)
        let center = CGPoint(x: bounds.midX, y: bounds.midY)
        let radius = min(rect.width, rect.height) / 2
        let path = UIBezierPath(arcCenter: center, radius: radius, startAngle: -.pi / 2,
                                endAngle: 1.5 * .pi, clockwise: true).cgPath
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        trackLayer.frame = bounds
        trackLayer.path = path
        trackLayer.lineWidth = lineWidth
        gradient.frame = bounds
        maskLayer.frame = bounds
        maskLayer.path = path
        maskLayer.lineWidth = lineWidth
        if let t = threshold {
            let angle = -.pi / 2 + 2 * .pi * t
            let inner = radius - lineWidth / 2 - 1
            let outer = radius + lineWidth / 2 + 1
            let tick = UIBezierPath()
            tick.move(to: CGPoint(x: center.x + cos(angle) * inner, y: center.y + sin(angle) * inner))
            tick.addLine(to: CGPoint(x: center.x + cos(angle) * outer, y: center.y + sin(angle) * outer))
            tickLayer.path = tick.cgPath
        } else {
            tickLayer.path = nil
        }
        tickLayer.frame = bounds
        CATransaction.commit()

        let hasCaption = !captionLabel.isHidden
        let labelWidth = radius * 1.5
        valueLabel.frame = CGRect(x: center.x - labelWidth / 2, y: center.y - (hasCaption ? 10 : 8),
                                  width: labelWidth, height: 16)
        captionLabel.frame = CGRect(x: center.x - labelWidth / 2, y: center.y + 5, width: labelWidth, height: 10)
    }
}
