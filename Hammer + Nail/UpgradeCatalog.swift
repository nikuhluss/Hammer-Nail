//
//  UpgradeCatalog.swift
//  Hammer + Nail
//
//  Upgrades: bought with Builder Bucks, cleared by a renovation.
//

import Foundation

enum UpgradeEffect: Equatable {
    /// Multiplies one helper type.
    case helper(id: String, multiplier: Double)
    /// Each swing also drives this share of nails per second.
    case swingFromCrew(fraction: Double)
    /// Multiplies everything.
    case everything(multiplier: Double)
    /// Adds this share of production for each workshop mark.
    case pride(perMark: Double)
    /// Golden Nails arrive sooner (factor below 1).
    case goldenInterval(factor: Double)
    /// Foreman Rush lasts longer.
    case rushDuration(factor: Double)
}

enum UpgradeUnlock: Equatable {
    case helperOwned(id: String, count: Int)
    case lifetimeHandNails(Int)
    case runNails(Int)
    case marks(Int)
    case goldenNails(Int)
}

struct UpgradeDefinition: Equatable, Identifiable {
    let id: String
    let name: String
    let flavour: String
    let cost: Int
    let tier: Int
    let effect: UpgradeEffect
    let unlock: UpgradeUnlock

    /// One line for the store row.
    var effectLine: String {
        switch effect {
        case .helper(let id, let multiplier):
            let name = GameCatalog.helper(id: id)?.name ?? id
            return "\(name) works \(Self.times(multiplier))"
        case .swingFromCrew(let fraction):
            return "Swings also drive \(Self.percent(fraction)) of your nails per second"
        case .everything(let multiplier):
            return "\(Self.percent(multiplier - 1)) more nails from everything"
        case .pride(let perMark):
            return "+\(Self.percent(perMark)) nails for each achievement"
        case .goldenInterval(let factor):
            return "Golden Nails arrive \(Self.percent(1 - factor)) sooner"
        case .rushDuration(let factor):
            return "Foreman Rush lasts \(Self.percent(factor - 1)) longer"
        }
    }

    var helperID: String? {
        if case .helper(let id, _) = effect { return id }
        return nil
    }

    private static func times(_ value: Double) -> String {
        value == value.rounded() ? "×\(Int(value))" : String(format: "×%.1f", value)
    }

    private static func percent(_ value: Double) -> String {
        let points = value * 100
        return abs(points - points.rounded()) < 0.001
            ? "\(Int(points.rounded()))%"
            : String(format: "%.1f%%", points)
    }
}

enum UpgradeCatalog {
    /// One rule for every helper: own this many, pay this multiple of its base price, and it works twice as fast.
    static let helperTiers: [(owned: Int, costFactor: Double)] = [
        (1, 10),
        (10, 100),
        (25, 2_000),
        (50, 100_000),
    ]
    static let helperMultiplier = 2.0

    private static let helperNames: [String: [(String, String)]] = [
        "apprentice": [
            ("Bigger Nail Pouch", "No more running back to the van."),
            ("Second Hammer", "One for each hand. Mostly."),
            ("Trade School Night", "They came back with opinions."),
            ("Apprentices' Apprentices", "It's apprentices all the way down."),
        ],
        "nailgun": [
            ("Extended Magazine", "Reload less, pop more."),
            ("Hair Trigger", "Point it at the wood, please."),
            ("Depth Dial", "Flush, every time."),
            ("Belt-Fed Nailer", "The neighbours have been warned."),
        ],
        "framing": [
            ("Chalk Lines", "Straight walls, straight faces."),
            ("Matching Belts", "Morale is up."),
            ("Wall Jacks", "Raise a wall before lunch."),
            ("Framing Choir", "Four-part harmony on the downbeat."),
        ],
        "pneumatic": [
            ("Quiet Compressor", "You can hear the radio again."),
            ("Longer Hoses", "Reaches the far corner and then some."),
            ("Twin Tanks", "Pressure is a good thing here."),
            ("Pocket Hurricane", "Please hold on to your hat."),
        ],
        "crane": [
            ("Better Radio", "\"Left a bit. Other left.\""),
            ("Tandem Lift", "Two cranes, one very big beam."),
            ("Night Lights", "The skyline is yours after dark."),
            ("Cloud Permit", "Cleared for cumulus."),
        ],
        "sawmill": [
            ("Sharper Teeth", "The saw's, not yours."),
            ("Log Flume", "Also open on weekends."),
            ("Double Blade", "Measure twice, cut twice at once."),
            ("Forest Friendship Pact", "Plant three, saw one."),
        ],
        "prefab": [
            ("Colour-Coded Parts", "Blue goes with blue."),
            ("Second Line", "It was getting lonely."),
            ("Flat-Pack Houses", "One tiny wrench included."),
            ("City in a Box", "Some assembly required."),
        ],
        "robots": [
            ("Firmware Update", "Now with fewer apologies."),
            ("Tool Belts for Robots", "They insisted."),
            ("Self-Hammering Nails", "The robots are nervous."),
            ("Robot Union", "Good benefits, better output."),
        ],
    ]

    static let all: [UpgradeDefinition] = helperUpgrades + [
        UpgradeDefinition(
            id: "swing.1", name: "Milled Face", flavour: "Grips the nail so you don't have to.",
            cost: 5_000, tier: 1, effect: .swingFromCrew(fraction: 0.01), unlock: .lifetimeHandNails(1_000)
        ),
        UpgradeDefinition(
            id: "swing.2", name: "Follow Through", flavour: "It's all in the wrist.",
            cost: 200_000, tier: 2, effect: .swingFromCrew(fraction: 0.02), unlock: .lifetimeHandNails(25_000)
        ),
        UpgradeDefinition(
            id: "swing.3", name: "Crew Count-In", flavour: "Everybody swings on three.",
            cost: 5_000_000, tier: 3, effect: .swingFromCrew(fraction: 0.03), unlock: .lifetimeHandNails(500_000)
        ),
        UpgradeDefinition(
            id: "swing.4", name: "Thunder Head", flavour: "Heard two streets over.",
            cost: 150_000_000, tier: 4, effect: .swingFromCrew(fraction: 0.04), unlock: .lifetimeHandNails(20_000_000)
        ),

        UpgradeDefinition(
            id: "all.1", name: "Good Coffee", flavour: "The secret to every deadline.",
            cost: 30_000, tier: 1, effect: .everything(multiplier: 1.1), unlock: .runNails(20_000)
        ),
        UpgradeDefinition(
            id: "all.2", name: "Shared Playlist", flavour: "Nobody skips track four.",
            cost: 600_000, tier: 2, effect: .everything(multiplier: 1.1), unlock: .runNails(500_000)
        ),
        UpgradeDefinition(
            id: "all.3", name: "Taco Friday", flavour: "Attendance: perfect.",
            cost: 15_000_000, tier: 3, effect: .everything(multiplier: 1.15), unlock: .runNails(10_000_000)
        ),
        UpgradeDefinition(
            id: "all.4", name: "Four-Day Week", flavour: "They get more done. Honest.",
            cost: 400_000_000, tier: 4, effect: .everything(multiplier: 1.2), unlock: .runNails(300_000_000)
        ),
        UpgradeDefinition(
            id: "all.5", name: "Company Song", flavour: "It has nine verses.",
            cost: 20_000_000_000, tier: 5, effect: .everything(multiplier: 1.25), unlock: .runNails(10_000_000_000)
        ),

        UpgradeDefinition(
            id: "pride.1", name: "Proud Crew", flavour: "They point at the sawdust when guests visit.",
            cost: 75_000, tier: 1, effect: .pride(perMark: 0.01), unlock: .marks(6)
        ),
        UpgradeDefinition(
            id: "pride.2", name: "Prouder Crew", flavour: "Someone framed the picture of the frame.",
            cost: 3_000_000, tier: 2, effect: .pride(perMark: 0.015), unlock: .marks(11)
        ),
        UpgradeDefinition(
            id: "pride.3", name: "Proudest Crew", flavour: "There's a parade now.",
            cost: 300_000_000, tier: 3, effect: .pride(perMark: 0.02), unlock: .marks(16)
        ),

        UpgradeDefinition(
            id: "golden.1", name: "Polishing Cloth", flavour: "Easier to spot when they sparkle.",
            cost: 50_000, tier: 1, effect: .goldenInterval(factor: 0.9), unlock: .goldenNails(5)
        ),
        UpgradeDefinition(
            id: "golden.2", name: "Louder Foreman", flavour: "WE HAVE MEGAPHONE.",
            cost: 1_500_000, tier: 2, effect: .rushDuration(factor: 1.25), unlock: .goldenNails(15)
        ),
        UpgradeDefinition(
            id: "golden.3", name: "Golden Toolbox", flavour: "Heavy, but worth it.",
            cost: 100_000_000, tier: 3, effect: .goldenInterval(factor: 0.85), unlock: .goldenNails(40)
        ),
    ]

    private static var helperUpgrades: [UpgradeDefinition] {
        GameCatalog.helpers.flatMap { helper -> [UpgradeDefinition] in
            let names = helperNames[helper.id] ?? []
            return zip(helperTiers, names).enumerated().map { index, pair in
                let (tier, name) = pair
                return UpgradeDefinition(
                    id: "\(helper.id).\(index + 1)",
                    name: name.0,
                    flavour: name.1,
                    cost: Int((Double(helper.baseCost) * tier.costFactor).rounded()),
                    tier: index + 1,
                    effect: .helper(id: helper.id, multiplier: helperMultiplier),
                    unlock: .helperOwned(id: helper.id, count: tier.owned)
                )
            }
        }
    }

    private static let byID = Dictionary(uniqueKeysWithValues: all.map { ($0.id, $0) })

    static func upgrade(id: String) -> UpgradeDefinition? { byID[id] }

    static func isUnlocked(_ upgrade: UpgradeDefinition, state: GameState) -> Bool {
        switch upgrade.unlock {
        case .helperOwned(let id, let count): return (state.helperCounts[id] ?? 0) >= count
        case .lifetimeHandNails(let count): return state.lifetimeHandNails >= count
        case .runNails(let count): return state.runNailsHammered >= count
        case .marks(let count): return state.unlockedAchievementIDs.count >= count
        case .goldenNails(let count): return state.lifetimeGoldenNailsCaught >= count
        }
    }
}

// MARK: - Store list

/// Everything the Upgrades list can sell.
enum StoreUpgradeItem: Equatable {
    case handle(HandleDefinition)
    case upgrade(UpgradeDefinition)

    var id: String {
        switch self {
        case .handle(let handle): return "handle.\(handle.id)"
        case .upgrade(let upgrade): return upgrade.id
        }
    }

    var name: String {
        switch self {
        case .handle(let handle): return handle.name
        case .upgrade(let upgrade): return upgrade.name
        }
    }

    var effectLine: String {
        switch self {
        case .handle(let handle): return "\(handle.nailsPerHit) nails per swing"
        case .upgrade(let upgrade): return upgrade.effectLine
        }
    }

    var flavour: String {
        switch self {
        case .handle(let handle): return handle.blurb
        case .upgrade(let upgrade): return upgrade.flavour
        }
    }

    var baseCost: Int {
        switch self {
        case .handle(let handle): return handle.cost
        case .upgrade(let upgrade): return upgrade.cost
        }
    }

}
