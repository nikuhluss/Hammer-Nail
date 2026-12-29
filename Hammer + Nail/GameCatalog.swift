//
//  GameCatalog.swift
//  Hammer + Nail
//
//  Static balance data for jobs, handle upgrades, helpers, work orders,
//  crew milestones, wood species, and Blueprint Renovation.
//

import Foundation

struct JobDefinition: Equatable, Identifiable {
    let id: String
    let name: String
    let nailsRequired: Int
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

/// How many helpers to buy in one tap from the Contractor Yard.
enum HelperBuyQuantity: Int, CaseIterable, Equatable {
    case one = 1
    case ten = 10
    case max = 0

    var title: String {
        switch self {
        case .one: return "×1"
        case .ten: return "×10"
        case .max: return "Max"
        }
    }
}

struct HelperBulkQuote: Equatable {
    let quantity: Int
    let totalCost: Int
    let affordable: Bool
}

struct CrewMilestone: Equatable {
    let ownedRequired: Int
    let multiplier: Double
    let label: String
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

    static let offlineCapSeconds: TimeInterval = 8 * 60 * 60
    static let proOfflineCapSeconds: TimeInterval = 16 * 60 * 60
    static let proProductionMultiplier: Double = 2.0

    /// Permanent production bonus per Blueprint from Renovation.
    static let blueprintBonusPerBlueprint: Double = 0.10

    /// First main-job index that unlocks Blueprint Renovation (must finish the final chapter).
    static var finalMainJobIndex: Int { jobs.count - 1 }

    /// Crew ownership thresholds that each grant a lasting 2× nails/sec for that helper.
    static let crewMilestones: [CrewMilestone] = [
        CrewMilestone(ownedRequired: 10, multiplier: 2.0, label: "10 owned → 2× nails/sec"),
        CrewMilestone(ownedRequired: 25, multiplier: 2.0, label: "25 owned → 2× nails/sec"),
        CrewMilestone(ownedRequired: 50, multiplier: 2.0, label: "50 owned → 2× nails/sec"),
    ]

    /// Tier 0 is the free starter grip; tiers 1...n are purchasable Journeyman handles.
    /// Click power scales ahead of early idle so taps dominate the opening minutes
    /// (Pecorella / Cookie Clicker: clicks first, idle takes over).
    static let handles: [HandleDefinition] = [
        HandleDefinition(id: "basic", name: "Basic Grip", nailsPerHit: 1, cost: 0, blurb: "A plain wooden handle. Gets the job started."),
        HandleDefinition(id: "worn", name: "Worn Grip", nailsPerHit: 2, cost: 15, blurb: "Sandpaper-rough and broken in just right."),
        HandleDefinition(id: "taped", name: "Taped Grip", nailsPerHit: 5, cost: 90, blurb: "Athletic tape for fewer slips on the swing."),
        HandleDefinition(id: "hickory", name: "Hickory Handle", nailsPerHit: 12, cost: 350, blurb: "Classic hardwood snap and rebound."),
        HandleDefinition(id: "fiberglass", name: "Fiberglass Shaft", nailsPerHit: 28, cost: 1_200, blurb: "Light, tough, and ready for all-day framing."),
        HandleDefinition(id: "shock", name: "Shock-Absorbing", nailsPerHit: 60, cost: 4_200, blurb: "Cushioned core so every hit lands clean."),
        HandleDefinition(id: "titanium", name: "Titanium Core", nailsPerHit: 130, cost: 15_000, blurb: "Jobsite legend. Drives nails like a nail gun."),
    ]

    /// Helper cost growth stays at 1.15 (AdCap Newspaper / Cookie Clicker band).
    /// Production bases are tuned so idle does not swamp taps in the first ~5 minutes,
    /// and first Blueprint Renovation lands near the 30–60 min prestige window.
    static let helpers: [HelperDefinition] = [
        HelperDefinition(id: "apprentice", name: "Apprentice", baseCost: 60, nailsPerSecond: 0.3, blurb: "Eager helper with a pouch full of nails."),
        HelperDefinition(id: "nailgun", name: "Nail Gun", baseCost: 280, nailsPerSecond: 1.2, blurb: "Pneumatic pop that keeps the board busy."),
        HelperDefinition(id: "framing", name: "Framing Crew", baseCost: 1_600, nailsPerSecond: 6.0, blurb: "Three carpenters, one rhythm."),
        HelperDefinition(id: "pneumatic", name: "Pneumatic Rig", baseCost: 8_500, nailsPerSecond: 28.0, blurb: "Compressor, hose, and serious throughput."),
        HelperDefinition(id: "crane", name: "Crane Crew", baseCost: 42_000, nailsPerSecond: 130.0, blurb: "Heavy lift team for the biggest builds."),
    ]

    /// Pacing polish (see `docs/pacing-analysis.md`):
    /// - Early jobs stay short so Worn Grip + Apprentice arrive within the first minute.
    /// - Mid/late nail requirements stretch so Cabin → first Renovation ≈ 40–50 min of
    ///   active+idle play (idle-math target: first prestige 30–60 min, worth it near ~2×).
    /// - Builder Bucks rewards keep the next handle/helper nearly affordable (avoid dead zones).
    static let jobs: [JobDefinition] = [
        JobDefinition(id: "picture", name: "Hang a Picture Frame", nailsRequired: 25, builderBucksReward: 30, blurb: "Level it twice, nail it once."),
        JobDefinition(id: "fence", name: "Fix a Fence Board", nailsRequired: 75, builderBucksReward: 65, blurb: "Replace the warped picket."),
        JobDefinition(id: "birdhouse", name: "Build a Birdhouse", nailsRequired: 240, builderBucksReward: 150, blurb: "Tiny roof, big pride."),
        JobDefinition(id: "porch", name: "Repair a Porch Step", nailsRequired: 700, builderBucksReward: 360, blurb: "Safe footing for the front stoop."),
        JobDefinition(id: "closet", name: "Frame a Closet", nailsRequired: 2_200, builderBucksReward: 950, blurb: "Studs, shelves, and square corners."),
        JobDefinition(id: "picnic", name: "Build a Picnic Table", nailsRequired: 6_500, builderBucksReward: 2_700, blurb: "Family dinners under the sky."),
        JobDefinition(id: "kitchen", name: "Renovate a Kitchen Wall", nailsRequired: 19_000, builderBucksReward: 8_000, blurb: "Open concept, closed gaps."),
        JobDefinition(id: "deck", name: "Raise a Deck", nailsRequired: 65_000, builderBucksReward: 25_000, blurb: "Joists, ledger, and weekend BBQs."),
        JobDefinition(id: "shed", name: "Build a Backyard Shed", nailsRequired: 210_000, builderBucksReward: 100_000, blurb: "The contractor crown jewel."),
        // Phase 2 late-game chapters
        JobDefinition(id: "treehouse", name: "Build a Treehouse", nailsRequired: 520_000, builderBucksReward: 280_000, blurb: "Platform, railing, and a rope ladder."),
        JobDefinition(id: "barn", name: "Raise a Timber Barn", nailsRequired: 1_300_000, builderBucksReward: 700_000, blurb: "Mortise, tenon, and a loft for hay."),
        JobDefinition(id: "tinyhouse", name: "Finish a Tiny House", nailsRequired: 3_200_000, builderBucksReward: 1_700_000, blurb: "Compact living, full contractor pride."),
        JobDefinition(id: "cabin", name: "Build a Mountain Cabin", nailsRequired: 8_000_000, builderBucksReward: 4_200_000, blurb: "Snow-ready framing at the timberline."),
    ]

    /// Index of the first Phase 2 chapter ("Build a Treehouse").
    static let firstPhase2JobIndex: Int = 9

    /// Base nails / reward for Work Order #1; each subsequent order scales by `workOrderGrowth`.
    /// Raised with the Cabin stretch so post-board Work Orders are not an instant second Renovation.
    static let workOrderBaseNails: Double = 150_000
    static let workOrderBaseReward: Double = 110_000
    static let workOrderGrowth: Double = 1.35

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
        switch buyQuantity {
        case .one:
            let cost = helperCost(id: id, owned: owned)
            let affordable = cost != Int.max && budget >= cost
            return HelperBulkQuote(quantity: 1, totalCost: cost, affordable: affordable)
        case .ten:
            let cost = helperBulkCost(id: id, owned: owned, quantity: 10)
            let affordable = cost != Int.max && budget >= cost
            return HelperBulkQuote(quantity: 10, totalCost: cost, affordable: affordable)
        case .max:
            let qty = maxAffordableHelpers(id: id, owned: owned, budget: budget)
            if qty > 0 {
                let cost = helperBulkCost(id: id, owned: owned, quantity: qty)
                return HelperBulkQuote(quantity: qty, totalCost: cost, affordable: true)
            }
            // Show the price of the next single hire so Max stays informative when broke.
            let next = helperCost(id: id, owned: owned)
            return HelperBulkQuote(quantity: 0, totalCost: next, affordable: false)
        }
    }

    // MARK: - Crew milestones

    /// Product of every unlocked 2× milestone for the given owned count.
    static func crewMilestoneMultiplier(owned: Int) -> Double {
        var multiplier = 1.0
        for milestone in crewMilestones where owned >= milestone.ownedRequired {
            multiplier *= milestone.multiplier
        }
        return multiplier
    }

    static func unlockedCrewMilestones(owned: Int) -> [CrewMilestone] {
        crewMilestones.filter { owned >= $0.ownedRequired }
    }

    static func nextCrewMilestone(owned: Int) -> CrewMilestone? {
        crewMilestones.first { owned < $0.ownedRequired }
    }

    // MARK: - Work Orders

    /// 1-based Work Order number when `jobIndex` is past the main board; otherwise nil.
    static func workOrderNumber(forJobIndex jobIndex: Int) -> Int? {
        guard jobIndex >= jobs.count else { return nil }
        return jobIndex - jobs.count + 1
    }

    static func workOrder(number: Int) -> JobDefinition {
        let n = max(1, number)
        let nails = max(1, Int((workOrderBaseNails * pow(workOrderGrowth, Double(n - 1))).rounded()))
        let reward = max(1, Int((workOrderBaseReward * pow(workOrderGrowth, Double(n - 1))).rounded()))
        return JobDefinition(
            id: "workorder-\(n)",
            name: "Work Order #\(n)",
            nailsRequired: nails,
            builderBucksReward: reward,
            blurb: "Repeatable contractor call — keep earning Builder Bucks."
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

    /// Blueprints earned if the player renovates now. Requires finishing the final main chapter.
    static func blueprintsEarnedForRenovation(
        currentJobIndex: Int,
        runNailsHammered: Int
    ) -> Int {
        // Must have finished Mountain Cabin (currentJobIndex past the last main job).
        guard currentJobIndex >= jobs.count else { return 0 }

        let mainJobsCompleted = jobs.count
        let workOrdersCompleted = max(0, currentJobIndex - jobs.count)
        let nailTier = Int(floor(sqrt(Double(max(0, runNailsHammered)) / 100_000.0)))
        let fromJobs = mainJobsCompleted / 2 // 6 from finishing all 13 chapters
        let fromOrders = workOrdersCompleted
        return max(1, fromJobs + fromOrders + nailTier)
    }

    static func renovationPreview(
        currentJobIndex: Int,
        runNailsHammered: Int,
        currentBlueprints: Int,
        totalBlueprintsEarned: Int? = nil
    ) -> BlueprintRenovationPreview? {
        let earned = blueprintsEarnedForRenovation(
            currentJobIndex: currentJobIndex,
            runNailsHammered: runNailsHammered
        )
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
