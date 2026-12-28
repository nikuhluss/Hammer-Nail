//
//  GamePersistence.swift
//  Hammer + Nail
//
//  Codable disk persistence for GameState with atomic writes,
//  last-good backup, corrupt-save quarantine, and iCloud KVS sync.
//

import Foundation

enum GamePersistence {
    private static let fileName = "hammer_nail_save.json"
    private static let backupFileName = "hammer_nail_save.bak.json"
    private static let iCloudKey = "hammer_nail_save_v1"
    private static let lastiCloudPushKey = "hammer_nail_icloud_last_push"

    /// When set (unit tests), all reads/writes go here instead of Application Support.
    static var directoryOverride: URL?

    /// Test seam — inject a fake KVS dictionary instead of NSUbiquitousKeyValueStore.
    static var iCloudStoreOverride: iCloudKeyValueStoreing?

    /// Outcome of a detailed load — used by tests and future diagnostics UI.
    enum LoadOutcome: Equatable {
        case missing
        case loaded(GameState)
        case recoveredFromBackup(GameState)
        case failedCorrupt
    }

    enum SyncOutcome: Equatable {
        case uploaded
        case downloaded(GameState)
        case merged(GameState)
        case unchanged
        case localOnly
        case unavailable
    }

    static var saveDirectory: URL {
        if let directoryOverride {
            if !FileManager.default.fileExists(atPath: directoryOverride.path) {
                try? FileManager.default.createDirectory(at: directoryOverride, withIntermediateDirectories: true)
            }
            return directoryOverride
        }
        let folder = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        let dir = folder.appendingPathComponent("HammerNail", isDirectory: true)
        if !FileManager.default.fileExists(atPath: dir.path) {
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        return dir
    }

    static var saveURL: URL {
        saveDirectory.appendingPathComponent(fileName)
    }

    static var backupURL: URL {
        saveDirectory.appendingPathComponent(backupFileName)
    }

    /// Convenience used by the app: returns a playable state or `nil` (caller starts fresh).
    static func load() -> GameState? {
        switch loadDetailed() {
        case .loaded(let state), .recoveredFromBackup(let state):
            return state
        case .missing, .failedCorrupt:
            return nil
        }
    }

    /// Loads with backup recovery and corrupt-file quarantine.
    static func loadDetailed() -> LoadOutcome {
        let primary = saveURL
        let fm = FileManager.default

        if fm.fileExists(atPath: primary.path) {
            do {
                let data = try Data(contentsOf: primary)
                let state = try decodeState(from: data)
                return .loaded(state)
            } catch {
                print("GamePersistence primary load failed: \(error)")
                quarantineCorruptFile(at: primary)
            }
        } else if !fm.fileExists(atPath: backupURL.path) {
            return .missing
        }

        // Primary missing or corrupt — try last-good backup.
        guard fm.fileExists(atPath: backupURL.path) else {
            return fm.fileExists(atPath: primary.path) ? .failedCorrupt : .missing
        }

        do {
            let data = try Data(contentsOf: backupURL)
            let state = try decodeState(from: data)
            // Restore primary from backup so the next launch is clean.
            try? data.write(to: primary, options: [.atomic])
            print("GamePersistence recovered player progress from backup.")
            return .recoveredFromBackup(state)
        } catch {
            print("GamePersistence backup load failed: \(error)")
            quarantineCorruptFile(at: backupURL)
            return .failedCorrupt
        }
    }

    static func save(_ state: GameState) {
        do {
            var toSave = state
            toSave.schemaVersion = GameState.currentSchemaVersion
            let data = try encodeState(toSave)

            // Atomic write to primary, then refresh last-good backup.
            try data.write(to: saveURL, options: [.atomic])
            try? data.write(to: backupURL, options: [.atomic])

            // Quiet background push — never blocks, never throws to caller.
            // Skip hermetic disk-only fixtures unless a mock iCloud store is injected.
            if directoryOverride == nil || iCloudStoreOverride != nil {
                _ = pushToiCloud(toSave)
            }
        } catch {
            print("GamePersistence save failed: \(error)")
        }
    }

    static func deleteSave() {
        try? FileManager.default.removeItem(at: saveURL)
        try? FileManager.default.removeItem(at: backupURL)
        iCloudStore()?.removeObject(forKey: iCloudKey)
    }

    // MARK: - iCloud Key-Value Sync

    static func iCloudSyncStatus(now: Date = Date()) -> iCloudSyncStatus {
        guard let store = iCloudStore(), store.isCloudAvailable else {
            // Token absence usually means signed out of iCloud.
            if FileManager.default.ubiquityIdentityToken == nil, iCloudStoreOverride == nil {
                return .localOnly
            }
            return .unavailable
        }
        if FileManager.default.ubiquityIdentityToken == nil, iCloudStoreOverride == nil {
            return .localOnly
        }
        let last = store.object(forKey: lastiCloudPushKey) as? Date
        return .synced(date: last)
    }

    /// Pull remote save (if any), merge with local, write the winner back both places.
    @discardableResult
    static func syncWithiCloud(local: GameState? = nil) -> SyncOutcome {
        guard let store = iCloudStore(), store.isCloudAvailable else {
            if FileManager.default.ubiquityIdentityToken == nil, iCloudStoreOverride == nil {
                return .localOnly
            }
            return .unavailable
        }
        if FileManager.default.ubiquityIdentityToken == nil, iCloudStoreOverride == nil {
            return .localOnly
        }

        store.synchronize()

        let localState = local ?? load() ?? .fresh()
        guard let remoteData = store.data(forKey: iCloudKey) else {
            _ = pushToiCloud(localState)
            return .uploaded
        }

        let remoteState: GameState
        do {
            remoteState = try decodeState(from: remoteData)
        } catch {
            print("GamePersistence iCloud decode failed: \(error)")
            _ = pushToiCloud(localState)
            return .uploaded
        }

        if remoteState == localState {
            return .unchanged
        }

        let merged = mergeSaves(local: localState, remote: remoteState)
        saveLocalOnly(merged)
        _ = pushToiCloud(merged)

        if merged == localState {
            return .unchanged
        }
        if merged == remoteState {
            return .downloaded(merged)
        }
        return .merged(merged)
    }

    @discardableResult
    static func pushToiCloud(_ state: GameState) -> Bool {
        guard let store = iCloudStore(), store.isCloudAvailable else { return false }
        if FileManager.default.ubiquityIdentityToken == nil, iCloudStoreOverride == nil {
            return false
        }
        do {
            var toSave = state
            toSave.schemaVersion = GameState.currentSchemaVersion
            let data = try encodeState(toSave)
            // NSUbiquitousKeyValueStore caps values ~1 MB; our JSON is tiny.
            store.set(data, forKey: iCloudKey)
            store.set(Date(), forKey: lastiCloudPushKey)
            store.synchronize()
            return true
        } catch {
            print("GamePersistence iCloud push failed: \(error)")
            return false
        }
    }

    /// Deterministic conflict resolution — never lose lifetime mastery or purchased Builder Bucks.
    static func mergeSaves(local: GameState, remote: GameState) -> GameState {
        let localM = GameState.migrated(from: local)
        let remoteM = GameState.migrated(from: remote)

        // Prefer the save with higher lifetime nails; tie-break on lastSaveDate.
        let primary: GameState
        let secondary: GameState
        if localM.totalNailsHammered > remoteM.totalNailsHammered {
            primary = localM
            secondary = remoteM
        } else if remoteM.totalNailsHammered > localM.totalNailsHammered {
            primary = remoteM
            secondary = localM
        } else if localM.lastSaveDate >= remoteM.lastSaveDate {
            primary = localM
            secondary = remoteM
        } else {
            primary = remoteM
            secondary = localM
        }

        var merged = primary

        merged.totalNailsHammered = max(localM.totalNailsHammered, remoteM.totalNailsHammered)
        merged.runNailsHammered = max(localM.runNailsHammered, remoteM.runNailsHammered)
        merged.totalBlueprintsEarned = max(localM.totalBlueprintsEarned, remoteM.totalBlueprintsEarned)
        merged.blueprints = max(localM.blueprints, remoteM.blueprints)
        merged.renovationCount = max(localM.renovationCount, remoteM.renovationCount)
        merged.handleTier = max(localM.handleTier, remoteM.handleTier)
        merged.hasProHammer = localM.hasProHammer || remoteM.hasProHammer
        merged.lifetimeWorkOrdersCompleted = max(localM.lifetimeWorkOrdersCompleted, remoteM.lifetimeWorkOrdersCompleted)
        merged.lifetimeGoldenNailsCaught = max(localM.lifetimeGoldenNailsCaught, remoteM.lifetimeGoldenNailsCaught)
        merged.purchasedBuilderBucks = max(localM.purchasedBuilderBucks, remoteM.purchasedBuilderBucks)
        merged.builderBucks = max(max(localM.builderBucks, remoteM.builderBucks), merged.purchasedBuilderBucks)

        merged.lifetimeCompletedJobIDs = Array(Set(localM.lifetimeCompletedJobIDs + remoteM.lifetimeCompletedJobIDs)).sorted()
        merged.unlockedCosmeticIDs = Array(Set(localM.unlockedCosmeticIDs + remoteM.unlockedCosmeticIDs)).sorted()
        merged.unlockedAchievementIDs = Array(Set(localM.unlockedAchievementIDs + remoteM.unlockedAchievementIDs)).sorted()
        merged.unlockedSynergies = Array(Set(localM.unlockedSynergies + remoteM.unlockedSynergies)).sorted()
        merged.creditedTransactionIDs = Array(
            Set(localM.creditedTransactionIDs + remoteM.creditedTransactionIDs)
        ).sorted().suffix(200).map { $0 }

        var ranks = merged.blueprintPerkRanks
        for perk in Phase3Catalog.blueprintPerks {
            let key = perk.id.rawValue
            let best = max(localM.blueprintPerkRanks[key] ?? 0, remoteM.blueprintPerkRanks[key] ?? 0)
            ranks[key] = min(best, perk.maxRank)
        }
        merged.blueprintPerkRanks = ranks

        // Keep equipped cosmetics only if unlocked after the union.
        if !merged.unlockedCosmeticIDs.contains(merged.equippedNailFinishID) {
            // Prefer whichever device's equipped finish is still valid.
            if merged.unlockedCosmeticIDs.contains(secondary.equippedNailFinishID) {
                merged.equippedNailFinishID = secondary.equippedNailFinishID
            } else {
                merged.equippedNailFinishID = EarnableCosmeticCatalog.defaultNailFinishID
            }
        }
        if !merged.unlockedCosmeticIDs.contains(merged.equippedBoardStainID) {
            if merged.unlockedCosmeticIDs.contains(secondary.equippedBoardStainID) {
                merged.equippedBoardStainID = secondary.equippedBoardStainID
            } else {
                merged.equippedBoardStainID = EarnableCosmeticCatalog.defaultBoardStainID
            }
        }

        // Daily check-in: keep the more recent claim.
        let localClaim = localM.dailyCheckInLastClaimDate ?? .distantPast
        let remoteClaim = remoteM.dailyCheckInLastClaimDate ?? .distantPast
        if remoteClaim > localClaim {
            merged.dailyCheckInDayKey = remoteM.dailyCheckInDayKey
            merged.dailyCheckInStreak = remoteM.dailyCheckInStreak
            merged.dailyCheckInLastClaimDate = remoteM.dailyCheckInLastClaimDate
        }

        merged.lastSaveDate = max(localM.lastSaveDate, remoteM.lastSaveDate)
        return GameState.migrated(from: merged)
    }

    // MARK: - Internals

    private static func saveLocalOnly(_ state: GameState) {
        do {
            var toSave = state
            toSave.schemaVersion = GameState.currentSchemaVersion
            let data = try encodeState(toSave)
            try data.write(to: saveURL, options: [.atomic])
            try? data.write(to: backupURL, options: [.atomic])
        } catch {
            print("GamePersistence local save failed: \(error)")
        }
    }

    private static func encodeState(_ state: GameState) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return try encoder.encode(state)
    }

    private static func decodeState(from data: Data) throws -> GameState {
        // Reject empty / clearly non-JSON payloads early.
        guard !data.isEmpty else {
            throw PersistenceError.emptyData
        }

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            if let seconds = try? container.decode(Double.self) {
                return Date(timeIntervalSinceReferenceDate: seconds)
            }
            let string = try container.decode(String.self)
            if let date = ISO8601DateFormatter().date(from: string) {
                return date
            }
            // Fallback: older AbsoluteFormatter-style if ever present.
            let formatter = ISO8601DateFormatter()
            formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            if let date = formatter.date(from: string) {
                return date
            }
            throw PersistenceError.invalidDate
        }

        var state = try decoder.decode(GameState.self, from: data)
        state = GameState.migrated(from: state)
        return state
    }

    private static func quarantineCorruptFile(at url: URL) {
        let stamp = Int(Date().timeIntervalSince1970)
        let quarantine = url.deletingLastPathComponent()
            .appendingPathComponent("\(url.deletingPathExtension().lastPathComponent).corrupt.\(stamp).json")
        try? FileManager.default.moveItem(at: url, to: quarantine)
        print("GamePersistence quarantined corrupt save at \(quarantine.lastPathComponent)")
    }

    private static func iCloudStore() -> iCloudKeyValueStoreing? {
        if let iCloudStoreOverride { return iCloudStoreOverride }
        return NSUbiquitousKeyValueStore.default
    }

    enum PersistenceError: Error {
        case emptyData
        case invalidDate
    }
}

/// Narrow protocol so unit tests can fake iCloud without touching the real KVS.
protocol iCloudKeyValueStoreing: AnyObject {
    var isCloudAvailable: Bool { get }
    func data(forKey aKey: String) -> Data?
    func set(_ aData: Data?, forKey aKey: String)
    func object(forKey aKey: String) -> Any?
    func set(_ anObject: Any?, forKey aKey: String)
    func removeObject(forKey aKey: String)
    @discardableResult func synchronize() -> Bool
}

extension NSUbiquitousKeyValueStore: iCloudKeyValueStoreing {
    var isCloudAvailable: Bool { true }
}

/// In-memory KVS for unit tests.
final class MockiCloudKeyValueStore: iCloudKeyValueStoreing {
    var isCloudAvailable: Bool = true
    private var storage: [String: Any] = [:]

    func data(forKey aKey: String) -> Data? {
        storage[aKey] as? Data
    }

    func set(_ aData: Data?, forKey aKey: String) {
        if let aData {
            storage[aKey] = aData
        } else {
            storage.removeValue(forKey: aKey)
        }
    }

    func object(forKey aKey: String) -> Any? {
        storage[aKey]
    }

    func set(_ anObject: Any?, forKey aKey: String) {
        if let anObject {
            storage[aKey] = anObject
        } else {
            storage.removeValue(forKey: aKey)
        }
    }

    func removeObject(forKey aKey: String) {
        storage.removeValue(forKey: aKey)
    }

    @discardableResult
    func synchronize() -> Bool { true }
}
