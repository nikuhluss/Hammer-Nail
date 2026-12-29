//
//  ProgressionReveal.swift
//  Hammer + Nail
//
//  Decides when each feature is worth showing. These rules only affect what is
//  displayed or when events start; purchases themselves are never locked.
//

import Foundation

enum YardTab: Equatable {
    case handles
    case helpers
    case perks
    case jobs
}

enum ProgressionReveal {
    /// Golden Nails start once the first three jobs have taught tapping and buying.
    static let goldenNailUnlockJobIndex = 3
    /// The first Morning Toolbox card waits until the player has finished a job.
    static let dailyBonusUnlockJobIndex = 1

    static func isVeteran(_ state: GameState) -> Bool {
        state.renovationCount > 0 || state.totalBlueprintsEarned > 0 || state.blueprints > 0
    }

    static func goldenNailUnlocked(state: GameState) -> Bool {
        isVeteran(state)
            || state.lifetimeGoldenNailsCaught > 0
            || state.currentJobIndex >= goldenNailUnlockJobIndex
    }

    static func showsDailyBonus(state: GameState) -> Bool {
        isVeteran(state)
            || state.dailyCheckInDayKey != nil
            || state.currentJobIndex >= dailyBonusUnlockJobIndex
    }

    /// Perks are paid for with Blueprints, so the tab appears with the first ones.
    static func showsPerksTab(state: GameState) -> Bool {
        isVeteran(state) || state.blueprintPerkRanks.values.contains { $0 > 0 }
    }

    /// Shows every helper the player owns or can afford, plus the next one to aim for.
    static func visibleHelperCount(state: GameState) -> Int {
        let helpers = GameCatalog.helpers
        if isVeteran(state) { return helpers.count }
        // Earnings from finished jobs keep rows from vanishing again after a purchase.
        let earned = GameCatalog.jobs.prefix(max(0, state.currentJobIndex)).reduce(0) { $0 + $1.builderBucksReward }
        let budget = max(earned, state.builderBucks)
        var reached = -1
        for (index, helper) in helpers.enumerated()
        where (state.helperCounts[helper.id] ?? 0) > 0 || budget >= helper.baseCost {
            reached = index
        }
        return min(helpers.count, max(1, reached + 2))
    }

    /// Synergies appear once the player has hired their first Nail Gun.
    static func showsSynergies(state: GameState) -> Bool {
        if isVeteran(state) || !state.unlockedSynergies.isEmpty { return true }
        return GameCatalog.helpers.dropFirst().contains { (state.helperCounts[$0.id] ?? 0) > 0 }
    }

    static func tab(for kind: NextGoalKind) -> YardTab {
        switch kind {
        case .handle, .none: return .handles
        case .helper, .synergy, .milestone: return .helpers
        case .blueprintPerk: return .perks
        case .renovation: return .jobs
        }
    }

    /// Extra line for the active job explaining stage payments.
    static func jobDetail(_ job: JobDefinition) -> String {
        let count = GameCatalog.stagePaymentCount(for: job)
        guard count > 0 else { return job.blurb }
        let amount = ConstructionTheme.formatBucks(GameCatalog.stagePaymentAmount(for: job))
        let noun = count == 1 ? "stage payment" : "stage payments"
        return "\(job.blurb) Includes \(count) \(noun) of \(amount) Builder Bucks as you build."
    }
}
