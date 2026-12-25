//
//  GamePersistence.swift
//  Hammer + Nail
//
//  Codable disk persistence for GameState with atomic writes,
//  last-good backup, and corrupt-save quarantine.
//

import Foundation

enum GamePersistence {
    private static let fileName = "hammer_nail_save.json"
    private static let backupFileName = "hammer_nail_save.bak.json"

    /// When set (unit tests), all reads/writes go here instead of Application Support.
    static var directoryOverride: URL?

    /// Outcome of a detailed load — used by tests and future diagnostics UI.
    enum LoadOutcome: Equatable {
        case missing
        case loaded(GameState)
        case recoveredFromBackup(GameState)
        case failedCorrupt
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
            let encoder = JSONEncoder()
            // Default date encoding (reference-date Double) round-trips exactly and
            // stays compatible with saves written before this persistence hardening.
            encoder.outputFormatting = [.sortedKeys]
            let data = try encoder.encode(toSave)

            // Atomic write to primary, then refresh last-good backup.
            try data.write(to: saveURL, options: [.atomic])
            try? data.write(to: backupURL, options: [.atomic])
        } catch {
            print("GamePersistence save failed: \(error)")
        }
    }

    static func deleteSave() {
        try? FileManager.default.removeItem(at: saveURL)
        try? FileManager.default.removeItem(at: backupURL)
    }

    // MARK: - Internals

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

    enum PersistenceError: Error {
        case emptyData
        case invalidDate
    }
}
