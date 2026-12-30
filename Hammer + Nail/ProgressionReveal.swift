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
    case renovate
    case more

    var title: String {
        switch self {
        case .build: return "Build"
        case .store: return "Store"
        case .renovate: return "Renovate"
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

    static func isVeteran(_ state: GameState) -> Bool {
        state.renovationCount > 0 || state.totalBlueprintsEarned > 0 || state.blueprints > 0
    }

    static func goldenNailUnlocked(state: GameState) -> Bool {
        isVeteran(state)
            || state.lifetimeGoldenNailsCaught > 0
            || state.currentJobIndex >= goldenNailUnlockJobIndex
    }

    /// Shows every helper the player owns or can afford, plus the next one to aim for.
    static func visibleHelperCount(state: GameState) -> Int {
        let helpers = GameCatalog.helpers
        // Nails earned, not just nails in hand, so rows never vanish after a purchase.
        let budget = max(state.runNailsHammered, state.builderBucks)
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
        case .helper, .none: return .store(.crew)
        case .handle, .upgrade: return .store(.upgrades)
        case .blueprintPerk: return .blueprintTree
        case .renovation: return .renovation
        }
    }
}
