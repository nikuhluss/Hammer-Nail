//
//  PlayerFeedbackPreferences.swift
//  Hammer + Nail
//
//  Persisted Sound / Haptics toggles for Jobsite Settings.
//

import Foundation

enum PlayerFeedbackPreferences {
    private static let soundKey = "jobsite.soundEnabled"
    private static let hapticsKey = "jobsite.hapticsEnabled"

    /// Override for unit tests — when set, reads/writes go here instead of UserDefaults.standard.
    static var defaultsOverride: UserDefaults?

    private static var store: UserDefaults {
        defaultsOverride ?? .standard
    }

    /// Defaults to ON when the key has never been written.
    static var isSoundEnabled: Bool {
        get {
            if store.object(forKey: soundKey) == nil { return true }
            return store.bool(forKey: soundKey)
        }
        set { store.set(newValue, forKey: soundKey) }
    }

    /// Defaults to ON when the key has never been written.
    static var isHapticsEnabled: Bool {
        get {
            if store.object(forKey: hapticsKey) == nil { return true }
            return store.bool(forKey: hapticsKey)
        }
        set { store.set(newValue, forKey: hapticsKey) }
    }

    static func resetToDefaults() {
        store.removeObject(forKey: soundKey)
        store.removeObject(forKey: hapticsKey)
    }
}
