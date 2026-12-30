//
//  GameCatalog.swift
//  Hammer + Nail
//
//  Static balance data for jobs, handles, helpers, work orders,
//  wood species, and Blueprint Renovation.
//

import Foundation

struct JobDefinition: Equatable, Identifiable {
    let id: String
    let name: String
    let nailsRequired: Int
    /// Tip for finishing. Every nail already pays 1 Builder Buck on its own.
    let builderBucksReward: Int
    let blurb: String
}

struct HandleDefinition: Equatable, Identifiable {
    let id: String
    let name: String
    let nailsPerHit: Int
    let cost: Int
    let blurb: String
}

struct HelperDefinition: Equatable, Identifiable {
    let id: String
    let name: String
    let baseCost: Int
    let nailsPerSecond: Double
    let blurb: String
}

/// How many helpers to buy in one tap from the Store.
enum HelperBuyQuantity: Int, CaseIterable, Equatable {
    case one = 1
    case ten = 10
    case hundred = 100
    case max = 0

    var title: String {
        switch self {
        case .one: return "×1"
        case .ten: return "×10"
        case .hundred: return "×100"
        case .max: return "Max"
        }
    }
}

struct HelperBulkQuote: Equatable {
    let quantity: Int
    let totalCost: Int
    let affordable: Bool
}

enum WoodSpecies: String, CaseIterable, Equatable, Codable {
    case maple
    case pine
    case oak
    case walnut
    case cherry

    var displayName: String {
        switch self {
        case .maple: return "Maple"
        case .pine: return "Pine"
        case .oak: return "Oak"
        case .walnut: return "Walnut"
        case .cherry: return "Cherry"
        }
    }
}

struct BlueprintRenovationPreview: Equatable {
    let blueprintsToEarn: Int
    let currentBlueprints: Int
    let resultingBlueprints: Int
    let currentMultiplier: Double
    let resultingMultiplier: Double
}

enum GameCatalog {
    /// Cookie Clicker-style cost growth per helper owned.
    static let helperCostGrowth: Double = 1.15
    static let helperCostCeiling: Double = 1e17

    static let offlineCapSeconds: TimeInterval = 8 * 60 * 60
    static let proOfflineCapSeconds: TimeInterval = 16 * 60 * 60
    static let proProductionMultiplier: Double = 2.0

    /// Permanent production bonus per Blueprint from Renovation.
    static let blueprintBonusPerBlueprint: Double = 0.10

    /// Tier 0 is the free starter grip. The rest are bought in order and reset with a renovation.
    static let handles: [HandleDefinition] = [
        HandleDefinition(id: "basic", name: "Basic Grip", nailsPerHit: 1, cost: 0, blurb: "A plain wooden handle. Gets the job started."),
        HandleDefinition(id: "worn", name: "Worn Grip", nailsPerHit: 2, cost: 60, blurb: "Sandpaper-rough and broken in just right."),
        HandleDefinition(id: "taped", name: "Taped Grip", nailsPerHit: 4, cost: 400, blurb: "Athletic tape for fewer slips on the swing."),
        HandleDefinition(id: "hickory", name: "Hickory Handle", nailsPerHit: 8, cost: 3_000, blurb: "Classic hardwood snap and rebound."),
        HandleDefinition(id: "fiberglass", name: "Fiberglass Shaft", nailsPerHit: 16, cost: 25_000, blurb: "Light, tough, and ready for all-day framing."),
        HandleDefinition(id: "shock", name: "Shock-Absorbing", nailsPerHit: 35, cost: 200_000, blurb: "Cushioned core so every hit lands clean."),
        HandleDefinition(id: "titanium", name: "Titanium Core", nailsPerHit: 100, cost: 2_000_000, blurb: "Jobsite legend. Drives nails like a nail gun."),
    ]

    /// Each helper costs roughly ten times the one before it and works several times harder.
    static let helpers: [HelperDefinition] = [
        HelperDefinition(id: "apprentice", name: "Apprentice", baseCost: 15, nailsPerSecond: 0.3, blurb: "Eager helper with a pouch full of nails."),
        HelperDefinition(id: "nailgun", name: "Nail Gun", baseCost: 100, nailsPerSecond: 1.5, blurb: "Pneumatic pop that keeps the board busy."),
        HelperDefinition(id: "framing", name: "Framing Crew", baseCost: 1_100, nailsPerSecond: 8.0, blurb: "Three carpenters, one rhythm."),
        HelperDefinition(id: "pneumatic", name: "Pneumatic Rig", baseCost: 12_000, nailsPerSecond: 45.0, blurb: "Compressor, hose, and serious throughput."),
        HelperDefinition(id: "crane", name: "Crane Crew", baseCost: 130_000, nailsPerSecond: 250.0, blurb: "Heavy lift team for the biggest builds."),
        HelperDefinition(id: "sawmill", name: "Sawmill", baseCost: 1_400_000, nailsPerSecond: 1_400.0, blurb: "Logs in, lumber out, sawdust everywhere."),
        HelperDefinition(id: "prefab", name: "Prefab Factory", baseCost: 18_000_000, nailsPerSecond: 9_000.0, blurb: "Whole walls roll off the line."),
        HelperDefinition(id: "robots", name: "Robot Line", baseCost: 250_000_000, nailsPerSecond: 65_000.0, blurb: "They never stop. They never blink."),
    ]

    /// Jobs are the scenery: they pace the story and pay a tip, but never gate anything.
    /// Lengths are fitted with PacingSimulationTests. See docs/pacing-analysis.md.
    static let jobs: [JobDefinition] = [
        JobDefinition(id: "picture", name: "Hang a Picture Frame", nailsRequired: 40, builderBucksReward: 10, blurb: "Level it twice, nail it once."),
        JobDefinition(id: "fence", name: "Fix a Fence Board", nailsRequired: 150, builderBucksReward: 25, blurb: "Replace the warped picket."),
        JobDefinition(id: "birdhouse", name: "Build a Birdhouse", nailsRequired: 500, builderBucksReward: 75, blurb: "Tiny roof, big pride."),
        JobDefinition(id: "porch", name: "Repair a Porch Step", nailsRequired: 1_500, builderBucksReward: 200, blurb: "Safe footing for the front stoop."),
        JobDefinition(id: "closet", name: "Frame a Closet", nailsRequired: 5_000, builderBucksReward: 600, blurb: "Studs, shelves, and square corners."),
        JobDefinition(id: "picnic", name: "Build a Picnic Table", nailsRequired: 15_000, builderBucksReward: 1_500, blurb: "Family dinners under the sky."),
        JobDefinition(id: "kitchen", name: "Renovate a Kitchen Wall", nailsRequired: 50_000, builderBucksReward: 5_000, blurb: "Open concept, closed gaps."),
        JobDefinition(id: "deck", name: "Raise a Deck", nailsRequired: 200_000, builderBucksReward: 20_000, blurb: "Joists, ledger, and weekend BBQs."),
        JobDefinition(id: "shed", name: "Build a Backyard Shed", nailsRequired: 750_000, builderBucksReward: 75_000, blurb: "The contractor crown jewel."),
        JobDefinition(id: "treehouse", name: "Build a Treehouse", nailsRequired: 2_500_000, builderBucksReward: 250_000, blurb: "Platform, railing, and a rope ladder."),
        JobDefinition(id: "barn", name: "Raise a Timber Barn", nailsRequired: 8_000_000, builderBucksReward: 800_000, blurb: "Mortise, tenon, and a loft for hay."),
        JobDefinition(id: "tinyhouse", name: "Finish a Tiny House", nailsRequired: 25_000_000, builderBucksReward: 2_500_000, blurb: "Compact living, full contractor pride."),
        JobDefinition(id: "cabin", name: "Build a Mountain Cabin", nailsRequired: 75_000_000, builderBucksReward: 7_500_000, blurb: "Snow-ready framing at the timberline."),
    ]

    /// Index of the first Phase 2 chapter ("Build a Treehouse").
    static let firstPhase2JobIndex: Int = 9

    /// Base nails / reward for Work Order #1; each subsequent order scales by `workOrderGrowth`.
    static let workOrderBaseNails: Double = 100_000_000
    static let workOrderBaseReward: Double = 10_000_000
    static let workOrderGrowth: Double = 1.5
    /// Keeps very deep Work Orders (possible on older saves) inside `Int`.
    static let workOrderValueCap: Double = 1e15

    /// 2 s per listed Builder Buck: about 17 minutes for the small crate, 5½ hours for the mega.
    static let crateSecondsPerBuck = 2.0

    /// Builder Bucks granted by each consumable Supply Crate product ID.
    static let crateBuilderBucks: [String: Int] = [
        ProductIDs.crateSmall: 500,
        ProductIDs.crateMedium: 1_500,
        ProductIDs.crateLarge: 4_000,
        ProductIDs.crateMega: 10_000,
    ]

    static func handle(at tier: Int) -> HandleDefinition {
        let clamped = max(0, min(tier, handles.count - 1))
        return handles[clamped]
    }

    static func job(at index: Int) -> JobDefinition? {
        guard index >= 0, index < jobs.count else { return nil }
        return jobs[index]
    }

    static func helper(id: String) -> HelperDefinition? {
        helpers.first { $0.id == id }
    }

    static func helperCost(id: String, owned: Int) -> Int {
        guard let helper = helper(id: id) else { return Int.max }
        let scaled = Double(helper.baseCost) * pow(helperCostGrowth, Double(max(0, owned)))
        // Prices past this point are out of reach anyway, and would overflow Int.
        guard scaled < helperCostCeiling else { return Int.max }
        return max(helper.baseCost, Int(scaled.rounded()))
    }

    // MARK: - Bulk helper purchases (geometric series)

    /// Exact total cost to buy `quantity` helpers starting from `owned` copies.
    /// Sum of base * r^owned * (r^n - 1) / (r - 1), rounded per-tier then summed for stability.
    static func helperBulkCost(id: String, owned: Int, quantity: Int) -> Int {
        guard quantity > 0, helper(id: id) != nil else { return 0 }
        var total = 0
        for offset in 0..<quantity {
            let step = helperCost(id: id, owned: owned + offset)
            if step == Int.max { return Int.max }
            let next = total.addingReportingOverflow(step)
            if next.overflow { return Int.max }
            total = next.partialValue
        }
        return total
    }

    /// Largest quantity affordable with `budget` starting from `owned` (caps at `limit` for Max).
    static func maxAffordableHelpers(id: String, owned: Int, budget: Int, limit: Int = 10_000) -> Int {
        guard budget > 0, helper(id: id) != nil else { return 0 }
        var count = 0
        var spent = 0
        while count < limit {
            let step = helperCost(id: id, owned: owned + count)
            if step == Int.max { break }
            let next = spent.addingReportingOverflow(step)
            if next.overflow || next.partialValue > budget { break }
            spent = next.partialValue
            count += 1
        }
        return count
    }

    static func helperBulkQuote(
        id: String,
        owned: Int,
        budget: Int,
        buyQuantity: HelperBuyQuantity
    ) -> HelperBulkQuote {
        if buyQuantity == .max {
            let quantity = maxAffordableHelpers(id: id, owned: owned, budget: budget)
            guard quantity > 0 else {
                // Show the price of the next single hire so Max stays informative when broke.
                return HelperBulkQuote(quantity: 0, totalCost: helperCost(id: id, owned: owned), affordable: false)
            }
            let cost = helperBulkCost(id: id, owned: owned, quantity: quantity)
            return HelperBulkQuote(quantity: quantity, totalCost: cost, affordable: true)
        }
        let quantity = buyQuantity.rawValue
        let cost = helperBulkCost(id: id, owned: owned, quantity: quantity)
        return HelperBulkQuote(quantity: quantity, totalCost: cost, affordable: cost != Int.max && budget >= cost)
    }

    // MARK: - Work Orders

    /// 1-based Work Order number when `jobIndex` is past the main board; otherwise nil.
    static func workOrderNumber(forJobIndex jobIndex: Int) -> Int? {
        guard jobIndex >= jobs.count else { return nil }
        return jobIndex - jobs.count + 1
    }

    static func workOrder(number: Int) -> JobDefinition {
        let n = max(1, number)
        let scale = pow(workOrderGrowth, Double(n - 1))
        let nails = max(1, Int(min(workOrderValueCap, (workOrderBaseNails * scale).rounded())))
        let reward = max(1, Int(min(workOrderValueCap, (workOrderBaseReward * scale).rounded())))
        return JobDefinition(
            id: "workorder-\(n)",
            name: "Work Order #\(n)",
            nailsRequired: nails,
            builderBucksReward: reward,
            blurb: "The phone keeps ringing."
        )
    }

    /// Active chapter for any job index: main board job or scaling Work Order.
    static func activeJob(at index: Int) -> JobDefinition? {
        if let main = job(at: index) { return main }
        guard let number = workOrderNumber(forJobIndex: index) else { return nil }
        return workOrder(number: number)
    }

    // MARK: - Wood species

    /// Maps the active chapter (main job or work order) to a board wood species.
    static func woodSpecies(forJobIndex index: Int) -> WoodSpecies {
        let speciesOrder = WoodSpecies.allCases
        if index < 0 {
            return .maple
        }
        if index < jobs.count {
            // Pace species across chapters: pairs of jobs share a species, then cycle.
            return speciesOrder[(index / 2) % speciesOrder.count]
        }
        let workNumber = (workOrderNumber(forJobIndex: index) ?? 1) - 1
        return speciesOrder[workNumber % speciesOrder.count]
    }

    // MARK: - Blueprint Renovation

    static func blueprintMultiplier(blueprints: Int) -> Double {
        1.0 + blueprintBonusPerBlueprint * Double(max(0, blueprints))
    }

    /// The first Blueprint takes this many nails in one run. N Blueprints take N⁴ times as many,
    /// so every renovation asks for a longer run than the one before.
    static let blueprintNailDivisor: Double = 100_000

    /// Blueprints for renovating now. Only this run's nails count.
    static func blueprintsEarned(runNails: Int) -> Int {
        var count = Int(pow(Double(max(0, runNails)) / blueprintNailDivisor, 0.25))
        // Roots of exact powers can land a hair low.
        if self.runNails(forBlueprints: count + 1) <= runNails { count += 1 }
        return count
    }

    /// Nails this run needs before it is worth `blueprints`.
    static func runNails(forBlueprints blueprints: Int) -> Int {
        Int(pow(Double(blueprints), 4) * blueprintNailDivisor)
    }

    static func renovationPreview(
        runNailsHammered: Int,
        currentBlueprints: Int,
        totalBlueprintsEarned: Int? = nil
    ) -> BlueprintRenovationPreview? {
        let earned = blueprintsEarned(runNails: runNailsHammered)
        guard earned > 0 else { return nil }
        let unspentAfter = currentBlueprints + earned
        // Prestige multiplier is keyed off lifetime Blueprints earned (spending perks never reduces it).
        let lifetime = max(totalBlueprintsEarned ?? currentBlueprints, currentBlueprints)
        let lifetimeAfter = lifetime + earned
        return BlueprintRenovationPreview(
            blueprintsToEarn: earned,
            currentBlueprints: currentBlueprints,
            resultingBlueprints: unspentAfter,
            currentMultiplier: blueprintMultiplier(blueprints: lifetime),
            resultingMultiplier: blueprintMultiplier(blueprints: lifetimeAfter)
        )
    }
}
