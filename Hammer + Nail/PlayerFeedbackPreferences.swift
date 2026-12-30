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
    private static let quickButtonsKey = "jobsite.quickButtons"
    private static let wallColorKey = "jobsite.wallColor"
    private static let sawdustColorKey = "jobsite.sawdustColor"
    private static let storeSellingKey = "jobsite.storeSelling"
    private static let storeQuantityKey = "jobsite.storeQuantity"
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

    // MARK: - Screen preferences (never part of the save)

    /// Shortcut buttons shown on the Build screen, in order.
    static var quickButtons: [QuickButton] {
        get {
            locked {
                guard let raw = store.array(forKey: quickButtonsKey) as? [String] else { return QuickButton.allCases }
                return raw.compactMap(QuickButton.init(rawValue:))
            }
        }
        set { locked { store.set(newValue.map(\.rawValue), forKey: quickButtonsKey) } }
    }

    static var wallColor: WallColor {
        get { locked { store.string(forKey: wallColorKey).flatMap(WallColor.init(rawValue:)) ?? .workshop } }
        set { locked { store.set(newValue.rawValue, forKey: wallColorKey) } }
    }

    static var sawdustColor: SawdustColor {
        get { locked { store.string(forKey: sawdustColorKey).flatMap(SawdustColor.init(rawValue:)) ?? .pine } }
        set { locked { store.set(newValue.rawValue, forKey: sawdustColorKey) } }
    }

    static var isSellingInStore: Bool {
        get { locked { store.bool(forKey: storeSellingKey) } }
        set { locked { store.set(newValue, forKey: storeSellingKey) } }
    }

    static var storeQuantity: HelperBuyQuantity {
        get {
            locked {
                (store.object(forKey: storeQuantityKey) as? Int).flatMap(HelperBuyQuantity.init(rawValue:)) ?? .one
            }
        }
        set { locked { store.set(newValue.rawValue, forKey: storeQuantityKey) } }
    }

    static func resetToDefaults() {
        locked { resetToDefaultsUnlocked() }
    }

    private static func resetToDefaultsUnlocked() {
        store.removeObject(forKey: soundKey)
        store.removeObject(forKey: hapticsKey)
        store.removeObject(forKey: hammerSideKey)
        store.removeObject(forKey: blueprintsTipKey)
        store.removeObject(forKey: quickButtonsKey)
        store.removeObject(forKey: wallColorKey)
        store.removeObject(forKey: sawdustColorKey)
        store.removeObject(forKey: storeSellingKey)
        store.removeObject(forKey: storeQuantityKey)
        iCloudStore()?.removeObject(forKey: hammerSideiCloudKey)
    }
}

// MARK: - Preference values

/// Shortcuts the player can pin to the Build screen. Each needs its tree node.
enum QuickButton: String, CaseIterable, Equatable {
    case powerSwings
    case dog
    case nightShift
    case season

    var requiredNode: SkillNodeID {
        switch self {
        case .powerSwings: return .powerSwings
        case .dog: return .shopDog
        case .nightShift: return .nightShift
        case .season: return .seasonCalendar
        }
    }

    var title: String {
        switch self {
        case .powerSwings: return "Power Swings"
        case .dog: return "Shop Dog"
        case .nightShift: return "Night Shift"
        case .season: return "Season"
        }
    }
}

enum WallColor: String, CaseIterable, Equatable {
    case workshop
    case sky
    case meadow
    case sunset
    case midnight

    var title: String {
        switch self {
        case .workshop: return "Workshop"
        case .sky: return "Clear Sky"
        case .meadow: return "Meadow"
        case .sunset: return "Sunset"
        case .midnight: return "Midnight"
        }
    }

    /// Nil when it is free from the start.
    var requiredNode: SkillNodeID? {
        switch self {
        case .workshop: return nil
        case .sky, .meadow: return .freshPaint
        case .sunset, .midnight: return .fineFinishes
        }
    }
}

enum SawdustColor: String, CaseIterable, Equatable {
    case pine
    case cherry
    case mint
    case bubblegum

    var title: String {
        switch self {
        case .pine: return "Pine"
        case .cherry: return "Cherry"
        case .mint: return "Mint"
        case .bubblegum: return "Bubblegum"
        }
    }

    var requiredNode: SkillNodeID? { self == .pine ? nil : .fineFinishes }
}
