//
//  SeedDropRules.swift
//  Timber Orbit Pro
//
//  Every number for Seed Drop, the one-tap arcade game: drop seeds from an
//  orbiting drone onto the stumps of a spinning planet. Planets are numbered
//  from 1 and get busier and faster as the run goes on.
//

import Foundation

enum SeedDropRules {
    /// Seeds per planet beyond one per stump.
    static let spareSeeds = 3
    /// Seconds a seed takes to fall from the drone to the surface.
    static let fallTime: Float = 0.42
    /// Minimum seconds between drops.
    static let dropCooldown: Float = 0.22

    static func stumps(planet n: Int) -> Int { min(3 + n, 9) }
    static func rocks(planet n: Int) -> Int { min(n, 4) }
    static func trees(planet n: Int) -> Int { max(1, 4 - n / 2) }
    static func hasGoldenStump(planet n: Int) -> Bool { n >= 2 }
    static func seeds(planet n: Int) -> Int { stumps(planet: n) + spareSeeds }

    /// Planets cycle Sprout → Dune → Frost → Ember.
    static func theme(planet n: Int) -> PlanetTheme {
        PlanetTheme.allCases[(n - 1) % PlanetTheme.allCases.count]
    }

    /// Spin speed in radians per second at time `t` on planet `n`:
    /// steady, then pulsing, then reversing, each a little faster than the last.
    static func spin(planet n: Int, time t: Float) -> Float {
        let base = min(0.85 + 0.12 * Float(n - 1), 2.1)
        switch (n - 1) % 3 {
        case 0: return base
        case 1: return base * (1 + 0.45 * sin(1.3 * t))
        default: return base * 1.25 * cos(0.6 * t)
        }
    }

    // MARK: Scoring

    /// 10, 20, 30, 40, 50 for a run of consecutive plants.
    static func plantPoints(combo: Int) -> Int { 10 * min(max(combo, 1), 5) }
    /// Extra points (and one extra seed) for planting a golden stump.
    static let goldenBonus = 30
    static func clearBonus(seedsLeft: Int) -> Int { 25 + 10 * seedsLeft }
    /// Crystals earned at the end of a run.
    static func crystals(score: Int) -> Int { score / 25 }
}
