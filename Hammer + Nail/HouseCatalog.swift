//
//  HouseCatalog.swift
//  Hammer + Nail
//
//  Long-term progress: one house at a time. Finishing a house starts the next one with an
//  empty Store, twice the nails, and one more kind of helper on the crew for free.
//

import Foundation

struct HouseDefinition: Equatable {
    let id: String
    let name: String
    let nails: Int
    /// Joins for free at the start of every later house.
    let giftHelperID: String
    let giftCount: Int
}

enum HouseCatalog {
    /// Each finished house multiplies every nail by this.
    static let nailMultiplier = 2
    /// After the houses below, each one takes this many times the nails of the one before.
    static let laterNailGrowth: Double = 4
    /// High enough that each later house really does take longer than the one before.
    static let nailCap = Double(GameNumber.ceiling)
    /// The last house there is. Months of play away.
    static let maximumHouses = 40

    /// Drawn in this order, then around again. Only the first time through brings a new gift.
    /// Nail counts are fitted with PacingSimulationTests. See docs/pacing-analysis.md.
    static let houses: [HouseDefinition] = [
        HouseDefinition(id: "cottage", name: "Cottage", nails: 20_000_000, giftHelperID: "apprentice", giftCount: 5),
        HouseDefinition(id: "farmhouse", name: "Farmhouse", nails: 250_000_000, giftHelperID: "nailgun", giftCount: 5),
        HouseDefinition(id: "townhouse", name: "Townhouse", nails: 6_000_000_000, giftHelperID: "framing", giftCount: 3),
        HouseDefinition(id: "beachhouse", name: "Beach House", nails: 200_000_000_000, giftHelperID: "pneumatic", giftCount: 3),
        HouseDefinition(id: "windmill", name: "Windmill", nails: 5_000_000_000_000, giftHelperID: "crane", giftCount: 2),
        HouseDefinition(id: "lighthouse", name: "Lighthouse", nails: 40_000_000_000_000, giftHelperID: "sawmill", giftCount: 2),
        HouseDefinition(id: "mansion", name: "Mansion", nails: 150_000_000_000_000, giftHelperID: "prefab", giftCount: 1),
        HouseDefinition(id: "castle", name: "Castle", nails: 500_000_000_000_000, giftHelperID: "robots", giftCount: 1),
    ]

    /// `index` 0 is the first house of the game.
    static func house(at index: Int) -> HouseDefinition {
        houses[max(0, index) % houses.count]
    }

    static func nailsRequired(at index: Int) -> Int {
        let extra = max(0, index - (houses.count - 1))
        let nails = Double(houses[min(max(0, index), houses.count - 1)].nails)
        return Int(min(nailCap, nails * pow(laterNailGrowth, Double(extra))))
    }

    /// What every nail counts as after `built` houses: 1, 2, 4, 8…
    static func nailsCount(built: Int) -> Int {
        Int(pow(Double(nailMultiplier), Double(min(max(0, built), maximumHouses))))
    }

    /// New helpers for finishing the house at `index`, or nil once every kind has joined.
    static func gift(at index: Int) -> HouseDefinition? {
        houses.indices.contains(index) ? houses[index] : nil
    }

    /// Free crew at the start of a house, after `built` finished ones.
    static func starterHelpers(built: Int) -> [String: Int] {
        houses.prefix(max(0, built)).reduce(into: [:]) { $0[$1.giftHelperID, default: 0] += $1.giftCount }
    }

    /// Houses for a save from before houses existed, so nobody comes back weaker.
    /// Blueprints were worth a tenth each. Bought perks count as one more house.
    static func houses(forRetiredBlueprints blueprints: Int, renovations: Int, hadPerks: Bool) -> Int {
        guard blueprints > 0 || renovations > 0 else { return 0 }
        let multiplier = 1 + 0.1 * Double(max(0, blueprints))
        let doublings = Int(log2(multiplier).rounded(.up))
        return min(maximumHouses, max(1, doublings) + (hadPerks ? 1 : 0))
    }
}

/// Everything the Houses tab shows, worked out without any views.
struct HouseProgress: Equatable {
    /// Finished houses. Also the index of the one being built.
    let built: Int
    let nails: Int
    let nailsRequired: Int
    let bucks: Loss
    let crew: Loss
    let upgrades: Loss

    /// A count that starts over with the next house.
    struct Loss: Equatable {
        let now: Int
        let after: Int
    }

    var house: HouseDefinition { HouseCatalog.house(at: built) }
    var isDone: Bool { nails >= nailsRequired && built < HouseCatalog.maximumHouses }
    var nailsLeft: Int { max(0, nailsRequired - nails) }
    /// 0...1, how much of the house is drawn in color.
    var fraction: Double { min(1, Double(nails) / Double(max(1, nailsRequired))) }
    var nailsCountNow: Int { HouseCatalog.nailsCount(built: built) }
    var nailsCountNext: Int { HouseCatalog.nailsCount(built: built + 1) }
    var gift: HouseDefinition? { HouseCatalog.gift(at: built) }

    init(state: GameState) {
        built = state.housesBuilt
        nails = state.runNailsHammered
        nailsRequired = HouseCatalog.nailsRequired(at: state.housesBuilt)
        bucks = Loss(now: state.builderBucks, after: state.purchasedBuilderBucks)
        crew = Loss(
            now: state.totalCrewOwned,
            after: HouseCatalog.starterHelpers(built: state.housesBuilt + 1).values.reduce(0, +)
        )
        // The handle is sold with the upgrades, so it counts as them.
        upgrades = Loss(now: state.ownedUpgradeIDs.count + state.handleTier, after: 0)
    }
}
