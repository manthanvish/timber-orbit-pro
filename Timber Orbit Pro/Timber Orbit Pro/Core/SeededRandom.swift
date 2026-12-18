//
//  SeededRandom.swift
//  Timber Orbit Pro
//
//  Deterministic random numbers so every player gets the same planet layout.
//

import Foundation
import simd

/// SplitMix64: tiny, fast and fully deterministic for a given seed.
struct SeededRandom: RandomNumberGenerator {
    private var state: UInt64

    init(seed: UInt64) {
        state = seed &+ 0x9E37_79B9_7F4A_7C15
    }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }

    /// Uniform float in the closed range.
    mutating func float(in range: ClosedRange<Float>) -> Float {
        let unit = Float(next() >> 40) / Float(1 << 24)
        return range.lowerBound + (range.upperBound - range.lowerBound) * unit
    }

    mutating func int(in range: ClosedRange<Int>) -> Int {
        Int.random(in: range, using: &self)
    }

    /// Uniformly distributed unit vector on a sphere.
    mutating func unitVector() -> SIMD3<Float> {
        let z = float(in: -1...1)
        let phi = float(in: 0...(2 * .pi))
        let r = (1 - z * z).squareRoot()
        return SIMD3(r * cos(phi), z, r * sin(phi))
    }
}
