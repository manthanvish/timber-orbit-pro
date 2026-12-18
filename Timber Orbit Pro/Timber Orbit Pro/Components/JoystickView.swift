//
//  JoystickView.swift
//  Timber Orbit Pro
//
//  Left-thumb joystick: x steers (left/right), y sets throttle (up = forward).
//

import UIKit

final class JoystickView: UIView {
    /// x: −1 (left) … 1 (right); y: −1 (back) … 1 (forward).
    private(set) var value: CGVector = .zero
    var onChange: ((CGVector) -> Void)?

    private let base = GlassCardView()
    private let knob = SkinView(.iconCircle)
    private let knobIcon = UIImageView(image: UIImage.symbol("car.fill", size: 24, weight: .heavy))
    private let arrows = UIImageView()
    private var activeTouch: UITouch?
    private let deadZone: CGFloat = 0.08
    private var nudgeWork: DispatchWorkItem?

    private var baseRadius: CGFloat { min(bounds.width, bounds.height) * 0.36 }
    private var knobSize: CGFloat { baseRadius * 0.95 }

    override init(frame: CGRect) {
        super.init(frame: frame)
        isMultipleTouchEnabled = false
        base.isUserInteractionEnabled = false
        addSubview(base)
        arrows.image = UIImage.symbol("arrow.up.and.down.and.arrow.left.and.right", size: 64, weight: .light)
        arrows.tintColor = UIColor(white: 1, alpha: 0.18)
        arrows.contentMode = .scaleAspectFit
        addSubview(arrows)
        addSubview(knob)
        knobIcon.tintColor = .white
        knobIcon.contentMode = .center
        knob.addSubview(knobIcon)
        isAccessibilityElement = true
        accessibilityLabel = "Drive joystick"
        accessibilityHint = "Swipe up or down for driving actions, or touch and drag directly."
        accessibilityTraits = .allowsDirectInteraction
        // VoiceOver / Switch Control: each action drives for one second.
        accessibilityCustomActions = [
            ("Drive forward", CGVector(dx: 0, dy: 1)),
            ("Turn left", CGVector(dx: -1, dy: 0.7)),
            ("Turn right", CGVector(dx: 1, dy: 0.7)),
            ("Reverse", CGVector(dx: 0, dy: -1))
        ].map { name, vector in
            UIAccessibilityCustomAction(name: name) { [weak self] _ in
                self?.nudge(vector)
                return true
            }
        }
    }

    /// Holds the stick in one direction for a moment, then lets go.
    private func nudge(_ vector: CGVector) {
        nudgeWork?.cancel()
        value = vector
        onChange?(vector)
        placeKnob(offset: CGPoint(x: vector.dx * baseRadius * 0.7, y: -vector.dy * baseRadius * 0.7))
        let work = DispatchWorkItem { [weak self] in self?.release() }
        nudgeWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0, execute: work)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    private var baseCenter: CGPoint { CGPoint(x: bounds.midX, y: bounds.midY) }

    override func layoutSubviews() {
        super.layoutSubviews()
        let r = baseRadius
        base.frame = CGRect(x: baseCenter.x - r, y: baseCenter.y - r, width: r * 2, height: r * 2)
        base.cornerRadius = r
        arrows.frame = base.frame.insetBy(dx: r * 0.18, dy: r * 0.18)
        if activeTouch == nil { placeKnob(offset: .zero) }
    }

    private func placeKnob(offset: CGPoint) {
        let s = knobSize
        knob.frame = CGRect(x: baseCenter.x + offset.x - s / 2, y: baseCenter.y + offset.y - s / 2,
                            width: s, height: s)
        knobIcon.frame = knob.bounds.offsetBy(dx: 0, dy: -s * 0.03)
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard activeTouch == nil, let touch = touches.first else { return }
        activeTouch = touch
        update(with: touch.location(in: self))
        Haptics.selection()
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let touch = activeTouch, touches.contains(touch) else { return }
        update(with: touch.location(in: self))
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let touch = activeTouch, touches.contains(touch) else { return }
        release()
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        release()
    }

    private func update(with location: CGPoint) {
        var offset = CGPoint(x: location.x - baseCenter.x, y: location.y - baseCenter.y)
        let r = baseRadius
        let length = hypot(offset.x, offset.y)
        if length > r {
            offset.x *= r / length
            offset.y *= r / length
        }
        placeKnob(offset: offset)
        var v = CGVector(dx: offset.x / r, dy: -offset.y / r)
        if abs(v.dx) < deadZone { v.dx = 0 }
        if abs(v.dy) < deadZone { v.dy = 0 }
        value = v
        onChange?(v)
    }

    private func release() {
        activeTouch = nil
        value = .zero
        onChange?(.zero)
        UIView.animate(withDuration: 0.35, delay: 0, usingSpringWithDamping: 0.5,
                       initialSpringVelocity: 0.6, options: [.allowUserInteraction]) {
            self.placeKnob(offset: .zero)
        }
    }

    func reset() {
        nudgeWork?.cancel()
        activeTouch = nil
        value = .zero
        placeKnob(offset: .zero)
    }
}
