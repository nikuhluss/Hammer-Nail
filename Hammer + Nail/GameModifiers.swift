//
//  GameModifiers.swift
//  Hammer + Nail
//
//  One place that turns the save into numbers. Production, swings, prices,
//  Golden Nails and offline time all read from here, so a new upgrade or
//  house gift only ever has to be wired up once.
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
    /// Share of nails/sec added to each swing.
    private(set) var swingFromCrew = 0.0
    /// Multiplies Golden Nail wait times.
    private(set) var goldenInterval = 1.0
    private(set) var rushDuration = 1.0
    private(set) var offlineCap: TimeInterval = 0

    private mutating func multiplyProduction(_ label: String, by value: Double) {
        guard value != 1 else { return }
        productionLines.append(Line(label: label, multiplier: value))
        production *= value
    }

    static func resolve(_ state: GameState) -> GameModifiers {
        var m = GameModifiers()
        m.multiplyProduction("Houses", by: Double(HouseCatalog.nailsCount(built: state.housesBuilt)))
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

        m.offlineCap = state.hasProHammer ? GameCatalog.proOfflineCapSeconds : GameCatalog.offlineCapSeconds
        return m
    }
}
