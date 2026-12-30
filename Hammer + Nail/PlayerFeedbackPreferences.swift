//
//  PlayerFeedbackPreferences.swift
//  Hammer + Nail
//
//  Persisted Sound / Haptics / Hammer Side toggles for Jobsite Settings.
//  Hammer side also mirrors to iCloud Key-Value Storage when available so
//  iPhone ↔ iPad stay aligned without touching the GameState save schema.
//

import Foundation

enum PlayerFeedbackPreferences {
    private static let soundKey = "jobsite.soundEnabled"
    private static let hapticsKey = "jobsite.hapticsEnabled"
    private static let hammerSideKey = "jobsite.hammerSide"
    private static let blueprintsTipKey = "jobsite.blueprintsTipSeen"
    /// Separate from the GameState save blob so schema v1–v4 stays untouched.
    private static let hammerSideiCloudKey = "jobsite.hammerSide"

    /// Override for unit tests — when set, reads/writes go here instead of UserDefaults.standard.
    static var defaultsOverride: UserDefaults?

    /// Override for unit tests — inject a fake KVS instead of NSUbiquitousKeyValueStore.
    static var iCloudStoreOverride: iCloudKeyValueStoreing?

    /// Serializes preference reads/writes so parallel unit-test suites cannot clobber overrides.
    private static let lock = NSRecursiveLock()

    private static var store: UserDefaults {
        defaultsOverride ?? .standard
    }

    private static func iCloudStore() -> iCloudKeyValueStoreing? {
        if let iCloudStoreOverride { return iCloudStoreOverride }
        // Real KVS can SEGV under XCTest parallel simulator clones — skip unless overridden.
        if ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil {
            return nil
        }
        return NSUbiquitousKeyValueStore.default
    }

    /// Runs `body` while preference storage is isolated to the given test stores.
    static func withIsolatedTestStores<T>(
        defaults: UserDefaults,
        iCloud: iCloudKeyValueStoreing? = nil,
        reset: Bool = true,
        _ body: () throws -> T
    ) rethrows -> T {
        lock.lock()
        let previousDefaults = defaultsOverride
        let previousCloud = iCloudStoreOverride
        defaultsOverride = defaults
        if let iCloud {
            iCloudStoreOverride = iCloud
        }
        if reset {
            resetToDefaultsUnlocked()
        }
        defer {
            defaultsOverride = previousDefaults
            iCloudStoreOverride = previousCloud
            lock.unlock()
        }
        return try body()
    }

    private static func locked<T>(_ body: () -> T) -> T {
        lock.lock()
        defer { lock.unlock() }
        return body()
    }

    /// Defaults to ON when the key has never been written.
    static var isSoundEnabled: Bool {
        get {
            locked {
                if store.object(forKey: soundKey) == nil { return true }
                return store.bool(forKey: soundKey)
            }
        }
        set { locked { store.set(newValue, forKey: soundKey) } }
    }

    /// Defaults to ON when the key has never been written.
    static var isHapticsEnabled: Bool {
        get {
            locked {
                if store.object(forKey: hapticsKey) == nil { return true }
                return store.bool(forKey: hapticsKey)
            }
        }
        set { locked { store.set(newValue, forKey: hapticsKey) } }
    }

    /// Which side of the nail the hammer rests on. Defaults to `.right` (existing behavior).
    /// Local UserDefaults wins once written; iCloud seeds first launch and mirrors changes.
    static var hammerSide: HammerSide {
        get {
            locked {
                if let raw = store.string(forKey: hammerSideKey),
                   let side = HammerSide(rawValue: raw) {
                    return side
                }
                if let cloud = iCloudStore()?.object(forKey: hammerSideiCloudKey) as? String,
                   let side = HammerSide(rawValue: cloud) {
                    // Cache locally so subsequent reads stay fast and offline-safe.
                    store.set(side.rawValue, forKey: hammerSideKey)
                    return side
                }
                return .default
            }
        }
        set {
            let shouldNotify: Bool = locked {
                let previous = store.string(forKey: hammerSideKey).flatMap(HammerSide.init(rawValue:))
                store.set(newValue.rawValue, forKey: hammerSideKey)
                if let cloud = iCloudStore(), cloud.isCloudAvailable {
                    cloud.set(newValue.rawValue, forKey: hammerSideiCloudKey)
                    _ = cloud.synchronize()
                }
                return previous != newValue
            }
            if shouldNotify {
                NotificationCenter.default.post(name: .hammerSideDidChange, object: newValue)
            }
        }
    }

    /// First-time Blueprints tip — shown once, never again. Not part of the GameState save.
    static var hasSeenBlueprintsTip: Bool {
        get { locked { store.bool(forKey: blueprintsTipKey) } }
        set { locked { store.set(newValue, forKey: blueprintsTipKey) } }
    }

    static func resetToDefaults() {
        locked { resetToDefaultsUnlocked() }
    }

    private static func resetToDefaultsUnlocked() {
        store.removeObject(forKey: soundKey)
        store.removeObject(forKey: hapticsKey)
        store.removeObject(forKey: hammerSideKey)
        store.removeObject(forKey: blueprintsTipKey)
        iCloudStore()?.removeObject(forKey: hammerSideiCloudKey)
    }
}
