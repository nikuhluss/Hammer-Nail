//
//  GameModifiers.swift
//  Hammer + Nail
//
//  One place that turns the save into numbers. Production, swings, prices,
//  Golden Nails and offline time all read from here, so a new upgrade or
//  tree node only ever has to be wired up once.
//

import Foundation

struct GameModifiers: Equatable {
    struct Line: Equatable {
        let label: String
        let multiplier: Double
    }

    /// Named parts of the multiplier on all nails, for the Stats screen.
    private(set) var productionLines: [Line] = []
    /// Product of `productionLines`. Applies to swings and helpers.
    private(set) var production = 1.0
    private(set) var perHelper: [String: Double] = [:]
    /// Extra multiplier on swings only.
    private(set) var swing = 1.0
    /// Share of nails/sec added to each swing.
    private(set) var swingFromCrew = 0.0
    private(set) var helperCost = 1.0
    private(set) var upgradeCost = 1.0
    /// Multiplies Golden Nail wait times. Lucky Jobsite is applied by the event engine.
    private(set) var goldenInterval = 1.0
    private(set) var goldenWindow = 1.0
    private(set) var rushDuration = 1.0
    private(set) var offlineCap: TimeInterval = 0
    private(set) var offlineEfficiency = 1.0

    private mutating func multiplyProduction(_ label: String, by value: Double) {
        guard value != 1 else { return }
        productionLines.append(Line(label: label, multiplier: value))
        production *= value
    }

    static func resolve(_ state: GameState) -> GameModifiers {
        var m = GameModifiers()
        func owns(_ id: SkillNodeID) -> Bool { SkillTreeCatalog.isOwned(id, in: state) }
        func rank(_ id: BlueprintPerkID) -> Int { state.blueprintPerkRanks[id.rawValue] ?? 0 }

        m.multiplyProduction("Blueprints", by: GameCatalog.blueprintMultiplier(blueprints: state.totalBlueprintsEarned))
        if state.hasProHammer {
            m.multiplyProduction("Pro Hammer", by: GameCatalog.proProductionMultiplier)
        }

        // Regular upgrades
        var everything = 1.0
        var pride = 1.0
        let marks = Double(state.unlockedAchievementIDs.count)
        for id in state.ownedUpgradeIDs {
            guard let upgrade = UpgradeCatalog.upgrade(id: id) else { continue }
            switch upgrade.effect {
            case .helper(let helperID, let multiplier): m.perHelper[helperID, default: 1] *= multiplier
            case .swingFromCrew(let fraction): m.swingFromCrew += fraction
            case .everything(let multiplier): everything *= multiplier
            case .pride(let perMark): pride *= 1 + perMark * marks
            case .goldenInterval(let factor): m.goldenInterval *= factor
            case .rushDuration(let factor): m.rushDuration *= factor
            }
        }
        m.multiplyProduction("Upgrades", by: everything)
        m.multiplyProduction("Sawdust", by: pride)

        m.swing = Phase3Catalog.strongArmMultiplier(rank: rank(.perfectStrike))

        // Prices
        m.helperCost = Phase3Catalog.crewDiscountMultiplier(rank: rank(.crewDiscount))
        if owns(.bulkSupplier) { m.upgradeCost *= 0.9 }

        // Golden Nails
        if owns(.lastingShine) {
            m.goldenWindow = 2
            m.rushDuration *= 1.5
        }

        // Offline
        m.offlineCap = (state.hasProHammer ? GameCatalog.proOfflineCapSeconds : GameCatalog.offlineCapSeconds)
            + Phase3Catalog.offlineCapBonusSeconds(rank: rank(.offlineCrew))
        m.offlineEfficiency = Phase3Catalog.offlineEfficiency(rank: rank(.offlineCrew))
        return m
    }
}
