//
//  GamePersistence.swift
//  Hammer + Nail
//
//  Codable disk persistence for GameState.
//

import Foundation

enum GamePersistence {
    private static let fileName = "hammer_nail_save.json"

    static var saveURL: URL {
        let folder = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        let dir = folder.appendingPathComponent("HammerNail", isDirectory: true)
        if !FileManager.default.fileExists(atPath: dir.path) {
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        return dir.appendingPathComponent(fileName)
    }

    static func load() -> GameState? {
        let url = saveURL
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        do {
            let data = try Data(contentsOf: url)
            return try JSONDecoder().decode(GameState.self, from: data)
        } catch {
            print("GamePersistence load failed: \(error)")
            return nil
        }
    }

    static func save(_ state: GameState) {
        do {
            let data = try JSONEncoder().encode(state)
            try data.write(to: saveURL, options: [.atomic])
        } catch {
            print("GamePersistence save failed: \(error)")
        }
    }

    static func deleteSave() {
        try? FileManager.default.removeItem(at: saveURL)
    }
}
