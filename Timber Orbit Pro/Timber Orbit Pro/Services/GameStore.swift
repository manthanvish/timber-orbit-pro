//
//  GameStore.swift
//  Timber Orbit Pro
//
//  The one store for all saved data: local JSON (Codable) plus JPEG snapshots
//  in Documents. Offline-first, no network.
//

import UIKit

final class GameStore {
    static let shared = GameStore()
    static let didChange = Notification.Name("GameStoreDidChange")

    private(set) var profile = PlayerProfile()
    /// Newest first.
    private(set) var runs: [RunRecord] = []

    private let fileManager = FileManager.default
    private let imageCache = NSCache<NSString, UIImage>()
    /// All snapshot file work (writes, deletes, reads) runs in order on this queue,
    /// so a delete can never be overtaken by a write that was queued before it.
    private let fileQueue = DispatchQueue(label: "GameStore.snapshots", qos: .utility)
    private var loaded = false

    private var documents: URL {
        fileManager.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }
    private var profileURL: URL { documents.appendingPathComponent("profile.json") }
    private var runsURL: URL { documents.appendingPathComponent("runs.json") }
    private var snapshotsURL: URL { documents.appendingPathComponent("Snapshots", isDirectory: true) }

    /// Snapshot names come from the local history file. Accept only the UUID-based
    /// JPEG names created by this store, so damaged or edited saves cannot point
    /// reads and deletes outside the snapshots directory.
    private func snapshotURL(for fileName: String) -> URL? {
        let name = (fileName as NSString).lastPathComponent
        guard name == fileName,
              (name as NSString).pathExtension.lowercased() == "jpg" else { return nil }
        let stem = (name as NSString).deletingPathExtension
        guard let id = UUID(uuidString: stem), id.uuidString.caseInsensitiveCompare(stem) == .orderedSame else {
            return nil
        }
        return snapshotsURL.appendingPathComponent(name)
    }

    private init() {}

    // MARK: Persistence

    func load() {
        guard !loaded else { return }
        loaded = true
        try? fileManager.createDirectory(at: snapshotsURL, withIntermediateDirectories: true)
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        if let data = try? Data(contentsOf: profileURL) {
            if let decoded = try? decoder.decode(PlayerProfile.self, from: data) {
                profile = decoded
            } else {
                // Keep the unreadable file instead of letting the next save overwrite it.
                preserveUnreadable(profileURL)
            }
        }
        if let data = try? Data(contentsOf: runsURL) {
            // Runs are decoded one by one, so a single bad record is skipped
            // instead of losing the whole history.
            if let items = try? decoder.decode([LossyRun].self, from: data) {
                let decoded = items.compactMap { $0.run }
                if decoded.count < items.count { preserveUnreadable(runsURL) }
                runs = decoded.sorted { $0.date > $1.date }
            } else {
                preserveUnreadable(runsURL)
            }
        }
    }

    /// Copies a save file that could not be read to "<name>.unreadable-<date>.json".
    private func preserveUnreadable(_ url: URL) {
        let stamp = Int(Date().timeIntervalSince1970)
        let name = url.deletingPathExtension().lastPathComponent + ".unreadable-\(stamp).json"
        try? fileManager.copyItem(at: url, to: url.deletingLastPathComponent().appendingPathComponent(name))
    }

    /// Decodes one run, or nil if that record is damaged.
    private struct LossyRun: Decodable {
        let run: RunRecord?
        init(from decoder: Decoder) throws {
            run = try? RunRecord(from: decoder)
        }
    }

    func save() {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        do {
            try encoder.encode(profile).write(to: profileURL, options: .atomic)
            try encoder.encode(runs).write(to: runsURL, options: .atomic)
        } catch {
            #if DEBUG
            print("GameStore save failed: \(error)")
            #endif
        }
    }

    private func commit() {
        save()
        NotificationCenter.default.post(name: GameStore.didChange, object: self)
    }

    // MARK: Queries

    func stars(for level: Level) -> Int {
        profile.stars[level.id] ?? 0
    }

    func bestTime(for level: Level) -> Double? {
        profile.bestTimes[level.id]
    }

    /// A level unlocks when the one before it earns at least 1 star; a new planet
    /// unlocks after level 3 of the previous one.
    func isUnlocked(_ level: Level) -> Bool {
        guard let previous = LevelCatalog.previous(before: level) else { return true }
        return stars(for: previous) >= 1
    }

    func isUnlocked(_ planet: PlanetTheme) -> Bool {
        guard let first = LevelCatalog.levels(for: planet).first else { return false }
        return isUnlocked(first)
    }

    func stars(for planet: PlanetTheme) -> Int {
        LevelCatalog.levels(for: planet).reduce(0) { $0 + stars(for: $1) }
    }

    /// The level the Dashboard offers: the first unlocked level without stars,
    /// otherwise the lowest-star level, otherwise the last one.
    var continueLevel: Level {
        if let fresh = LevelCatalog.all.first(where: { isUnlocked($0) && stars(for: $0) == 0 }) {
            return fresh
        }
        if let improvable = LevelCatalog.all.first(where: { stars(for: $0) < 3 }) {
            return improvable
        }
        return LevelCatalog.all.last!
    }

    var allLevelsComplete: Bool {
        LevelCatalog.all.allSatisfy { stars(for: $0) >= 1 }
    }

    func upgradeLevel(_ kind: UpgradeKind) -> Int {
        profile.upgradeLevel(kind)
    }

    // MARK: Runs

    /// Saves a finished or quit run, applies rewards and returns the record.
    @discardableResult
    func record(_ summary: RunSummary, snapshot: UIImage?) -> RunRecord {
        let id = UUID()
        var fileName: String?
        if let image = snapshot {
            // Shown from memory right away; resizing, JPEG encoding and the disk
            // write happen off the main thread so the results animation stays smooth.
            let name = "\(id.uuidString).jpg"
            fileName = name
            imageCache.setObject(image, forKey: name as NSString)
            let url = snapshotsURL.appendingPathComponent(name)
            fileQueue.async {
                guard let data = image.resized(maxWidth: 900).jpegData(compressionQuality: 0.82) else { return }
                try? data.write(to: url, options: .atomic)
            }
        }

        let stars = summary.stars
        let record = RunRecord(id: id, date: Date(), levelID: summary.level.id, completed: summary.completed,
                               stars: stars, time: summary.time, wood: summary.wood, eco: summary.eco,
                               chopped: summary.chopped, planted: summary.planted, bestCombo: summary.bestCombo,
                               crystals: summary.crystals, snapshotFile: fileName)
        runs.insert(record, at: 0)

        // Rewards and lifetime totals
        profile.crystals += summary.crystals
        profile.xp += summary.xp
        profile.totalChopped += summary.chopped
        profile.totalPlanted += summary.planted
        profile.totalWood += summary.wood
        if summary.completed {
            let id = summary.level.id
            profile.stars[id] = max(profile.stars[id] ?? 0, stars)
            if let best = profile.bestTimes[id] {
                profile.bestTimes[id] = min(best, summary.time)
            } else {
                profile.bestTimes[id] = summary.time
            }
            profile.bestEco = max(profile.bestEco, summary.eco)
        }
        commit()
        return record
    }

    func deleteRun(_ run: RunRecord) {
        runs.removeAll { $0.id == run.id }
        if let file = run.snapshotFile {
            imageCache.removeObject(forKey: file as NSString)
            if let url = snapshotURL(for: file) {
                fileQueue.async { try? FileManager.default.removeItem(at: url) }
            }
        }
        commit()
    }

    /// Loads and decodes a run's picture off the main thread (for scrolling lists).
    /// Calls `completion` on the main thread: right away when it is already cached.
    func loadSnapshot(for run: RunRecord, completion: @escaping (UIImage?) -> Void) {
        guard let file = run.snapshotFile else { return completion(nil) }
        let key = file as NSString
        if let cached = imageCache.object(forKey: key) { return completion(cached) }
        guard let url = snapshotURL(for: file) else { return completion(nil) }
        fileQueue.async { [weak self] in
            var image: UIImage?
            if let raw = UIImage(contentsOfFile: url.path) {
                // Draw once here so the JPEG isn't decoded on the main thread at first display.
                let format = UIGraphicsImageRendererFormat.default()
                format.scale = raw.scale
                format.opaque = true
                image = UIGraphicsImageRenderer(size: raw.size, format: format).image { _ in
                    raw.draw(at: .zero)
                }
            }
            DispatchQueue.main.async {
                if let image = image { self?.imageCache.setObject(image, forKey: key) }
                completion(image)
            }
        }
    }

    func snapshot(for run: RunRecord) -> UIImage? {
        guard let file = run.snapshotFile else { return nil }
        if let cached = imageCache.object(forKey: file as NSString) { return cached }
        guard let url = snapshotURL(for: file),
              let image = UIImage(contentsOfFile: url.path) else { return nil }
        imageCache.setObject(image, forKey: file as NSString)
        return image
    }

    // MARK: Seed Drop

    /// Saves a finished Seed Drop run. Returns the crystals earned and whether it beat the best score.
    @discardableResult
    func recordSeedDrop(score: Int, planted: Int) -> (crystals: Int, newBest: Bool) {
        let crystals = SeedDropRules.crystals(score: score)
        let newBest = score > profile.seedDropBest
        profile.seedDropBest = max(profile.seedDropBest, score)
        profile.crystals += crystals
        profile.totalPlanted += planted
        commit()
        return (crystals, newBest)
    }

    // MARK: Upgrades

    func canAfford(_ kind: UpgradeKind) -> Bool {
        let level = upgradeLevel(kind)
        guard level < UpgradeKind.maxLevel else { return false }
        return profile.crystals >= kind.cost(toReach: level + 1)
    }

    /// Spends crystals on the next level of `kind`. Returns false if maxed or too expensive.
    @discardableResult
    func buyUpgrade(_ kind: UpgradeKind) -> Bool {
        guard canAfford(kind) else { return false }
        let next = upgradeLevel(kind) + 1
        profile.crystals -= kind.cost(toReach: next)
        profile.upgrades[kind.rawValue] = next
        commit()
        return true
    }

    // MARK: Settings

    func updateSettings(_ change: (inout PlayerProfile.Settings) -> Void) {
        change(&profile.settings)
        commit()
    }

    // MARK: How to Play

    enum Tutorial { case planet, seedDrop }

    func hasSeenTutorial(_ tutorial: Tutorial) -> Bool {
        switch tutorial {
        case .planet: return profile.seenPlanetTutorial
        case .seedDrop: return profile.seenSeedDropTutorial
        }
    }

    func markTutorialSeen(_ tutorial: Tutorial) {
        switch tutorial {
        case .planet: profile.seenPlanetTutorial = true
        case .seedDrop: profile.seenSeedDropTutorial = true
        }
        save()
    }

    // MARK: Erase

    /// Deletes all progress, runs and snapshots. Settings are kept.
    func resetAll() {
        let settings = profile.settings
        profile = PlayerProfile()
        profile.settings = settings
        runs = []
        imageCache.removeAllObjects()
        let folder = snapshotsURL
        fileQueue.async {
            try? FileManager.default.removeItem(at: folder)
            try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        }
        commit()
    }
}
