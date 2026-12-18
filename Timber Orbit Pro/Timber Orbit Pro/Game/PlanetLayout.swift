//
//  PlanetLayout.swift
//  Timber Orbit Pro
//
//  Seeded placement of trees, rocks and the launch pad. The same level always
//  produces the same planet for every player.
//

import Foundation
import simd

enum TreeKind: Int {
    case normal, big, golden

    /// Normal trees give 1 wood, big (and Ember crystal) trees 2, rare golden trees 5.
    var wood: Int {
        switch self {
        case .normal: return 1
        case .big: return 2
        case .golden: return 5
        }
    }
}

struct TreeSpot {
    let direction: SIMD3<Float>
    let kind: TreeKind
    let yaw: Float
    let scale: Float
}

struct RockSpot {
    let direction: SIMD3<Float>
    let radius: Float
    let yaw: Float
    let seed: UInt64
}

struct PlanetLayout {
    /// Launch pad sits on the north pole.
    let padDirection = SIMD3<Float>(0, 1, 0)
    let trees: [TreeSpot]
    let rocks: [RockSpot]

    static let padRadius: Float = 1.7

    private static var cache: [String: PlanetLayout] = [:]

    static func make(for level: Level) -> PlanetLayout {
        if let cached = cache[level.id] { return cached }
        let layout = generate(level)
        cache[level.id] = layout
        return layout
    }

    private static func generate(_ level: Level) -> PlanetLayout {
        var rng = SeededRandom(seed: level.seed)
        let r = level.radius
        let pad = SIMD3<Float>(0, 1, 0)
        let treeCount = level.treeCount

        // Wood budget: the planet starts with ~80% of the goal.
        let targetWood = Int((Double(level.goal) * 0.8).rounded())
        var extra = max(0, targetWood - treeCount)
        let goldenDivisor = level.planet == .ember ? 30 : 18
        var golden = max(1, treeCount / goldenDivisor)
        while golden > 0 && golden * 4 > extra { golden -= 1 }
        extra -= golden * 4
        let big = min(extra, treeCount - golden)

        var kinds = [TreeKind](repeating: .normal, count: treeCount)
        for i in 0..<golden { kinds[i] = .golden }
        for i in golden..<(golden + big) { kinds[i] = .big }
        kinds.shuffle(using: &rng)

        func arc(_ a: SIMD3<Float>, _ b: SIMD3<Float>) -> Float {
            acos(clamp(simd_dot(a, b), -1, 1)) * r
        }

        // Rocks first so trees avoid them.
        var rocks: [RockSpot] = []
        var attempts = 0
        while rocks.count < level.rockCount && attempts < 4000 {
            attempts += 1
            let dir = rng.unitVector()
            let radius = rng.float(in: 0.55...1.05)
            if arc(dir, pad) < 5.0 { continue }
            if arc(dir, TruckStart.make(radius: r).position) < 3.5 { continue }
            if rocks.contains(where: { arc($0.direction, dir) < 2.6 + $0.radius + radius }) { continue }
            rocks.append(RockSpot(direction: dir, radius: radius, yaw: rng.float(in: 0...(2 * .pi)),
                                  seed: rng.next()))
        }

        // Keep the truck's starting spot (and what its saw can reach) clear.
        let start = TruckStart.make(radius: r)
        let sawStart = simd_normalize(start.position * r + start.forward * 1.5)

        var trees: [TreeSpot] = []
        var minSpacing: Float = 1.6
        attempts = 0
        while trees.count < treeCount {
            attempts += 1
            if attempts % 3000 == 0 { minSpacing *= 0.85 }   // relax if the planet is crowded
            let dir = rng.unitVector()
            if arc(dir, pad) < 3.6 { continue }
            if arc(dir, start.position) < 2.6 || arc(dir, sawStart) < 2.4 { continue }
            if rocks.contains(where: { arc($0.direction, dir) < $0.radius + 1.0 }) { continue }
            if trees.contains(where: { arc($0.direction, dir) < minSpacing }) { continue }
            let kind = kinds[trees.count]
            let scale: Float = kind == .big ? rng.float(in: 1.25...1.4) : rng.float(in: 0.85...1.1)
            trees.append(TreeSpot(direction: dir, kind: kind, yaw: rng.float(in: 0...(2 * .pi)), scale: scale))
        }

        return PlanetLayout(trees: trees, rocks: rocks)
    }
}
