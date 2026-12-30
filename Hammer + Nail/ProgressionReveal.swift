//
//  ProgressionReveal.swift
//  Hammer + Nail
//
//  Decides when each feature is worth showing. These rules only affect what is
//  displayed or when events start; purchases themselves are never locked.
//

import Foundation

enum AppTab: Int, CaseIterable, Equatable {
    case build
    case store
    case special
    case stats
    case more

    var title: String {
        switch self {
        case .build: return "Build"
        case .store: return "Store"
        case .special: return "Special"
        case .stats: return "Stats"
        case .more: return "More"
        }
    }
}

enum StoreSection: Int, CaseIterable, Equatable {
    case crew
    case upgrades
    case supplies

    var title: String {
        switch self {
        case .crew: return "Crew"
        case .upgrades: return "Upgrades"
        case .supplies: return "Supplies"
        }
    }
}

/// Where a Next Goal cue takes the player.
enum GoalDestination: Equatable {
    case store(StoreSection)
    case blueprintTree
    case renovation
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

    /// Helper types still ahead of the player, shown as `???` rows.
    static let silhouetteCount = 2

    static func silhouetteHelpers(state: GameState) -> [HelperDefinition] {
        Array(GameCatalog.helpers.dropFirst(visibleHelperCount(state: state)).prefix(silhouetteCount))
    }

    static func destination(for kind: NextGoalKind) -> GoalDestination {
        switch kind {
        case .helper, .milestone, .none: return .store(.crew)
        case .handle, .synergy, .upgrade: return .store(.upgrades)
        case .blueprintPerk: return .blueprintTree
        case .renovation: return .renovation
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
