//
//  WorkshopSystems.swift
//  Hammer + Nail
//
//  Rules for the features the Blueprint tree switches on:
//  Power Swings, Night Shift, the Shop Dog, seasons, and Kept Tools.
//

import Foundation

enum PowerSwings {
    static let secondsPerCharge: TimeInterval = 30
    static let baseCap = 60
    static let deepPocketsCap = 150
    static let baseMultiplier = 5
    static let secondWindMultiplier = 10

    static func cap(state: GameState) -> Int {
        SkillTreeCatalog.isOwned(.deepPockets, in: state) ? deepPocketsCap : baseCap
    }

    static func multiplier(state: GameState) -> Int {
        SkillTreeCatalog.isOwned(.secondWind, in: state) ? secondWindMultiplier : baseMultiplier
    }
}

enum NightShift {
    static let helperMultiplier = 1.5
}

// MARK: - Shop Dog

enum DogTrick: String, CaseIterable, Codable, Equatable {
    case heel
    case sniff
    case guardDuty
    case dig
    case zoomies

    var title: String {
        switch self {
        case .heel: return "Heel"
        case .sniff: return "Sniff"
        case .guardDuty: return "Guard"
        case .dig: return "Dig"
        case .zoomies: return "Zoomies"
        }
    }

    var effect: String {
        switch self {
        case .heel: return "Helpers work 10% faster"
        case .sniff: return "Golden Nails arrive 15% sooner"
        case .guardDuty: return "Offline work is 25% stronger"
        case .dig: return "Jobs pay 10% more"
        case .zoomies: return "Power Swings recharge twice as fast"
        }
    }
}

struct DogTraining: Equatable {
    let helperID: String
    let count: Int
    let teaches: DogTrick
}

enum ShopDog {
    static let name = "Biscuit"
    /// Every training level adds this much to everything.
    static let bonusPerLevel = 0.02
    static let fetchCooldown: TimeInterval = 60 * 60

    /// Each level sends helpers off to train the dog. They don't come back this run.
    static let training: [DogTraining] = [
        DogTraining(helperID: "apprentice", count: 10, teaches: .heel),
        DogTraining(helperID: "nailgun", count: 10, teaches: .sniff),
        DogTraining(helperID: "framing", count: 10, teaches: .guardDuty),
        DogTraining(helperID: "pneumatic", count: 10, teaches: .dig),
        DogTraining(helperID: "crane", count: 5, teaches: .zoomies),
    ]

    static var maxLevel: Int { training.count }

    static func knownTricks(level: Int) -> [DogTrick] {
        training.prefix(max(0, level)).map(\.teaches)
    }

    static func nextTraining(level: Int) -> DogTraining? {
        level < training.count ? training[max(0, level)] : nil
    }

    /// Petting always gets a reaction, even when there is nothing to fetch.
    static let reactions = [
        "\(name) wags so hard the sawdust flies.",
        "\(name) sits on your blueprints.",
        "\(name) sneezes. Sawdust everywhere.",
        "\(name) guards a single nail. Very important nail.",
        "\(name) rolls over and forgets how to roll back.",
        "\(name) inspects your work and approves.",
    ]
}

// MARK: - Seasons

enum Season: String, CaseIterable, Codable, Equatable {
    case spring
    case summer
    case autumn
    case winter

    var title: String {
        switch self {
        case .spring: return "Spring Clean"
        case .summer: return "Deck Season"
        case .autumn: return "Harvest Rush"
        case .winter: return "Holiday Lights"
        }
    }

    /// Bonus before Peak Season doubles it.
    var bonus: Double {
        switch self {
        case .spring: return 0.05
        case .summer, .autumn: return 0.10
        case .winter: return 0.15
        }
    }

    func effect(doubled: Bool) -> String {
        let points = Int((bonus * (doubled ? 2 : 1) * 100).rounded())
        switch self {
        case .spring: return "Helpers cost \(points)% less"
        case .summer: return "Helpers work \(points)% faster"
        case .autumn: return "Jobs pay \(points)% more"
        case .winter: return "Golden Nails arrive \(points)% sooner"
        }
    }

    /// Changing seasons costs a slice of the current job's pay.
    static let switchJobShare = 0.10
}

// MARK: - Sawdust (the workshop's rising trophy layer)

enum Sawdust {
    static let percentPerMark = 4

    static func percent(marks: Int) -> Int { max(0, marks) * percentPerMark }

    /// How far up the Build screen the pile reaches, 0...1.
    static func level(marks: Int) -> Double {
        min(1, Double(max(0, marks)) / Double(max(1, AchievementID.allCases.count)))
    }

    static func rankTitle(marks: Int) -> String {
        switch marks {
        case ..<1: return "Swept Floor"
        case ..<5: return "Light Dusting"
        case ..<10: return "Pine Shavings"
        case ..<15: return "Oak Curls"
        case ..<20: return "Walnut Drift"
        case ..<AchievementID.allCases.count: return "Cherry Dune"
        default: return "Mount Sawdust"
        }
    }
}
