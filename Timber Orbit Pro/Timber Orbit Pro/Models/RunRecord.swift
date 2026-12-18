//
//  RunRecord.swift
//  Timber Orbit Pro
//

import Foundation

/// Summary of one play-through, produced by the game when a level ends or is quit.
struct RunSummary {
    let level: Level
    let completed: Bool
    let time: Double
    let wood: Int
    let eco: Double
    let chopped: Int
    let planted: Int
    let bestCombo: Int
    let comboCrystals: Int

    var stars: Int {
        LevelCatalog.stars(completed: completed, time: time, par: level.parTime, eco: eco)
    }

    var crystals: Int {
        completed ? LevelCatalog.crystals(wood: wood, stars: stars, comboCrystals: comboCrystals) : 0
    }

    /// Quit runs earn no XP or crystals (their chopped/planted/wood still count in lifetime totals).
    var xp: Int {
        completed ? LevelCatalog.xp(wood: wood, stars: stars) : 0
    }
}

/// A saved run in History.
struct RunRecord: Codable {
    let id: UUID
    let date: Date
    let levelID: String
    let completed: Bool
    let stars: Int
    let time: Double
    let wood: Int
    let eco: Double
    let chopped: Int
    let planted: Int
    let bestCombo: Int
    let crystals: Int
    /// File name of the JPEG snapshot in Documents/Snapshots.
    let snapshotFile: String?

    var level: Level? { LevelCatalog.level(id: levelID) }

    // "crystals" was saved as "coins" by earlier builds; keep that key so History still loads.
    enum CodingKeys: String, CodingKey {
        case id, date, levelID, completed, stars, time, wood, eco, chopped, planted, bestCombo, snapshotFile
        case crystals = "coins"
    }
}
