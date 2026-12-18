//
//  AudioManager.swift
//  Timber Orbit Pro
//
//  Sound effects, all synthesised in code (no audio files). Uses the
//  "ambient" audio session: it mixes with the player's own music and stays
//  quiet when the ring/silent switch is on silent. The engine only runs while
//  sounds are playing, and pauses after a few quiet seconds.
//

import AVFoundation
import UIKit

enum SoundEffect: CaseIterable {
    case tap, chop, golden, plant, deliver, bump, error, drop, miss, star, win, lose, upgrade
}

final class AudioManager {
    static let shared = AudioManager()

    private let engine = AVAudioEngine()
    private var effectPlayers: [AVAudioPlayerNode] = []
    private var nextPlayer = 0
    private var buffers: [SoundEffect: AVAudioPCMBuffer] = [:]
    private let format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1)!
    private var started = false
    /// True while another app or the system (a call, Siri, an alarm) holds the audio.
    private var interrupted = false
    /// After a failed start, don't try again before this time (keeps taps and chops smooth).
    private var nextStartAttempt: CFTimeInterval = 0
    /// Pauses the engine after a quiet spell so the audio hardware isn't kept running.
    private var idleTimer: Timer?
    private static let idleDelay: TimeInterval = 8

    private var settings: PlayerProfile.Settings { GameStore.shared.profile.settings }

    private init() {}

    // MARK: Setup

    /// Call once at launch. Builds the effects; the engine starts on the first sound.
    func start() {
        guard !started else { return }
        started = true
        try? AVAudioSession.sharedInstance().setCategory(.ambient, mode: .default)

        for _ in 0..<8 {
            let player = AVAudioPlayerNode()
            engine.attach(player)
            engine.connect(player, to: engine.mainMixerNode, format: format)
            effectPlayers.append(player)
        }
        for effect in SoundEffect.allCases {
            buffers[effect] = SoundSynth.render(effect, format: format)
        }

        let center = NotificationCenter.default
        center.addObserver(self, selector: #selector(handleInterruption(_:)),
                           name: AVAudioSession.interruptionNotification, object: nil)
        center.addObserver(self, selector: #selector(stopEngine),
                           name: UIApplication.didEnterBackgroundNotification, object: nil)
        // A route change (headphones etc.) stops the engine; it restarts on the next sound.
        center.addObserver(self, selector: #selector(engineConfigurationChanged),
                           name: .AVAudioEngineConfigurationChange, object: engine)
    }

    /// Starts the engine if needed. Cheap when running; after a failure it waits
    /// a moment before trying again instead of retrying on every sound.
    private func startEngineIfNeeded() -> Bool {
        if engine.isRunning { return true }
        guard !interrupted else { return false }
        let now = CACurrentMediaTime()
        guard now >= nextStartAttempt else { return false }
        do {
            try AVAudioSession.sharedInstance().setActive(true)
            try engine.start()
            return true
        } catch {
            nextStartAttempt = now + 2
            return false
        }
    }

    @objc private func stopEngine() {
        idleTimer?.invalidate()
        idleTimer = nil
        guard engine.isRunning else { return }
        engine.pause()
    }

    @objc private func handleInterruption(_ note: Notification) {
        guard let raw = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt,
              let type = AVAudioSession.InterruptionType(rawValue: raw) else { return }
        DispatchQueue.main.async {
            switch type {
            case .began:
                self.interrupted = true
                self.stopEngine()
            case .ended:
                self.interrupted = false
                self.nextStartAttempt = 0
            @unknown default:
                break
            }
        }
    }

    @objc private func engineConfigurationChanged() {
        DispatchQueue.main.async { self.nextStartAttempt = 0 }
    }

    /// Call when the Sound setting changes: switching it off releases the audio hardware.
    func soundSettingChanged() {
        if !settings.sound { stopEngine() }
    }

    // MARK: Playback

    /// Plays a one-shot effect (if sound effects are on).
    func play(_ effect: SoundEffect, volume: Float = 1) {
        guard started, settings.sound, let buffer = buffers[effect], startEngineIfNeeded() else { return }
        let player = effectPlayers[nextPlayer]
        nextPlayer = (nextPlayer + 1) % effectPlayers.count
        player.volume = volume
        player.scheduleBuffer(buffer, at: nil, options: .interrupts, completionHandler: nil)
        if !player.isPlaying { player.play() }

        idleTimer?.invalidate()
        idleTimer = Timer.scheduledTimer(withTimeInterval: AudioManager.idleDelay, repeats: false) { [weak self] _ in
            self?.stopEngine()
        }
    }
}

// MARK: - Synthesis

private enum SoundSynth {
    static let rate = 44_100.0

    private static func buffer(seconds: Double, format: AVAudioFormat) -> AVAudioPCMBuffer {
        let frames = AVAudioFrameCount(seconds * rate)
        let b = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames)!
        b.frameLength = frames
        let data = b.floatChannelData![0]
        for i in 0..<Int(frames) { data[i] = 0 }
        return b
    }

    /// Fills a buffer from a function of time (seconds), clipped to ±1.
    private static func render(seconds: Double, format: AVAudioFormat, _ f: (Double) -> Double) -> AVAudioPCMBuffer {
        let b = buffer(seconds: seconds, format: format)
        let data = b.floatChannelData![0]
        let fade = Int(0.004 * rate)
        let n = Int(b.frameLength)
        for i in 0..<n {
            var v = f(Double(i) / rate)
            if i > n - fade { v *= Double(n - i) / Double(fade) }   // no click at the end
            data[i] = Float(max(-1, min(1, v)))
        }
        return b
    }

    // Building blocks

    private static func sine(_ freq: Double, _ t: Double) -> Double { sin(2 * .pi * freq * t) }

    /// Linear pitch sweep from f0 to f1 over `duration`.
    private static func sweep(_ f0: Double, _ f1: Double, _ duration: Double, _ t: Double) -> Double {
        let tt = min(t, duration)
        return sin(2 * .pi * (f0 * tt + (f1 - f0) * tt * tt / (2 * duration)))
    }

    /// Soft bell: sine plus an overtone, quick attack, exponential decay. Silent before t = 0.
    private static func bell(_ freq: Double, _ t: Double, decay: Double = 9) -> Double {
        guard t >= 0 else { return 0 }
        let attack = min(1, t / 0.004)
        return attack * (sine(freq, t) + 0.3 * sine(freq * 2, t) + 0.1 * sine(freq * 3, t)) * exp(-t * decay)
    }

    /// Mellow square-ish tone (odd harmonics, fewer than a hard square).
    private static func soft(_ freq: Double, _ t: Double) -> Double {
        sine(freq, t) + 0.33 * sine(freq * 3, t) + 0.15 * sine(freq * 5, t)
    }

    private struct Noise {
        var state: UInt32 = 22_222
        var last = 0.0
        /// Low-passed white noise (0 = bright, near 1 = dull).
        mutating func next(smooth: Double) -> Double {
            state = state &* 1_664_525 &+ 1_013_904_223
            let white = Double(state >> 8) / Double(1 << 24) * 2 - 1
            last = last * smooth + white * (1 - smooth)
            return last
        }
    }

    static func render(_ effect: SoundEffect, format: AVAudioFormat) -> AVAudioPCMBuffer {
        switch effect {
        case .tap:
            return render(seconds: 0.07, format: format) { t in
                0.35 * sine(880, t) * min(1, t / 0.003) * exp(-t * 60)
            }
        case .chop:
            var noise = Noise()
            return render(seconds: 0.22, format: format) { t in
                let thump = 0.75 * sweep(170, 55, 0.2, t) * exp(-t * 20)
                let crack = 0.35 * noise.next(smooth: 0.55) * exp(-t * 45)
                return thump + crack
            }
        case .golden:
            return render(seconds: 0.55, format: format) { t in
                0.28 * (bell(1047, t) + bell(1319, t - 0.07) + bell(1568, t - 0.14))
            }
        case .plant:
            return render(seconds: 0.22, format: format) { t in
                0.45 * sweep(380, 980, 0.15, t) * min(1, t / 0.005) * exp(-t * 14)
            }
        case .deliver:
            return render(seconds: 0.8, format: format) { t in
                0.35 * (bell(784, t, decay: 6) + bell(1047, t - 0.12, decay: 6))
            }
        case .bump:
            return render(seconds: 0.16, format: format) { t in
                0.45 * soft(95, t) * exp(-t * 26)
            }
        case .error:
            return render(seconds: 0.3, format: format) { t in
                let note = t < 0.12 ? soft(440, t) : soft(330, t - 0.12)
                let local = t < 0.12 ? t : t - 0.12
                return 0.22 * note * min(1, local / 0.005) * exp(-local * 14)
            }
        case .drop:
            return render(seconds: 0.24, format: format) { t in
                0.35 * sweep(1000, 470, 0.22, t) * min(1, t / 0.004) * exp(-t * 7)
            }
        case .miss:
            var noise = Noise()
            return render(seconds: 0.16, format: format) { t in
                0.4 * noise.next(smooth: 0.85) * exp(-t * 28)
            }
        case .star:
            return render(seconds: 0.5, format: format) { t in
                0.35 * bell(1319, t, decay: 7)
            }
        case .win:
            return render(seconds: 1.1, format: format) { t in
                0.26 * (bell(523, t, decay: 5) + bell(659, t - 0.1, decay: 5)
                        + bell(784, t - 0.2, decay: 5) + bell(1047, t - 0.3, decay: 4))
            }
        case .lose:
            return render(seconds: 0.95, format: format) { t in
                let notes: [(Double, Double)] = [(392, 0), (330, 0.16), (262, 0.32)]
                return notes.reduce(0) { sum, n in
                    let local = t - n.1
                    guard local >= 0 else { return sum }
                    return sum + 0.2 * soft(n.0, local) * min(1, local / 0.01) * exp(-local * 5)
                }
            }
        case .upgrade:
            return render(seconds: 0.7, format: format) { t in
                0.22 * (bell(1047, t) + bell(1319, t - 0.06) + bell(1568, t - 0.12) + bell(2093, t - 0.18))
            }
        }
    }
}
