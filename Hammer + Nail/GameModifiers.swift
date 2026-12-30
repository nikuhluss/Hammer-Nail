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
    /// Extra multiplier on helpers only.
    private(set) var crew = 1.0
    private(set) var perHelper: [String: Double] = [:]
    /// Extra multiplier on swings only.
    private(set) var swing = 1.0
    /// Share of nails/sec added to each swing.
    private(set) var swingFromCrew = 0.0
    private(set) var helperCost = 1.0
    private(set) var upgradeCost = 1.0
    private(set) var jobPay = 1.0
    /// Multiplies Golden Nail wait times. Lucky Jobsite is applied by the event engine.
    private(set) var goldenInterval = 1.0
    private(set) var goldenWindow = 1.0
    private(set) var rushDuration = 1.0
    private(set) var goldenNailsPaused = false
    private(set) var offlineCap: TimeInterval = 0
    private(set) var offlineEfficiency = 1.0
    private(set) var powerChargeRate = 1.0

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
            case .swing(let multiplier): m.swing *= multiplier
            case .swingFromCrew(let fraction): m.swingFromCrew += fraction
            case .everything(let multiplier): everything *= multiplier
            case .pride(let perMark): pride *= 1 + perMark * marks
            case .goldenInterval(let factor): m.goldenInterval *= factor
            case .rushDuration(let factor): m.rushDuration *= factor
            }
        }
        m.multiplyProduction("Upgrades", by: everything)
        m.multiplyProduction("Proud crew", by: pride)

        // Crew synergies
        func owned(_ id: String) -> Double { Double(state.helperCounts[id] ?? 0) }
        func hasSynergy(_ id: CrewSynergyID) -> Bool { state.unlockedSynergies.contains(id.rawValue) }
        if hasSynergy(.apprenticeFraming) {
            m.perHelper["framing", default: 1] *= 1 + owned("apprentice") * Phase3Catalog.apprenticeFramingBonusPerApprentice
        }
        if hasSynergy(.pneumaticCrane) {
            m.perHelper["crane", default: 1] *= 1 + owned("pneumatic") * Phase3Catalog.pneumaticCraneBonusPerRig
        }
        if hasSynergy(.nailgunTapAssist) {
            m.swingFromCrew += Phase3Catalog.nailgunTapIdleFraction
        }
        if owns(.crossTraining) {
            let perNeighbour = owns(.crossTrainingII) ? 0.01 : 0.005
            let ids = GameCatalog.helpers.map(\.id)
            for (index, id) in ids.enumerated() {
                let below = index > 0 ? owned(ids[index - 1]) : 0
                let above = index + 1 < ids.count ? owned(ids[index + 1]) : 0
                m.perHelper[id, default: 1] *= 1 + (below + above) * perNeighbour
            }
        }

        // Prices
        m.helperCost = Phase3Catalog.crewDiscountMultiplier(rank: rank(.crewDiscount))
        if owns(.bulkSupplier) { m.upgradeCost *= 0.9 }

        // Golden Nails
        if owns(.lastingShine) {
            m.goldenWindow = 2
            m.rushDuration *= 1.5
        }
        if owns(.nightShift), state.nightShiftOn {
            m.goldenNailsPaused = true
            m.crew *= NightShift.helperMultiplier
        }

        // Offline
        m.offlineCap = (state.hasProHammer ? GameCatalog.proOfflineCapSeconds : GameCatalog.offlineCapSeconds)
            + Phase3Catalog.offlineCapBonusSeconds(rank: rank(.offlineCrew))
        m.offlineEfficiency = Phase3Catalog.offlineEfficiency(rank: rank(.offlineCrew))

        // Shop Dog
        if owns(.shopDog), state.dogLevel > 0 {
            m.multiplyProduction(ShopDog.name, by: 1 + Double(state.dogLevel) * ShopDog.bonusPerLevel)
            switch state.dogTrick {
            case .heel: m.crew *= 1.1
            case .sniff: m.goldenInterval *= 0.85
            case .guardDuty: m.offlineEfficiency *= 1.25
            case .dig: m.jobPay *= 1.1
            case .zoomies: m.powerChargeRate *= 2
            case nil: break
            }
        }

        // Season
        if owns(.seasonCalendar), let season = state.activeSeason {
            let bonus = season.bonus * (owns(.peakSeason) ? 2 : 1)
            switch season {
            case .spring: m.helperCost *= 1 - bonus
            case .summer: m.crew *= 1 + bonus
            case .autumn: m.jobPay *= 1 + bonus
            case .winter: m.goldenInterval *= 1 - bonus
            }
        }
        return m
    }
}
