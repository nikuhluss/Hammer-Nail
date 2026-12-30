//
//  SkillTreeCatalog.swift
//  Hammer + Nail
//
//  The Blueprint tree, as data. Screens and formulas ask whether a node is owned;
//  nothing outside this file knows how nodes connect or where they sit.
//

import Foundation

enum SkillNodeID: String, CaseIterable, Equatable {
    case legacy
    // Ranked perks (ranks live in `GameState.blueprintPerkRanks`).
    case perfectStrike
    case offlineCrew
    case starterToolbox
    case luckyJobsite
    case crewDiscount
    // One-time unlocks
    case lastingShine
    case starterCrew
    case fullVan
    case bulkSupplier
}

enum SkillCategory: String, CaseIterable, Equatable {
    case root
    case swing
    case crew
    case golden
    case store
}

struct SkillPoint: Equatable {
    let x: Double
    let y: Double
}

struct SkillNodeDefinition: Equatable, Identifiable {
    let id: SkillNodeID
    let title: String
    let effect: String
    /// Blueprint price. Ranked nodes take their price from `Phase3Catalog` instead.
    let cost: Int
    let parentIDs: [SkillNodeID]
    /// Position on the canvas, in points from the root.
    let position: SkillPoint
    let category: SkillCategory
    /// Set for nodes that are bought one rank at a time.
    let perk: BlueprintPerkID?

    init(
        _ id: SkillNodeID,
        _ title: String,
        _ effect: String,
        cost: Int = 0,
        parents: [SkillNodeID] = [.legacy],
        at x: Double,
        _ y: Double,
        _ category: SkillCategory,
        perk: BlueprintPerkID? = nil
    ) {
        self.id = id
        self.title = title
        self.effect = effect
        self.cost = cost
        self.parentIDs = parents
        self.position = SkillPoint(x: x, y: y)
        self.category = category
        self.perk = perk
    }
}

enum SkillNodeStatus: Equatable {
    /// Owned, or at its highest rank.
    case purchased
    /// Every parent is owned and the player can pay for it.
    case available
    /// Every parent is owned but it costs too much right now.
    case tooExpensive
    /// A parent is still missing.
    case locked
}

enum SkillTreeCatalog {
    static let nodes: [SkillNodeDefinition] = [
        SkillNodeDefinition(
            .legacy, "Legacy",
            "Every Blueprint you ever earn adds +10% nails, spent or not.",
            parents: [], at: 0, 0, .root
        ),

        // Small enough to read at a glance: five perks around the root, four unlocks behind them.
        SkillNodeDefinition(
            .perfectStrike, "Strong Arm",
            "Your swings drive more nails.",
            at: 0, -160, .swing, perk: .perfectStrike
        ),
        SkillNodeDefinition(
            .offlineCrew, "Offline Crew",
            "The crew works longer and harder while you're away.",
            at: -150, -80, .crew, perk: .offlineCrew
        ),
        SkillNodeDefinition(
            .luckyJobsite, "Lucky Jobsite",
            "Golden Nails show up sooner, and Foreman Rush lasts longer.",
            at: 150, -80, .golden, perk: .luckyJobsite
        ),
        SkillNodeDefinition(
            .lastingShine, "Lasting Shine",
            "Golden Nails stay twice as long. Foreman Rush lasts 50% longer.",
            cost: 5, parents: [.luckyJobsite], at: 150, -240, .golden
        ),
        SkillNodeDefinition(
            .crewDiscount, "Crew Discount",
            "Helpers cost less.",
            at: -150, 80, .crew, perk: .crewDiscount
        ),
        SkillNodeDefinition(
            .bulkSupplier, "Bulk Supplier",
            "Upgrades cost 10% less.",
            cost: 5, parents: [.crewDiscount], at: -150, 240, .store
        ),
        SkillNodeDefinition(
            .starterToolbox, "Starter Toolbox",
            "Start every run with Builder Bucks.",
            at: 150, 80, .store, perk: .starterToolbox
        ),
        SkillNodeDefinition(
            .starterCrew, "Starter Crew",
            "Start every run with 5 Apprentices.",
            cost: 4, parents: [.starterToolbox], at: 150, 240, .store
        ),
        SkillNodeDefinition(
            .fullVan, "Full Van",
            "Also start with 3 Nail Guns and a Framing Crew.",
            cost: 10, parents: [.starterCrew], at: 0, 240, .store
        ),
    ]

    private static let byID = Dictionary(uniqueKeysWithValues: nodes.map { ($0.id, $0) })

    static func node(_ id: SkillNodeID) -> SkillNodeDefinition { byID[id]! }

    static func node(forPerk perk: BlueprintPerkID) -> SkillNodeDefinition {
        nodes.first { $0.perk == perk }!
    }

    static func children(of id: SkillNodeID) -> [SkillNodeDefinition] {
        nodes.filter { $0.parentIDs.contains(id) }
    }

    // MARK: - State queries

    static func isOwned(_ id: SkillNodeID, in state: GameState) -> Bool {
        if let perk = node(id).perk {
            return (state.blueprintPerkRanks[perk.rawValue] ?? 0) > 0
        }
        if id == .legacy { return ProgressionReveal.isVeteran(state) }
        return state.unlockedSkillNodeIDs.contains(id.rawValue)
    }

    static func rank(_ id: SkillNodeID, in state: GameState) -> (current: Int, max: Int) {
        guard let perk = node(id).perk else { return (isOwned(id, in: state) ? 1 : 0, 1) }
        return (state.blueprintPerkRanks[perk.rawValue] ?? 0, Phase3Catalog.blueprintPerk(id: perk).maxRank)
    }

    /// Price of the node, or of its next rank. Nil when there is nothing left to buy.
    static func nextCost(_ id: SkillNodeID, in state: GameState) -> Int? {
        if id == .legacy { return nil }
        guard let perk = node(id).perk else {
            return isOwned(id, in: state) ? nil : node(id).cost
        }
        return Phase3Catalog.perkRankCost(id: perk, nextRank: rank(id, in: state).current + 1)
    }

    static func parentsOwned(_ id: SkillNodeID, in state: GameState) -> Bool {
        node(id).parentIDs.allSatisfy { isOwned($0, in: state) }
    }

    static func status(_ id: SkillNodeID, in state: GameState) -> SkillNodeStatus {
        guard let cost = nextCost(id, in: state) else {
            return id == .legacy && !isOwned(id, in: state) ? .locked : .purchased
        }
        guard parentsOwned(id, in: state) else { return .locked }
        return state.blueprints >= cost ? .available : .tooExpensive
    }
}
