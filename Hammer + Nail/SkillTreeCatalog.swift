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
    // Tapping
    case powerSwings
    case deepPockets
    case secondWind
    // Golden Nails
    case lastingShine
    case nightShift
    // Head starts
    case starterCrew
    case fullVan
    // Crew
    case crossTraining
    case crossTrainingII
    // Upgrades
    case bulkSupplier
    case labelMaker
    case keptTool
    case keptToolII
    case keptToolIII
    // Special tab
    case shopDog
    case fetch
    case seasonCalendar
    case peakSeason
    case freshPaint
    case fineFinishes
}

enum SkillCategory: String, CaseIterable, Equatable {
    case root
    case swing
    case crew
    case golden
    case store
    case special
    case look

    var title: String {
        switch self {
        case .root: return "Legacy"
        case .swing: return "Swing"
        case .crew: return "Crew"
        case .golden: return "Golden Nails"
        case .store: return "Store"
        case .special: return "Special"
        case .look: return "Look"
        }
    }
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

        // Up: swinging
        SkillNodeDefinition(
            .perfectStrike, "Perfect Strikes",
            "Wider sweet spot and more bonus nails per rank.",
            at: 0, -150, .swing, perk: .perfectStrike
        ),
        SkillNodeDefinition(
            .powerSwings, "Power Swings",
            "Save up charges, even while away. Switch them on for ×5 swings.",
            cost: 3, parents: [.perfectStrike], at: 0, -300, .swing
        ),
        SkillNodeDefinition(
            .deepPockets, "Deep Pockets",
            "Hold up to 150 Power Swing charges.",
            cost: 6, parents: [.powerSwings], at: -90, -440, .swing
        ),
        SkillNodeDefinition(
            .secondWind, "Second Wind",
            "Power Swings hit ×10 instead of ×5.",
            cost: 10, parents: [.powerSwings], at: 90, -440, .swing
        ),

        // Upper right: Golden Nails
        SkillNodeDefinition(
            .luckyJobsite, "Lucky Jobsite",
            "Golden Nails appear sooner and Foreman Rush lasts longer per rank.",
            at: 160, -90, .golden, perk: .luckyJobsite
        ),
        SkillNodeDefinition(
            .lastingShine, "Lasting Shine",
            "Golden Nails stay twice as long. Foreman Rush lasts 50% longer.",
            cost: 5, parents: [.luckyJobsite], at: 310, -160, .golden
        ),
        SkillNodeDefinition(
            .nightShift, "Night Shift",
            "A switch: no Golden Nails, but helpers work 50% faster.",
            cost: 8, parents: [.lastingShine], at: 460, -220, .golden
        ),

        // Lower right: crew
        SkillNodeDefinition(
            .crewDiscount, "Crew Discount",
            "Helpers cost 5% less per rank.",
            at: 160, 90, .crew, perk: .crewDiscount
        ),
        SkillNodeDefinition(
            .crossTraining, "Cross-Training",
            "Each helper adds +0.5% to the helper types next to it.",
            cost: 8, parents: [.crewDiscount], at: 310, 70, .crew
        ),
        SkillNodeDefinition(
            .crossTrainingII, "Cross-Training II",
            "Cross-Training is twice as strong.",
            cost: 12, parents: [.crossTraining], at: 460, 50, .crew
        ),

        // Down: head starts and the store
        SkillNodeDefinition(
            .starterToolbox, "Starter Toolbox",
            "Begin each run with more Builder Bucks per rank.",
            at: 0, 150, .store, perk: .starterToolbox
        ),
        SkillNodeDefinition(
            .starterCrew, "Starter Crew",
            "Begin each run with 5 free Apprentices.",
            cost: 4, parents: [.starterToolbox], at: -110, 280, .store
        ),
        SkillNodeDefinition(
            .fullVan, "Full Van",
            "Also begin with 3 Nail Guns and a Framing Crew.",
            cost: 10, parents: [.starterCrew], at: -170, 420, .store
        ),
        SkillNodeDefinition(
            .bulkSupplier, "Bulk Supplier",
            "Everything in Upgrades costs 10% less.",
            cost: 5, parents: [.starterToolbox], at: 110, 280, .store
        ),
        SkillNodeDefinition(
            .labelMaker, "Label Maker",
            "Upgrade details show their tier and exact numbers.",
            cost: 2, parents: [.bulkSupplier], at: 260, 270, .store
        ),
        SkillNodeDefinition(
            .keptTool, "Kept Tool",
            "Pick one upgrade to keep after every renovation.",
            cost: 6, parents: [.bulkSupplier], at: 70, 420, .store
        ),
        SkillNodeDefinition(
            .keptToolII, "Kept Tool II",
            "Keep a second upgrade.",
            cost: 15, parents: [.keptTool], at: 180, 530, .store
        ),
        SkillNodeDefinition(
            .keptToolIII, "Kept Tool III",
            "Keep a third upgrade.",
            cost: 30, parents: [.keptToolII], at: 320, 580, .store
        ),

        // Left: offline, dog, seasons, paint
        SkillNodeDefinition(
            .offlineCrew, "Offline Crew",
            "Longer offline cap and stronger work while away per rank.",
            at: -160, -90, .crew, perk: .offlineCrew
        ),
        SkillNodeDefinition(
            .seasonCalendar, "Season Calendar",
            "Pick a season for each run. Every season has its own bonus.",
            cost: 6, parents: [.offlineCrew], at: -310, -160, .special
        ),
        SkillNodeDefinition(
            .peakSeason, "Peak Season",
            "Season bonuses are doubled.",
            cost: 12, parents: [.seasonCalendar], at: -460, -220, .special
        ),
        SkillNodeDefinition(
            .shopDog, "Shop Dog",
            "Adopt a dog. Train it with helpers to teach it tricks.",
            cost: 5, at: -160, 90, .special
        ),
        SkillNodeDefinition(
            .fetch, "Fetch!",
            "Once an hour, petting the dog brings you a Golden Nail.",
            cost: 8, parents: [.shopDog], at: -310, 60, .special
        ),
        SkillNodeDefinition(
            .freshPaint, "Fresh Paint",
            "Choose a wall colour for the Build screen.",
            cost: 2, parents: [.shopDog], at: -290, 190, .look
        ),
        SkillNodeDefinition(
            .fineFinishes, "Fine Finishes",
            "More wall colours, and coloured sawdust.",
            cost: 4, parents: [.freshPaint], at: -430, 240, .look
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
