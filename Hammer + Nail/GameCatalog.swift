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
    static let helperCostCeiling: Double = 1e17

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
    static let handles: [HandleDefinition] = [
        HandleDefinition(id: "basic", name: "Basic Grip", nailsPerHit: 1, cost: 0, blurb: "A plain wooden handle. Gets the job started."),
        HandleDefinition(id: "worn", name: "Worn Grip", nailsPerHit: 2, cost: 15, blurb: "Sandpaper-rough and broken in just right."),
        HandleDefinition(id: "taped", name: "Taped Grip", nailsPerHit: 4, cost: 75, blurb: "Athletic tape for fewer slips on the swing."),
        HandleDefinition(id: "hickory", name: "Hickory Handle", nailsPerHit: 8, cost: 250, blurb: "Classic hardwood snap and rebound."),
        HandleDefinition(id: "fiberglass", name: "Fiberglass Shaft", nailsPerHit: 16, cost: 800, blurb: "Light, tough, and ready for all-day framing."),
        HandleDefinition(id: "shock", name: "Shock-Absorbing", nailsPerHit: 35, cost: 2_500, blurb: "Cushioned core so every hit lands clean."),
        HandleDefinition(id: "titanium", name: "Titanium Core", nailsPerHit: 100, cost: 10_000, blurb: "Jobsite legend. Drives nails like a nail gun."),
    ]

    static let helpers: [HelperDefinition] = [
        HelperDefinition(id: "apprentice", name: "Apprentice", baseCost: 40, nailsPerSecond: 1.0, blurb: "Eager helper with a pouch full of nails."),
        HelperDefinition(id: "nailgun", name: "Nail Gun", baseCost: 200, nailsPerSecond: 3.5, blurb: "Pneumatic pop that keeps the board busy."),
        HelperDefinition(id: "framing", name: "Framing Crew", baseCost: 1_000, nailsPerSecond: 15.0, blurb: "Three carpenters, one rhythm."),
        HelperDefinition(id: "pneumatic", name: "Pneumatic Rig", baseCost: 5_000, nailsPerSecond: 75.0, blurb: "Compressor, hose, and serious throughput."),
        HelperDefinition(id: "crane", name: "Crane Crew", baseCost: 22_000, nailsPerSecond: 300.0, blurb: "Heavy lift team for the biggest builds."),
        HelperDefinition(id: "sawmill", name: "Sawmill", baseCost: 90_000, nailsPerSecond: 1_500.0, blurb: "Logs in, lumber out, sawdust everywhere."),
        HelperDefinition(id: "prefab", name: "Prefab Factory", baseCost: 600_000, nailsPerSecond: 9_000.0, blurb: "Whole walls roll off the line."),
        HelperDefinition(id: "robots", name: "Robot Line", baseCost: 5_000_000, nailsPerSecond: 65_000.0, blurb: "They never stop. They never blink."),
    ]

    /// Job lengths are fitted with PacingSimulationTests so each chapter takes a little
    /// longer than the one before and the first renovation lands near 40 minutes.
    /// See docs/pacing-analysis.md.
    static let jobs: [JobDefinition] = [
        JobDefinition(id: "picture", name: "Hang a Picture Frame", nailsRequired: 35, builderBucksReward: 30, blurb: "Level it twice, nail it once."),
        JobDefinition(id: "fence", name: "Fix a Fence Board", nailsRequired: 100, builderBucksReward: 60, blurb: "Replace the warped picket."),
        JobDefinition(id: "birdhouse", name: "Build a Birdhouse", nailsRequired: 300, builderBucksReward: 110, blurb: "Tiny roof, big pride."),
        JobDefinition(id: "porch", name: "Repair a Porch Step", nailsRequired: 600, builderBucksReward: 250, blurb: "Safe footing for the front stoop."),
        JobDefinition(id: "closet", name: "Frame a Closet", nailsRequired: 1_600, builderBucksReward: 600, blurb: "Studs, shelves, and square corners."),
        JobDefinition(id: "picnic", name: "Build a Picnic Table", nailsRequired: 4_500, builderBucksReward: 1_600, blurb: "Family dinners under the sky."),
        JobDefinition(id: "kitchen", name: "Renovate a Kitchen Wall", nailsRequired: 17_000, builderBucksReward: 4_500, blurb: "Open concept, closed gaps."),
        JobDefinition(id: "deck", name: "Raise a Deck", nailsRequired: 65_000, builderBucksReward: 15_000, blurb: "Joists, ledger, and weekend BBQs."),
        JobDefinition(id: "shed", name: "Build a Backyard Shed", nailsRequired: 320_000, builderBucksReward: 60_000, blurb: "The contractor crown jewel."),
        // Phase 2 late-game chapters
        JobDefinition(id: "treehouse", name: "Build a Treehouse", nailsRequired: 1_100_000, builderBucksReward: 175_000, blurb: "Platform, railing, and a rope ladder."),
        JobDefinition(id: "barn", name: "Raise a Timber Barn", nailsRequired: 4_000_000, builderBucksReward: 420_000, blurb: "Mortise, tenon, and a loft for hay."),
        JobDefinition(id: "tinyhouse", name: "Finish a Tiny House", nailsRequired: 15_000_000, builderBucksReward: 1_000_000, blurb: "Compact living, full contractor pride."),
        JobDefinition(id: "cabin", name: "Build a Mountain Cabin", nailsRequired: 34_000_000, builderBucksReward: 2_500_000, blurb: "Snow-ready framing at the timberline."),
    ]

    /// Index of the first Phase 2 chapter ("Build a Treehouse").
    static let firstPhase2JobIndex: Int = 9

    /// Base nails / reward for Work Order #1; each subsequent order scales by `workOrderGrowth`.
    static let workOrderBaseNails: Double = 15_000_000
    static let workOrderBaseReward: Double = 900_000
    static let workOrderGrowth: Double = 1.2
    /// Keeps very deep Work Orders (possible on older saves) inside `Int`.
    static let workOrderValueCap: Double = 1e15

    // MARK: - Stage payments

    /// Number of payments a job makes before completion, keyed by job ID.
    /// Longer jobs pay in more stages so there is always something to buy within a minute or two.
    static let jobStagePayments: [String: Int] = [
        "closet": 2,
        "picnic": 3,
        "kitchen": 4,
        "deck": 5,
        "shed": 6,
        "treehouse": 6,
        "barn": 7,
        "tinyhouse": 7,
        "cabin": 9,
    ]
    static let workOrderStagePayments: Int = 4
    /// Percent of a job's reward paid across its stages. The rest arrives on completion.
    static let stagePaymentPercent: Int = 70

    static func stagePaymentCount(for job: JobDefinition) -> Int {
        job.id.hasPrefix("workorder-") ? workOrderStagePayments : (jobStagePayments[job.id] ?? 0)
    }

    static func stagePaymentAmount(for job: JobDefinition) -> Int {
        let count = stagePaymentCount(for: job)
        guard count > 0 else { return 0 }
        return (job.builderBucksReward * stagePaymentPercent / 100) / count
    }

    /// Builder Bucks already paid in stages once `progress` nails are in the job.
    /// Derived from progress alone, so saves need no extra field.
    static func stagePaymentsEarned(for job: JobDefinition, progress: Int) -> Int {
        let count = stagePaymentCount(for: job)
        guard count > 0, progress > 0, job.nailsRequired > 0 else { return 0 }
        let clamped = min(progress, job.nailsRequired)
        let done = min(count, clamped * (count + 1) / job.nailsRequired)
        return done * stagePaymentAmount(for: job)
    }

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
        let scale = pow(workOrderGrowth, Double(n - 1))
        let nails = max(1, Int(min(workOrderValueCap, (workOrderBaseNails * scale).rounded())))
        let reward = max(1, Int(min(workOrderValueCap, (workOrderBaseReward * scale).rounded())))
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

    /// Nail bonus is floor(sqrt(run nails / divisor)). Finishing the board gives 5, for 11 in total.
    static let blueprintNailDivisor: Double = 2_000_000

    /// Blueprints earned if the player renovates now. Requires finishing the final main chapter.
    static func blueprintsEarnedForRenovation(
        currentJobIndex: Int,
        runNailsHammered: Int
    ) -> Int {
        // Must have finished Mountain Cabin (currentJobIndex past the last main job).
        guard currentJobIndex >= jobs.count else { return 0 }

        let mainJobsCompleted = jobs.count
        let workOrdersCompleted = max(0, currentJobIndex - jobs.count)
        let nailTier = Int(floor(sqrt(Double(max(0, runNailsHammered)) / blueprintNailDivisor)))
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
