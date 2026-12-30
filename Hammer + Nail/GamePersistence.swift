//
//  GamePersistence.swift
//  Hammer + Nail
//
//  Codable disk persistence for GameState with atomic writes,
//  last-good backup, corrupt-save quarantine, and iCloud KVS sync.
//

import Foundation

/// Two save slots that never touch each other. Only the live game syncs to iCloud.
enum SaveChannel: String, CaseIterable, Equatable {
    case live
    case test

    var title: String {
        switch self {
        case .live: return "Live"
        case .test: return "Test Workshop"
        }
    }
}

enum GamePersistence {
    private static let channelKey = "jobsite.saveChannel"

    /// The slot being played. A device setting, never part of a save.
    static var channel: SaveChannel {
        get {
            locked {
                if _directoryOverride != nil { return _testChannel }
                if DemoScreenshotSeed.isEnabled { return .live }
                return UserDefaults.standard.string(forKey: channelKey).flatMap(SaveChannel.init(rawValue:)) ?? .live
            }
        }
        set {
            locked {
                if _directoryOverride != nil {
                    _testChannel = newValue
                } else {
                    UserDefaults.standard.set(newValue.rawValue, forKey: channelKey)
                }
            }
        }
    }

    private static func fileName(_ channel: SaveChannel) -> String {
        channel == .live ? "hammer_nail_save.json" : "hammer_nail_test_save.json"
    }

    private static func backupFileName(_ channel: SaveChannel) -> String {
        channel == .live ? "hammer_nail_save.bak.json" : "hammer_nail_test_save.bak.json"
    }

    private static let iCloudKey = "hammer_nail_save_v1"
    private static let lastiCloudPushKey = "hammer_nail_icloud_last_push"

    /// When set (unit tests), all reads/writes go here instead of Application Support.
    static var directoryOverride: URL? {
        get { locked { _directoryOverride } }
        set { locked { _directoryOverride = newValue } }
    }

    /// Test seam — inject a fake KVS dictionary instead of NSUbiquitousKeyValueStore.
    static var iCloudStoreOverride: iCloudKeyValueStoreing? {
        get { locked { _iCloudStoreOverride } }
        set { locked { _iCloudStoreOverride = newValue } }
    }

    /// Serializes persistence and test-seam mutations so parallel suites cannot
    /// clobber `directoryOverride` / `iCloudStoreOverride` (that race crashed CI
    /// with `-[NSTaggedPointerString count]` inside MockiCloudKeyValueStore).
    private static let lock = NSRecursiveLock()
    private static var _directoryOverride: URL?
    private static var _testChannel = SaveChannel.live
    private static var _iCloudStoreOverride: iCloudKeyValueStoreing?

    private static func locked<T>(_ body: () throws -> T) rethrows -> T {
        lock.lock()
        defer { lock.unlock() }
        return try body()
    }

    /// Runs `body` while persistence is isolated to a temp directory (and optional mock KVS).
    static func withIsolatedTestStores<T>(
        directory: URL,
        iCloudStore: iCloudKeyValueStoreing? = nil,
        _ body: () throws -> T
    ) rethrows -> T {
        try locked {
            let previousDir = _directoryOverride
            let previousCloud = _iCloudStoreOverride
            let previousChannel = _testChannel
            _testChannel = .live
            _directoryOverride = directory
            if let iCloudStore {
                _iCloudStoreOverride = iCloudStore
            }
            defer {
                _directoryOverride = previousDir
                _testChannel = previousChannel
                _iCloudStoreOverride = previousCloud
            }
            return try body()
        }
    }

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
        locked {
            if let directoryOverride = _directoryOverride {
                if !FileManager.default.fileExists(atPath: directoryOverride.path) {
                    try? FileManager.default.createDirectory(at: directoryOverride, withIntermediateDirectories: true)
                }
                return directoryOverride
            }
            // ASC screenshot UI tests use an isolated folder so real player saves are untouched.
            if DemoScreenshotSeed.isEnabled {
                return DemoScreenshotSeed.isolatedDirectory
            }
            let folder = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? FileManager.default.temporaryDirectory
            let dir = folder.appendingPathComponent("HammerNail", isDirectory: true)
            if !FileManager.default.fileExists(atPath: dir.path) {
                try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            }
            return dir
        }
    }

    static var saveURL: URL {
        saveDirectory.appendingPathComponent(fileName(channel))
    }

    static var backupURL: URL {
        saveDirectory.appendingPathComponent(backupFileName(channel))
    }

    private static var saveDirectoryUnlocked: URL {
        if let directoryOverride = _directoryOverride {
            if !FileManager.default.fileExists(atPath: directoryOverride.path) {
                try? FileManager.default.createDirectory(at: directoryOverride, withIntermediateDirectories: true)
            }
            return directoryOverride
        }
        if DemoScreenshotSeed.isEnabled {
            return DemoScreenshotSeed.isolatedDirectory
        }
        let folder = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        let dir = folder.appendingPathComponent("HammerNail", isDirectory: true)
        if !FileManager.default.fileExists(atPath: dir.path) {
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        return dir
    }

    private static func saveURLUnlocked(_ channel: SaveChannel) -> URL {
        saveDirectoryUnlocked.appendingPathComponent(fileName(channel))
    }

    private static func backupURLUnlocked(_ channel: SaveChannel) -> URL {
        saveDirectoryUnlocked.appendingPathComponent(backupFileName(channel))
    }

    /// Convenience used by the app: returns a playable state or `nil` (caller starts fresh).
    static func load(channel: SaveChannel? = nil) -> GameState? {
        locked {
            if DemoScreenshotSeed.isEnabled {
                // Always seed the demo board for ASC screenshots; never read production saves.
                return GameState.migrated(from: DemoScreenshotSeed.makeState())
            }
            switch loadDetailedUnlocked(channel ?? self.channel) {
            case .loaded(let state), .recoveredFromBackup(let state):
                return state
            case .missing, .failedCorrupt:
                return nil
            }
        }
    }

    /// Loads with backup recovery and corrupt-file quarantine.
    static func loadDetailed() -> LoadOutcome {
        locked { loadDetailedUnlocked(channel) }
    }

    private static func loadDetailedUnlocked(_ channel: SaveChannel) -> LoadOutcome {
        let primary = saveURLUnlocked(channel)
        let backup = backupURLUnlocked(channel)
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
        } else if !fm.fileExists(atPath: backup.path) {
            return .missing
        }

        // Primary missing or corrupt — try last-good backup.
        guard fm.fileExists(atPath: backup.path) else {
            return fm.fileExists(atPath: primary.path) ? .failedCorrupt : .missing
        }

        do {
            let data = try Data(contentsOf: backup)
            let state = try decodeState(from: data)
            // Restore primary from backup so the next launch is clean.
            try? data.write(to: primary, options: [.atomic])
            print("GamePersistence recovered player progress from backup.")
            return .recoveredFromBackup(state)
        } catch {
            print("GamePersistence backup load failed: \(error)")
            quarantineCorruptFile(at: backup)
            return .failedCorrupt
        }
    }

    static func save(_ state: GameState, channel: SaveChannel? = nil) {
        locked {
            let channel = channel ?? self.channel
            do {
                var toSave = state
                toSave.schemaVersion = GameState.currentSchemaVersion
                let data = try encodeState(toSave)

                // Atomic write to primary, then refresh last-good backup.
                try data.write(to: saveURLUnlocked(channel), options: [.atomic])
                try? data.write(to: backupURLUnlocked(channel), options: [.atomic])

                // Quiet background push — never blocks, never throws to caller.
                // Skip hermetic disk-only fixtures unless a mock iCloud store is injected.
                if channel == .live, _directoryOverride == nil || _iCloudStoreOverride != nil {
                    _ = pushToiCloudUnlocked(toSave)
                }
            } catch {
                print("GamePersistence save failed: \(error)")
            }
        }
    }

    static func deleteSave() {
        locked {
            let channel = self.channel
            try? FileManager.default.removeItem(at: saveURLUnlocked(channel))
            try? FileManager.default.removeItem(at: backupURLUnlocked(channel))
            if channel == .live { iCloudStoreUnlocked()?.removeObject(forKey: iCloudKey) }
        }
    }

    /// Crates bought while the Test Workshop is open still belong to the live game.
    @discardableResult
    static func creditLiveSave(builderBucks amount: Int, transactionID: String?) -> Bool {
        locked {
            let model = GameModel(state: load(channel: .live) ?? .fresh())
            guard model.creditBuilderBucks(amount, transactionID: transactionID) else { return false }
            save(model.state, channel: .live)
            return true
        }
    }

    // MARK: - Export / import

    enum ImportError: Error, Equatable {
        case notASave
        case damaged
        case tooNew

        var message: String {
            switch self {
            case .notASave: return "That isn’t a Hammer! save code. Copy the whole code and try again."
            case .damaged: return "That save code is damaged or incomplete."
            case .tooNew: return "That save comes from a newer version of Hammer! Update the app, then import it."
            }
        }
    }

    private struct ExportEnvelope: Codable {
        static let currentFormat = 1
        let format: Int
        let schemaVersion: Int
        let checksum: String
        let state: Data
    }

    private static let exportPrefix = "HAMMER1."

    /// A text code holding the whole save.
    static func exportCode(for state: GameState) throws -> String {
        let data = try encodeState(state)
        let envelope = ExportEnvelope(
            format: ExportEnvelope.currentFormat,
            schemaVersion: GameState.currentSchemaVersion,
            checksum: checksum(data),
            state: data
        )
        return exportPrefix + (try JSONEncoder().encode(envelope)).base64EncodedString()
    }

    /// Reads a code without touching the current game. Older schemas are migrated.
    static func importState(from code: String) throws -> GameState {
        let compact = code.components(separatedBy: .whitespacesAndNewlines).joined()
        guard compact.hasPrefix(exportPrefix) else { throw ImportError.notASave }
        guard let raw = Data(base64Encoded: String(compact.dropFirst(exportPrefix.count))),
              let envelope = try? JSONDecoder().decode(ExportEnvelope.self, from: raw) else {
            throw ImportError.damaged
        }
        guard envelope.format <= ExportEnvelope.currentFormat,
              envelope.schemaVersion <= GameState.currentSchemaVersion else {
            throw ImportError.tooNew
        }
        guard checksum(envelope.state) == envelope.checksum,
              let state = try? decodeState(from: envelope.state) else {
            throw ImportError.damaged
        }
        return state
    }

    /// FNV-1a. Catches a cut-off or mistyped code; it is not a security check.
    private static func checksum(_ data: Data) -> String {
        var hash: UInt64 = 0xcbf2_9ce4_8422_2325
        for byte in data {
            hash = (hash ^ UInt64(byte)) &* 0x100_0000_01b3
        }
        return String(hash, radix: 16)
    }

    // MARK: - iCloud Key-Value Sync

    static func iCloudSyncStatus(now: Date = Date()) -> iCloudSyncStatus {
        locked {
            guard let store = iCloudStoreUnlocked(), store.isCloudAvailable else {
                // Token absence usually means signed out of iCloud.
                if FileManager.default.ubiquityIdentityToken == nil, _iCloudStoreOverride == nil {
                    return .localOnly
                }
                return .unavailable
            }
            if FileManager.default.ubiquityIdentityToken == nil, _iCloudStoreOverride == nil {
                return .localOnly
            }
            let last = store.object(forKey: lastiCloudPushKey) as? Date
            return .synced(date: last)
        }
    }

    /// Pull remote save (if any), merge with local, write the winner back both places.
    @discardableResult
    static func syncWithiCloud(local: GameState? = nil) -> SyncOutcome {
        locked {
            // The Test Workshop never leaves this device.
            channel == .live ? syncWithiCloudUnlocked(local: local) : .localOnly
        }
    }

    private static func syncWithiCloudUnlocked(local: GameState?) -> SyncOutcome {
        guard let store = iCloudStoreUnlocked(), store.isCloudAvailable else {
            if FileManager.default.ubiquityIdentityToken == nil, _iCloudStoreOverride == nil {
                return .localOnly
            }
            return .unavailable
        }
        if FileManager.default.ubiquityIdentityToken == nil, _iCloudStoreOverride == nil {
            return .localOnly
        }

        store.synchronize()

        let localState = local ?? {
            switch loadDetailedUnlocked(.live) {
            case .loaded(let state), .recoveredFromBackup(let state):
                return state
            case .missing, .failedCorrupt:
                return .fresh()
            }
        }()
        guard let remoteData = store.data(forKey: iCloudKey) else {
            _ = pushToiCloudUnlocked(localState)
            return .uploaded
        }

        let remoteState: GameState
        do {
            remoteState = try decodeState(from: remoteData)
        } catch {
            print("GamePersistence iCloud decode failed: \(error)")
            _ = pushToiCloudUnlocked(localState)
            return .uploaded
        }

        if remoteState == localState {
            return .unchanged
        }

        let merged = mergeSaves(local: localState, remote: remoteState)
        saveLocalOnly(merged)
        _ = pushToiCloudUnlocked(merged)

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
        locked { pushToiCloudUnlocked(state) }
    }

    @discardableResult
    private static func pushToiCloudUnlocked(_ state: GameState) -> Bool {
        guard let store = iCloudStoreUnlocked(), store.isCloudAvailable else { return false }
        if FileManager.default.ubiquityIdentityToken == nil, _iCloudStoreOverride == nil {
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

        // A wipe or import starts a new epoch. The older game must not leak back in,
        // but anything paid for on either device still counts.
        if localM.saveEpoch != remoteM.saveEpoch {
            let (newer, older) = localM.saveEpoch > remoteM.saveEpoch ? (localM, remoteM) : (remoteM, localM)
            var merged = newer
            merged.keepPurchases(from: older)
            merged.hasProHammer = localM.hasProHammer || remoteM.hasProHammer
            return GameState.migrated(from: merged)
        }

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

        merged.unlockedSkillNodeIDs = Array(Set(localM.unlockedSkillNodeIDs + remoteM.unlockedSkillNodeIDs))
        merged.lifetimeTaps = max(localM.lifetimeTaps, remoteM.lifetimeTaps)
        merged.lifetimeHandNails = max(localM.lifetimeHandNails, remoteM.lifetimeHandNails)
        merged.gameStartedAt = min(localM.gameStartedAt, remoteM.gameStartedAt)
        merged.lastFetchDate = [localM.lastFetchDate, remoteM.lastFetchDate].compactMap { $0 }.max()
        // Upgrades follow the leading save, plus the other device's when both are on the same run.
        if localM.renovationCount == remoteM.renovationCount {
            merged.ownedUpgradeIDs = Array(Set(localM.ownedUpgradeIDs + remoteM.ownedUpgradeIDs))
        }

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
            try data.write(to: saveURLUnlocked(.live), options: [.atomic])
            try? data.write(to: backupURLUnlocked(.live), options: [.atomic])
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

    private static func iCloudStoreUnlocked() -> iCloudKeyValueStoreing? {
        if let iCloudStoreOverride = _iCloudStoreOverride { return iCloudStoreOverride }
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

/// In-memory KVS for unit tests. Dictionary mutations are locked — Swift
/// dictionaries are not thread-safe, and parallel suites previously crashed
/// here with `-[NSTaggedPointerString count]`.
final class MockiCloudKeyValueStore: iCloudKeyValueStoreing {
    var isCloudAvailable: Bool = true
    private var storage: [String: Any] = [:]
    private let lock = NSLock()

    func data(forKey aKey: String) -> Data? {
        lock.lock()
        defer { lock.unlock() }
        return storage[aKey] as? Data
    }

    func set(_ aData: Data?, forKey aKey: String) {
        lock.lock()
        defer { lock.unlock() }
        if let aData {
            storage[aKey] = aData
        } else {
            storage.removeValue(forKey: aKey)
        }
    }

    func object(forKey aKey: String) -> Any? {
        lock.lock()
        defer { lock.unlock() }
        return storage[aKey]
    }

    func set(_ anObject: Any?, forKey aKey: String) {
        lock.lock()
        defer { lock.unlock() }
        if let anObject {
            storage[aKey] = anObject
        } else {
            storage.removeValue(forKey: aKey)
        }
    }

    func removeObject(forKey aKey: String) {
        lock.lock()
        defer { lock.unlock() }
        storage.removeValue(forKey: aKey)
    }

    @discardableResult
    func synchronize() -> Bool { true }
}
