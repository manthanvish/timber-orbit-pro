//
//  Upgrade.swift
//  Timber Orbit Pro
//

import UIKit

enum UpgradeKind: String, CaseIterable {
    case saw, engine, cargo

    static let maxLevel = 3

    var title: String {
        switch self {
        case .saw: return "Saw"
        case .engine: return "Engine"
        case .cargo: return "Cargo"
        }
    }

    var icon: String {
        switch self {
        case .saw: return "gearshape.fill"
        case .engine: return "flame.fill"
        case .cargo: return "shippingbox.fill"
        }
    }

    var colors: [UIColor] {
        switch self {
        case .saw: return Theme.sunset
        case .engine: return Theme.ember
        case .cargo: return Theme.aurora
        }
    }

    /// Crystal price to reach `level` (1…3).
    func cost(toReach level: Int) -> Int {
        let table: [Int]
        switch self {
        case .saw: table = [120, 260, 480]
        case .engine: table = [150, 300, 540]
        case .cargo: table = [100, 240, 450]
        }
        return table[clamp(level, 1, 3) - 1]
    }

    func effect(at level: Int) -> String {
        switch self {
        case .saw: return level == 0 ? "Standard reach" : "+\(level * 30)% reach"
        case .engine: return level == 0 ? "Standard speed" : "+\(level * 12)% speed"
        case .cargo: return "\(UpgradeStats.capacity(level: level)) log capacity"
        }
    }

    func nextEffect(after level: Int) -> String? {
        guard level < UpgradeKind.maxLevel else { return nil }
        switch self {
        case .saw: return "Bigger blade, +30% reach"
        case .engine: return "Exhaust flames, +12% speed"
        case .cargo: return "Longer log bed, +5 capacity"
        }
    }
}

/// Gameplay numbers for each upgrade level.
enum UpgradeStats {
    /// Chop reach in world units.
    static func sawReach(level: Int) -> Float { 1.3 * (1 + 0.3 * Float(level)) }
    static func sawScale(level: Int) -> Float { 1 + 0.25 * Float(level) }
    static func speedMultiplier(level: Int) -> Float { 1 + 0.12 * Float(level) }
    /// 10 at start, 25 fully upgraded.
    static func capacity(level: Int) -> Int { 10 + 5 * level }
}
