//
//  Level.swift
//  Timber Orbit Pro
//

import Foundation

struct Level: Hashable {
    /// e.g. "1-2"
    let id: String
    let planet: PlanetTheme
    /// 1…3 within the planet.
    let index: Int
    let goal: Int
    let treeCount: Int
    let rockCount: Int
    let parTime: Int
    let radius: Float
    let seed: UInt64

    var title: String { "\(planet.name) \(id)" }

    /// Position in the whole campaign (0…11).
    var ordinal: Int { (planet.rawValue - 1) * LevelCatalog.levelsPerPlanet + (index - 1) }
}

/// Every level formula lives here.
enum LevelCatalog {
    static let levelsPerPlanet = 3

    /// Wood goals per planet (3 levels each).
    private static let goals: [PlanetTheme: [Int]] = [
        .sprout: [30, 45, 60],
        .dune: [60, 75, 90],
        .frost: [80, 95, 110],
        .ember: [100, 120, 150]
    ]

    static let all: [Level] = PlanetTheme.allCases.flatMap { planet in
        (1...levelsPerPlanet).map { make(planet: planet, index: $0) }
    }

    static func make(planet: PlanetTheme, index: Int) -> Level {
        let goal = goals[planet]![index - 1]
        let p = planet.rawValue - 1   // zero-based planet
        let l = index - 1             // zero-based level
        let ordinal = p * levelsPerPlanet + l
        // trees = goal × 0.8 ÷ 1.25 → the planet starts with ~80% of the wood
        let trees = Int((Double(goal) * 0.8 / 1.25).rounded())
        // par = 60 + goal × 2.5 (integer seconds). The plan's 50 + goal × 1.3 needs
        // more speed than the truck has: 30 wood is 3+ round trips plus replanting.
        // Tune with TestFlight results.
        let par = 60 + goal * 5 / 2
        // rocks = 3 + 3 × planet + 2 × level
        let rocks = 3 + 3 * p + 2 * l
        // Radius grows from 9 to 14.5 so later worlds feel bigger.
        let radius = 9 + 5.5 * Float(ordinal) / Float(allCount - 1)
        let seed = UInt64(20_261_119 + planet.rawValue * 1_000 + index * 37)
        return Level(id: "\(planet.rawValue)-\(index)", planet: planet, index: index, goal: goal,
                     treeCount: trees, rockCount: rocks, parTime: par, radius: radius, seed: seed)
    }

    private static let allCount = PlanetTheme.allCases.count * levelsPerPlanet

    static func level(id: String) -> Level? {
        all.first { $0.id == id }
    }

    static func levels(for planet: PlanetTheme) -> [Level] {
        all.filter { $0.planet == planet }
    }

    static func next(after level: Level) -> Level? {
        let i = level.ordinal + 1
        return all.indices.contains(i) ? all[i] : nil
    }

    static func previous(before level: Level) -> Level? {
        let i = level.ordinal - 1
        return all.indices.contains(i) ? all[i] : nil
    }

    // MARK: Stars

    static let ecoTarget = 0.6

    /// 1 star for reaching the goal, 2 within par, 3 for par plus Eco Balance ≥ 60%.
    static func stars(completed: Bool, time: Double, par: Int, eco: Double) -> Int {
        guard completed else { return 0 }
        guard time <= Double(par) else { return 1 }
        return eco >= ecoTarget ? 3 : 2
    }

    // MARK: Rewards

    static func crystals(wood: Int, stars: Int, comboCrystals: Int) -> Int {
        wood + stars * 15 + comboCrystals
    }

    static func xp(wood: Int, stars: Int) -> Int {
        wood * 2 + stars * 25
    }
}
