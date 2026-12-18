//
//  FrameTicker.swift
//  Timber Orbit Pro
//
//  Calls `onFrame(dt)` 60 times a second on the main thread via CADisplayLink,
//  so game logic and the HUD update together. The display link retains the
//  ticker, never its owner; call `stop()` when the screen goes away.
//

import UIKit

final class FrameTicker: NSObject {
    var onFrame: ((Double) -> Void)?
    private var link: CADisplayLink?
    private var last: CFTimeInterval = 0

    func start() {
        guard link == nil else { return }
        let l = CADisplayLink(target: self, selector: #selector(tick(_:)))
        l.preferredFramesPerSecond = 60
        l.add(to: .main, forMode: .common)
        link = l
        last = 0
    }

    func stop() {
        link?.invalidate()
        link = nil
    }

    /// Forget the last timestamp so the next frame doesn't see a huge gap (after a pause).
    func resetClock() {
        last = 0
    }

    @objc private func tick(_ l: CADisplayLink) {
        let dt = last == 0 ? 1.0 / 60 : l.timestamp - last
        last = l.timestamp
        onFrame?(dt)
    }
}
