//
//  PlayerProfile.swift
//  Timber Orbit Pro
//

import Foundation
import Metal

struct PlayerProfile: Codable {
    struct Settings: Codable {
        /// Soft shadows, HDR bloom and 4× anti-aliasing. Off by default on older phones.
        var highGraphics: Bool
        var haptics: Bool
        /// Sound effects.
        var sound: Bool

        init(highGraphics: Bool = Settings.defaultHighGraphics, haptics: Bool = true,
             sound: Bool = true) {
            self.highGraphics = highGraphics
            self.haptics = haptics
            self.sound = sound
        }

        // Missing keys (saves from older builds) fall back to defaults instead of
        // failing, which would otherwise reset the whole profile.
        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            highGraphics = try c.decodeIfPresent(Bool.self, forKey: .highGraphics) ?? Settings.defaultHighGraphics
            haptics = try c.decodeIfPresent(Bool.self, forKey: .haptics) ?? true
            sound = try c.decodeIfPresent(Bool.self, forKey: .sound) ?? true
        }

        /// A12 (Apple GPU family 5) and newer get the high-quality preset.
        static var defaultHighGraphics: Bool {
            guard let device = MTLCreateSystemDefaultDevice() else { return false }
            return device.supportsFamily(.apple5)
        }
    }

    var name = "Pilot"
    var crystals = 0
    var xp = 0
    /// Best stars per level id ("1-2": 3).
    var stars: [String: Int] = [:]
    /// Best completion time per level id.
    var bestTimes: [String: Double] = [:]
    /// Upgrade level per UpgradeKind raw value.
    var upgrades: [String: Int] = [:]
    var totalChopped = 0
    var totalPlanted = 0
    var totalWood = 0
    var bestEco: Double = 0
    /// Best Seed Drop score.
    var seedDropBest = 0
    /// The How to Play board has been shown (once per game).
    var seenPlanetTutorial = false
    var seenSeedDropTutorial = false
    var settings = Settings()

    init() {}

    // "crystals" was saved as "coins" by earlier builds; keep that key so saves still load.
    enum CodingKeys: String, CodingKey {
        case name, xp, stars, bestTimes, upgrades, totalChopped, totalPlanted, totalWood, bestEco, settings
        case seedDropBest, seenPlanetTutorial, seenSeedDropTutorial
        case crystals = "coins"
    }

    // Decode defensively so older save files keep loading as fields are added.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? "Pilot"
        crystals = try c.decodeIfPresent(Int.self, forKey: .crystals) ?? 0
        xp = try c.decodeIfPresent(Int.self, forKey: .xp) ?? 0
        stars = try c.decodeIfPresent([String: Int].self, forKey: .stars) ?? [:]
        bestTimes = try c.decodeIfPresent([String: Double].self, forKey: .bestTimes) ?? [:]
        upgrades = try c.decodeIfPresent([String: Int].self, forKey: .upgrades) ?? [:]
        totalChopped = try c.decodeIfPresent(Int.self, forKey: .totalChopped) ?? 0
        totalPlanted = try c.decodeIfPresent(Int.self, forKey: .totalPlanted) ?? 0
        totalWood = try c.decodeIfPresent(Int.self, forKey: .totalWood) ?? 0
        bestEco = try c.decodeIfPresent(Double.self, forKey: .bestEco) ?? 0
        seedDropBest = try c.decodeIfPresent(Int.self, forKey: .seedDropBest) ?? 0
        seenPlanetTutorial = try c.decodeIfPresent(Bool.self, forKey: .seenPlanetTutorial) ?? false
        seenSeedDropTutorial = try c.decodeIfPresent(Bool.self, forKey: .seenSeedDropTutorial) ?? false
        settings = try c.decodeIfPresent(Settings.self, forKey: .settings) ?? Settings()
    }

    func upgradeLevel(_ kind: UpgradeKind) -> Int {
        clamp(upgrades[kind.rawValue] ?? 0, 0, UpgradeKind.maxLevel)
    }

    var upgradeLevels: [UpgradeKind: Int] {
        Dictionary(uniqueKeysWithValues: UpgradeKind.allCases.map { ($0, upgradeLevel($0)) })
    }

    var totalStars: Int { stars.values.reduce(0, +) }

    // MARK: Player level from XP

    /// XP needed to go from `level` to `level + 1`.
    static func xpNeeded(forLevel level: Int) -> Int { 150 + level * 100 }

    /// (level, xp into that level, xp needed for the next level)
    var levelProgress: (level: Int, current: Int, needed: Int) {
        var level = 1
        var remaining = xp
        while remaining >= PlayerProfile.xpNeeded(forLevel: level) {
            remaining -= PlayerProfile.xpNeeded(forLevel: level)
            level += 1
        }
        return (level, remaining, PlayerProfile.xpNeeded(forLevel: level))
    }
}
