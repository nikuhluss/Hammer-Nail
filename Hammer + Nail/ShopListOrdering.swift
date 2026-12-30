//
//  ShopListOrdering.swift
//  Hammer + Nail
//
//  Within every Yard/Shop category: still-to-do (affordable first, then locked)
//  sits above completed/maxed/owned rows.
//

import Foundation

enum ShopRowPriority: Int, Comparable {
    /// Affordable / current / ready to act.
    case actionable = 0
    /// Visible but locked or can't afford yet.
    case upcoming = 1
    /// Owned, maxed, or finished — sinks to the bottom.
    case complete = 2

    static func < (lhs: ShopRowPriority, rhs: ShopRowPriority) -> Bool {
        lhs.rawValue < rhs.rawValue
    }
}

/// Pure index ordering for Yard lists — unit-tested without UIKit.
enum ShopListOrdering {
    static func sortedIndices(
        count: Int,
        priorityAt: (Int) -> ShopRowPriority
    ) -> [Int] {
        Array(0..<count).sorted { lhs, rhs in
            let pL = priorityAt(lhs)
            let pR = priorityAt(rhs)
            if pL != pR { return pL < pR }
            return lhs < rhs
        }
    }

    // MARK: - Handles

    static func handlePriority(row: Int, handleTier: Int, wallet: Int, cost: Int) -> ShopRowPriority {
        if row <= handleTier { return .complete }
        if row == handleTier + 1 {
            return wallet >= cost ? .actionable : .upcoming
        }
        return .upcoming
    }

    static func sortedHandleIndices(handleTier: Int, wallet: Int) -> [Int] {
        sortedIndices(count: GameCatalog.handles.count) { row in
            let cost = GameCatalog.handles[row].cost
            return handlePriority(row: row, handleTier: handleTier, wallet: wallet, cost: cost)
        }
    }

    /// Still-to-do handles only (next + locked). Owned grips collapse into an Owned row.
    static func activeHandleIndices(handleTier: Int, wallet: Int) -> [Int] {
        sortedHandleIndices(handleTier: handleTier, wallet: wallet).filter { row in
            handlePriority(row: row, handleTier: handleTier, wallet: wallet, cost: GameCatalog.handles[row].cost) != .complete
        }
    }

    static func ownedHandleIndices(handleTier: Int) -> [Int] {
        Array(0..<GameCatalog.handles.count).filter { $0 <= handleTier }
    }

    // MARK: - Helpers

    static func helperPriority(cost: Int, wallet: Int) -> ShopRowPriority {
        wallet >= cost ? .actionable : .upcoming
    }

    static func sortedHelperIndices(visibleCount: Int, wallet: Int, buyQuantity: HelperBuyQuantity, model: GameModel) -> [Int] {
        let count = min(visibleCount, GameCatalog.helpers.count)
        return sortedIndices(count: count) { row in
            let helper = GameCatalog.helpers[row]
            let quote = model.helperBulkQuote(id: helper.id, buyQuantity: buyQuantity)
            return helperPriority(cost: quote.totalCost, wallet: wallet)
        }
    }

    // MARK: - Synergies

    static func synergyPriority(unlocked: Bool, prerequisitesMet: Bool, canAfford: Bool) -> ShopRowPriority {
        if unlocked { return .complete }
        if prerequisitesMet && canAfford { return .actionable }
        return .upcoming
    }

    static func sortedSynergyIndices(model: GameModel) -> [Int] {
        let wallet = model.state.builderBucks
        return sortedIndices(count: Phase3Catalog.crewSynergies.count) { row in
            let synergy = Phase3Catalog.crewSynergies[row]
            let unlocked = model.hasSynergy(synergy.id)
            let prereqsMet = synergy.prerequisites.allSatisfy {
                (model.state.helperCounts[$0.helperID] ?? 0) >= $0.ownedRequired
            }
            return synergyPriority(
                unlocked: unlocked,
                prerequisitesMet: prereqsMet,
                canAfford: wallet >= synergy.cost
            )
        }
    }

    static func activeSynergyIndices(model: GameModel) -> [Int] {
        sortedSynergyIndices(model: model).filter { !model.hasSynergy(Phase3Catalog.crewSynergies[$0].id) }
    }

    static func ownedSynergyIndices(model: GameModel) -> [Int] {
        Array(0..<Phase3Catalog.crewSynergies.count).filter { model.hasSynergy(Phase3Catalog.crewSynergies[$0].id) }
    }

    // MARK: - Perks

    static func perkPriority(rank: Int, maxRank: Int, canAfford: Bool) -> ShopRowPriority {
        if rank >= maxRank { return .complete }
        return canAfford ? .actionable : .upcoming
    }

    static func sortedPerkIndices(model: GameModel) -> [Int] {
        let unspent = model.state.blueprints
        return sortedIndices(count: Phase3Catalog.blueprintPerks.count) { row in
            let perk = Phase3Catalog.blueprintPerks[row]
            let rank = model.blueprintPerkRank(perk.id)
            if rank >= perk.maxRank {
                return .complete
            }
            let cost = Phase3Catalog.perkRankCost(id: perk.id, nextRank: rank + 1) ?? Int.max
            return perkPriority(rank: rank, maxRank: perk.maxRank, canAfford: unspent >= cost)
        }
    }

    static func activePerkIndices(model: GameModel) -> [Int] {
        sortedPerkIndices(model: model).filter {
            model.blueprintPerkRank(Phase3Catalog.blueprintPerks[$0].id) < Phase3Catalog.blueprintPerks[$0].maxRank
        }
    }

    static func ownedPerkIndices(model: GameModel) -> [Int] {
        Array(0..<Phase3Catalog.blueprintPerks.count).filter {
            model.blueprintPerkRank(Phase3Catalog.blueprintPerks[$0].id) >= Phase3Catalog.blueprintPerks[$0].maxRank
        }
    }

    // MARK: - Jobs (main chapters only; Work Order / Renovation stay appended)

    static func jobPriority(row: Int, currentJobIndex: Int, allMainComplete: Bool) -> ShopRowPriority {
        if allMainComplete || row < currentJobIndex { return .complete }
        if row == currentJobIndex { return .actionable }
        if row == currentJobIndex + 1 { return .upcoming }
        return .upcoming
    }

    static func sortedJobIndices(currentJobIndex: Int, allMainComplete: Bool) -> [Int] {
        sortedIndices(count: GameCatalog.jobs.count) { row in
            jobPriority(row: row, currentJobIndex: currentJobIndex, allMainComplete: allMainComplete)
        }
    }

    static func activeJobIndices(currentJobIndex: Int, allMainComplete: Bool) -> [Int] {
        sortedJobIndices(currentJobIndex: currentJobIndex, allMainComplete: allMainComplete).filter {
            jobPriority(row: $0, currentJobIndex: currentJobIndex, allMainComplete: allMainComplete) != .complete
        }
    }

    static func ownedJobIndices(currentJobIndex: Int, allMainComplete: Bool) -> [Int] {
        Array(0..<GameCatalog.jobs.count).filter {
            jobPriority(row: $0, currentJobIndex: currentJobIndex, allMainComplete: allMainComplete) == .complete
        }
    }
}
