//
//  GameCatalog.swift
//  Hammer + Nail
//
//  Static balance data for jobs, handle upgrades, and helpers.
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

enum GameCatalog {
    /// Cookie Clicker-style cost growth per helper owned.
    static let helperCostGrowth: Double = 1.15

    static let offlineCapSeconds: TimeInterval = 8 * 60 * 60
    static let proOfflineCapSeconds: TimeInterval = 16 * 60 * 60
    static let proProductionMultiplier: Double = 2.0

    /// Tier 0 is the free starter grip; tiers 1...n are purchasable Journeyman handles.
    static let handles: [HandleDefinition] = [
        HandleDefinition(id: "basic", name: "Basic Grip", nailsPerHit: 1, cost: 0, blurb: "A plain wooden handle. Gets the job started."),
        HandleDefinition(id: "worn", name: "Worn Grip", nailsPerHit: 2, cost: 15, blurb: "Sandpaper-rough and broken in just right."),
        HandleDefinition(id: "taped", name: "Taped Grip", nailsPerHit: 4, cost: 75, blurb: "Athletic tape for fewer slips on the swing."),
        HandleDefinition(id: "hickory", name: "Hickory Handle", nailsPerHit: 8, cost: 250, blurb: "Classic hardwood snap and rebound."),
        HandleDefinition(id: "fiberglass", name: "Fiberglass Shaft", nailsPerHit: 16, cost: 800, blurb: "Light, tough, and ready for all-day framing."),
        HandleDefinition(id: "shock", name: "Shock-Absorbing", nailsPerHit: 35, cost: 2_500, blurb: "Cushioned core so every hit lands clean."),
        HandleDefinition(id: "titanium", name: "Titanium Core", nailsPerHit: 75, cost: 10_000, blurb: "Jobsite legend. Drives nails like a nail gun."),
    ]

    static let helpers: [HelperDefinition] = [
        HelperDefinition(id: "apprentice", name: "Apprentice", baseCost: 50, nailsPerSecond: 0.5, blurb: "Eager helper with a pouch full of nails."),
        HelperDefinition(id: "nailgun", name: "Nail Gun", baseCost: 200, nailsPerSecond: 2.0, blurb: "Pneumatic pop that keeps the board busy."),
        HelperDefinition(id: "framing", name: "Framing Crew", baseCost: 1_000, nailsPerSecond: 10.0, blurb: "Three carpenters, one rhythm."),
        HelperDefinition(id: "pneumatic", name: "Pneumatic Rig", baseCost: 5_000, nailsPerSecond: 50.0, blurb: "Compressor, hose, and serious throughput."),
        HelperDefinition(id: "crane", name: "Crane Crew", baseCost: 25_000, nailsPerSecond: 250.0, blurb: "Heavy lift team for the biggest builds."),
    ]

    static let jobs: [JobDefinition] = [
        JobDefinition(id: "picture", name: "Hang a Picture Frame", nailsRequired: 25, builderBucksReward: 25, blurb: "Level it twice, nail it once."),
        JobDefinition(id: "fence", name: "Fix a Fence Board", nailsRequired: 60, builderBucksReward: 45, blurb: "Replace the warped picket."),
        JobDefinition(id: "birdhouse", name: "Build a Birdhouse", nailsRequired: 150, builderBucksReward: 100, blurb: "Tiny roof, big pride."),
        JobDefinition(id: "porch", name: "Repair a Porch Step", nailsRequired: 350, builderBucksReward: 250, blurb: "Safe footing for the front stoop."),
        JobDefinition(id: "closet", name: "Frame a Closet", nailsRequired: 800, builderBucksReward: 600, blurb: "Studs, shelves, and square corners."),
        JobDefinition(id: "picnic", name: "Build a Picnic Table", nailsRequired: 2_000, builderBucksReward: 1_600, blurb: "Family dinners under the sky."),
        JobDefinition(id: "kitchen", name: "Renovate a Kitchen Wall", nailsRequired: 5_000, builderBucksReward: 4_500, blurb: "Open concept, closed gaps."),
        JobDefinition(id: "deck", name: "Raise a Deck", nailsRequired: 15_000, builderBucksReward: 15_000, blurb: "Joists, ledger, and weekend BBQs."),
        JobDefinition(id: "shed", name: "Build a Backyard Shed", nailsRequired: 50_000, builderBucksReward: 60_000, blurb: "The contractor crown jewel."),
    ]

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
        let scaled = Double(helper.baseCost) * pow(helperCostGrowth, Double(owned))
        return max(helper.baseCost, Int(scaled.rounded()))
    }
}
