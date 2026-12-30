//
//  Phase4Catalog.swift
//  Hammer + Nail
//
//  Phase 4: achievements, Workshop trophies, and earnable cosmetics.
//  Designed around idle-game competence (visible lasting mastery) and
//  autonomy (play-earned personal expression).
//

import UIKit

// MARK: - Game Center Achievements

enum AchievementID: String, CaseIterable, Equatable, Codable {
    case firstJob
    case birdhouse
    case shed
    case cabin
    case workOrder
    case wornGrip
    case crewTen
    case goldenFive
    case goldenTwentyFive
    case renovation
    case nailsTenThousand
    case nailsOneMillion
    // Workshop-only marks. These have no Game Center entry in App Store Connect.
    case crewFifty
    case crewTwoHundred
    case fullYard
    case tapThousand
    case tapTenThousand
    case upgradesTen
    case upgradesThirty
    case goldenHundred
    case renovationFive
    case renovationTwenty
    case nailsHundredMillion
    case nailsTenBillion
    case goodDog
    case workOrderTwentyFive

    /// The twelve achievements registered in App Store Connect.
    static let gameCenterIDs: [AchievementID] = [
        .firstJob, .birdhouse, .shed, .cabin, .workOrder, .wornGrip, .crewTen,
        .goldenFive, .goldenTwentyFive, .renovation, .nailsTenThousand, .nailsOneMillion,
    ]

    var isOnGameCenter: Bool { Self.gameCenterIDs.contains(self) }

    /// Reverse-DNS IDs matching the existing leaderboard prefix.
    var gameCenterID: String {
        "com.app.Hammer_Nail.achievement.\(rawValue)"
    }

    var title: String {
        switch self {
        case .firstJob: return "First Nail Home"
        case .birdhouse: return "Tiny Roof Pride"
        case .shed: return "Backyard Crown"
        case .cabin: return "Timberline Finish"
        case .workOrder: return "Repeat Contractor"
        case .wornGrip: return "Broken In"
        case .crewTen: return "Small Crew"
        case .goldenFive: return "Five Golden Catches"
        case .goldenTwentyFive: return "Golden Nail Ace"
        case .renovation: return "Blueprint Renovator"
        case .nailsTenThousand: return "Ten Thousand Driven"
        case .nailsOneMillion: return "Million Nail Club"
        case .crewFifty: return "Full House"
        case .crewTwoHundred: return "Need a Bigger Van"
        case .fullYard: return "One of Everything"
        case .tapThousand: return "Warm Hands"
        case .tapTenThousand: return "Iron Grip"
        case .upgradesTen: return "Well Equipped"
        case .upgradesThirty: return "Nothing Left on the Shelf"
        case .goldenHundred: return "Midas Mitts"
        case .renovationFive: return "Serial Renovator"
        case .renovationTwenty: return "Can't Leave It Alone"
        case .nailsHundredMillion: return "Hundred Million Club"
        case .nailsTenBillion: return "Nail Shortage"
        case .goodDog: return "Very Good Dog"
        case .workOrderTwentyFive: return "On Speed Dial"
        }
    }

    var blurb: String {
        switch self {
        case .firstJob: return "Complete Hang a Picture Frame."
        case .birdhouse: return "Complete Build a Birdhouse."
        case .shed: return "Complete Build a Backyard Shed."
        case .cabin: return "Complete Build a Mountain Cabin."
        case .workOrder: return "Finish your first Work Order."
        case .wornGrip: return "Upgrade to the Worn Grip handle."
        case .crewTen: return "Hire 10 helpers on your crew."
        case .goldenFive: return "Catch 5 Golden Nails."
        case .goldenTwentyFive: return "Catch 25 Golden Nails."
        case .renovation: return "Complete a Blueprint Renovation."
        case .nailsTenThousand: return "Drive 10,000 lifetime nails."
        case .nailsOneMillion: return "Drive 1,000,000 lifetime nails."
        case .crewFifty: return "Have 50 helpers at once."
        case .crewTwoHundred: return "Have 200 helpers at once."
        case .fullYard: return "Hire at least one of every helper."
        case .tapThousand: return "Swing the hammer 1,000 times."
        case .tapTenThousand: return "Swing the hammer 10,000 times."
        case .upgradesTen: return "Own 10 upgrades in one run."
        case .upgradesThirty: return "Own 30 upgrades in one run."
        case .goldenHundred: return "Catch 100 Golden Nails."
        case .renovationFive: return "Complete 5 Blueprint Renovations."
        case .renovationTwenty: return "Complete 20 Blueprint Renovations."
        case .nailsHundredMillion: return "Drive 100,000,000 lifetime nails."
        case .nailsTenBillion: return "Drive 10,000,000,000 lifetime nails."
        case .goodDog: return "Teach the Shop Dog every trick."
        case .workOrderTwentyFive: return "Finish 25 Work Orders."
        }
    }

    /// App Store Connect points (sum stays modest for a casual idle game).
    var points: Int {
        switch self {
        case .firstJob, .wornGrip: return 5
        case .birdhouse, .workOrder, .crewTen, .goldenFive: return 10
        case .shed, .renovation, .nailsTenThousand: return 15
        case .cabin, .goldenTwentyFive: return 20
        case .nailsOneMillion: return 25
        default: return 0
        }
    }
}

struct AchievementProgress: Equatable {
    let id: AchievementID
    let current: Double
    let target: Double
    let isComplete: Bool

    var percentComplete: Double {
        guard target > 0 else { return isComplete ? 100 : 0 }
        return min(100, max(0, (current / target) * 100))
    }
}

enum AchievementEvaluator {
    /// Evaluates all achievements against lifetime / current state.
    static func evaluate(state: GameState) -> [AchievementProgress] {
        AchievementID.allCases.map { evaluate($0, state: state) }
    }

    static func evaluate(_ id: AchievementID, state: GameState) -> AchievementProgress {
        let current: Double
        let target: Double
        switch id {
        case .firstJob:
            current = state.lifetimeCompletedJobIDs.contains("picture") ? 1 : 0
            target = 1
        case .birdhouse:
            current = state.lifetimeCompletedJobIDs.contains("birdhouse") ? 1 : 0
            target = 1
        case .shed:
            current = state.lifetimeCompletedJobIDs.contains("shed") ? 1 : 0
            target = 1
        case .cabin:
            current = state.lifetimeCompletedJobIDs.contains("cabin") ? 1 : 0
            target = 1
        case .workOrder:
            current = Double(min(state.lifetimeWorkOrdersCompleted, 1))
            target = 1
        case .wornGrip:
            current = Double(min(state.handleTier, 1))
            target = 1
        case .crewTen:
            current = Double(state.totalCrewOwned)
            target = 10
        case .goldenFive:
            current = Double(state.lifetimeGoldenNailsCaught)
            target = 5
        case .goldenTwentyFive:
            current = Double(state.lifetimeGoldenNailsCaught)
            target = 25
        case .renovation:
            current = Double(min(state.renovationCount, 1))
            target = 1
        case .nailsTenThousand:
            current = Double(state.totalNailsHammered)
            target = 10_000
        case .nailsOneMillion:
            current = Double(state.totalNailsHammered)
            target = 1_000_000
        case .crewFifty:
            current = Double(state.totalCrewOwned)
            target = 50
        case .crewTwoHundred:
            current = Double(state.totalCrewOwned)
            target = 200
        case .fullYard:
            current = Double(GameCatalog.helpers.filter { (state.helperCounts[$0.id] ?? 0) > 0 }.count)
            target = Double(GameCatalog.helpers.count)
        case .tapThousand:
            current = Double(state.lifetimeTaps)
            target = 1_000
        case .tapTenThousand:
            current = Double(state.lifetimeTaps)
            target = 10_000
        case .upgradesTen:
            current = Double(state.ownedUpgradeIDs.count)
            target = 10
        case .upgradesThirty:
            current = Double(state.ownedUpgradeIDs.count)
            target = 30
        case .goldenHundred:
            current = Double(state.lifetimeGoldenNailsCaught)
            target = 100
        case .renovationFive:
            current = Double(state.renovationCount)
            target = 5
        case .renovationTwenty:
            current = Double(state.renovationCount)
            target = 20
        case .nailsHundredMillion:
            current = Double(state.totalNailsHammered)
            target = 100_000_000
        case .nailsTenBillion:
            current = Double(state.totalNailsHammered)
            target = 10_000_000_000
        case .goodDog:
            current = Double(state.dogLevel)
            target = Double(ShopDog.maxLevel)
        case .workOrderTwentyFive:
            current = Double(state.lifetimeWorkOrdersCompleted)
            target = 25
        }
        let complete = current >= target || state.unlockedAchievementIDs.contains(id.rawValue)
        return AchievementProgress(
            id: id,
            current: min(current, target),
            target: target,
            isComplete: complete
        )
    }

    /// Newly completed achievement IDs that are not yet recorded on state.
    static func newlyCompleted(state: GameState) -> [AchievementID] {
        evaluate(state: state)
            .filter(\.isComplete)
            .map(\.id)
            .filter { !state.unlockedAchievementIDs.contains($0.rawValue) }
    }
}

// MARK: - Workshop Trophy Shelf

struct TrophyDefinition: Equatable, Identifiable {
    let id: String
    let title: String
    let blurb: String
    let nailsRequired: Int
    /// Main job index, or nil for the Work Orders / Renovations plaque.
    let jobIndex: Int?
}

enum WorkshopTrophyCatalog {
    /// One plaque per main chapter, plus a Work Orders / Renovations plaque.
    static var plaques: [TrophyDefinition] {
        var items = GameCatalog.jobs.enumerated().map { index, job in
            TrophyDefinition(
                id: job.id,
                title: job.name,
                blurb: job.blurb,
                nailsRequired: job.nailsRequired,
                jobIndex: index
            )
        }
        items.append(
            TrophyDefinition(
                id: "workorders-renovations",
                title: "Work Orders & Renovations",
                blurb: "Repeatable contractor calls and Blueprint Renovations — lasting workshop pride.",
                nailsRequired: 0,
                jobIndex: nil
            )
        )
        return items
    }

    static func isUnlocked(_ trophy: TrophyDefinition, state: GameState) -> Bool {
        if trophy.id == "workorders-renovations" {
            return state.lifetimeWorkOrdersCompleted > 0 || state.renovationCount > 0
        }
        return state.lifetimeCompletedJobIDs.contains(trophy.id)
    }

    static func detailLines(for trophy: TrophyDefinition, state: GameState) -> (status: String, body: String) {
        if trophy.id == "workorders-renovations" {
            let unlocked = isUnlocked(trophy, state: state)
            let status = unlocked
                ? "Earned · \(state.lifetimeWorkOrdersCompleted) Work Orders · \(state.renovationCount) Renovations"
                : "Locked · Finish a Work Order or Blueprint Renovation"
            return (status, trophy.blurb)
        }
        let unlocked = isUnlocked(trophy, state: state)
        let nails = ConstructionTheme.formatBucks(trophy.nailsRequired)
        let status = unlocked
            ? "Finished · \(nails) nails required"
            : "Blueprint outline · \(nails) nails to unlock"
        return (status, trophy.blurb)
    }
}

// MARK: - Earnable Cosmetics

enum CosmeticKind: String, Equatable, Codable {
    case nailFinish
    case boardStain
}

enum CosmeticUnlockKind: Equatable {
    case always
    case job(String)
    case goldenNails(Int)
    case crewSize(Int)
    case renovation
}

struct EarnableCosmetic: Equatable, Identifiable {
    let id: String
    let kind: CosmeticKind
    let name: String
    let blurb: String
    let unlock: CosmeticUnlockKind
    /// Diffuse color for nail finishes; for board stains, a tint overlay hint.
    let color: UIColor
    /// Optional species override for board stains (nil = Natural Chapter Wood).
    let woodSpeciesOverride: WoodSpecies?

    static func == (lhs: EarnableCosmetic, rhs: EarnableCosmetic) -> Bool {
        lhs.id == rhs.id
            && lhs.kind == rhs.kind
            && lhs.name == rhs.name
            && lhs.blurb == rhs.blurb
            && lhs.woodSpeciesOverride == rhs.woodSpeciesOverride
    }
}

enum EarnableCosmeticCatalog {
    static let defaultNailFinishID = "nail.classicSteel"
    static let defaultBoardStainID = "stain.natural"

    static let nailFinishes: [EarnableCosmetic] = [
        EarnableCosmetic(
            id: defaultNailFinishID,
            kind: .nailFinish,
            name: "Classic Steel",
            blurb: "The jobsite standard.",
            unlock: .always,
            color: UIColor(red: 0.72, green: 0.74, blue: 0.76, alpha: 1),
            woodSpeciesOverride: nil
        ),
        EarnableCosmetic(
            id: "nail.brass",
            kind: .nailFinish,
            name: "Brass",
            blurb: "Warm workshop brass.",
            unlock: .job("picture"),
            color: UIColor(red: 0.78, green: 0.58, blue: 0.22, alpha: 1),
            woodSpeciesOverride: nil
        ),
        EarnableCosmetic(
            id: "nail.copper",
            kind: .nailFinish,
            name: "Copper",
            blurb: "Soft glow from Golden Nail luck.",
            unlock: .goldenNails(5),
            color: UIColor(red: 0.72, green: 0.40, blue: 0.22, alpha: 1),
            woodSpeciesOverride: nil
        ),
        EarnableCosmetic(
            id: "nail.bluedSteel",
            kind: .nailFinish,
            name: "Blued Steel",
            blurb: "Crew-tempered blue-black.",
            unlock: .crewSize(10),
            color: UIColor(red: 0.28, green: 0.36, blue: 0.48, alpha: 1),
            woodSpeciesOverride: nil
        ),
        EarnableCosmetic(
            id: "nail.forgedGold",
            kind: .nailFinish,
            name: "Forged Gold",
            blurb: "Prestige finish for cabin builders.",
            unlock: .job("cabin"),
            color: UIColor(red: 0.90, green: 0.72, blue: 0.22, alpha: 1),
            woodSpeciesOverride: nil
        ),
    ]

    static let boardStains: [EarnableCosmetic] = [
        EarnableCosmetic(
            id: defaultBoardStainID,
            kind: .boardStain,
            name: "Natural Chapter Wood",
            blurb: "Follows each chapter’s wood species.",
            unlock: .always,
            color: UIColor(red: 0.97, green: 0.86, blue: 0.58, alpha: 1),
            woodSpeciesOverride: nil
        ),
        EarnableCosmetic(
            id: "stain.honeyOak",
            kind: .boardStain,
            name: "Honey Oak",
            blurb: "Sweet golden oak stain.",
            unlock: .job("birdhouse"),
            color: UIColor(red: 0.86, green: 0.68, blue: 0.42, alpha: 1),
            woodSpeciesOverride: .oak
        ),
        EarnableCosmetic(
            id: "stain.richWalnut",
            kind: .boardStain,
            name: "Rich Walnut",
            blurb: "Deep picnic-table walnut.",
            unlock: .job("picnic"),
            color: UIColor(red: 0.52, green: 0.34, blue: 0.22, alpha: 1),
            woodSpeciesOverride: .walnut
        ),
        EarnableCosmetic(
            id: "stain.agedBarnwood",
            kind: .boardStain,
            name: "Aged Barnwood",
            blurb: "Weathered barn gray-brown.",
            unlock: .job("barn"),
            color: UIColor(red: 0.58, green: 0.48, blue: 0.38, alpha: 1),
            woodSpeciesOverride: .pine
        ),
        EarnableCosmetic(
            id: "stain.ebonyChar",
            kind: .boardStain,
            name: "Ebony Char",
            blurb: "Near-black finish from renovation ash.",
            unlock: .renovation,
            color: UIColor(red: 0.18, green: 0.14, blue: 0.12, alpha: 1),
            woodSpeciesOverride: .cherry
        ),
    ]

    static var all: [EarnableCosmetic] { nailFinishes + boardStains }

    static func cosmetic(id: String) -> EarnableCosmetic? {
        all.first { $0.id == id }
    }

    static func nailFinish(id: String?) -> EarnableCosmetic {
        let fallback = nailFinishes[0]
        guard let id, let found = nailFinishes.first(where: { $0.id == id }) else { return fallback }
        return found
    }

    static func boardStain(id: String?) -> EarnableCosmetic {
        let fallback = boardStains[0]
        guard let id, let found = boardStains.first(where: { $0.id == id }) else { return fallback }
        return found
    }

    static func isUnlocked(_ cosmetic: EarnableCosmetic, state: GameState) -> Bool {
        if case .always = cosmetic.unlock { return true }
        if state.unlockedCosmeticIDs.contains(cosmetic.id) { return true }
        return meetsUnlock(cosmetic.unlock, state: state)
    }

    static func meetsUnlock(_ unlock: CosmeticUnlockKind, state: GameState) -> Bool {
        switch unlock {
        case .always:
            return true
        case .job(let jobID):
            return state.lifetimeCompletedJobIDs.contains(jobID)
        case .goldenNails(let count):
            return state.lifetimeGoldenNailsCaught >= count
        case .crewSize(let count):
            return state.totalCrewOwned >= count
        case .renovation:
            return state.renovationCount > 0
        }
    }

    /// Progress copy for locked cosmetics — doubles as a motivating goal.
    static func unlockProgressText(for cosmetic: EarnableCosmetic, state: GameState) -> String {
        if isUnlocked(cosmetic, state: state) { return "Owned" }
        switch cosmetic.unlock {
        case .always:
            return "Owned"
        case .job(let jobID):
            let name = GameCatalog.jobs.first(where: { $0.id == jobID })?.name ?? jobID
            return "Unlock: Complete \(name)"
        case .goldenNails(let count):
            let have = min(state.lifetimeGoldenNailsCaught, count)
            return "Unlock: Catch \(count) Golden Nails (\(have)/\(count))"
        case .crewSize(let count):
            let have = min(state.totalCrewOwned, count)
            return "Unlock: Hire \(count) helpers (\(have)/\(count))"
        case .renovation:
            return "Unlock: Complete a Blueprint Renovation"
        }
    }

    /// Cosmetics that should now be marked unlocked on state.
    static func newlyUnlocked(state: GameState) -> [EarnableCosmetic] {
        all.filter { cosmetic in
            guard !state.unlockedCosmeticIDs.contains(cosmetic.id) else { return false }
            return meetsUnlock(cosmetic.unlock, state: state)
        }
    }

    /// Effective board species: custom stain override, else chapter wood.
    static func effectiveWoodSpecies(state: GameState, chapterSpecies: WoodSpecies) -> WoodSpecies {
        let stain = boardStain(id: state.equippedBoardStainID)
        return stain.woodSpeciesOverride ?? chapterSpecies
    }
}

// MARK: - iCloud sync status copy

enum iCloudSyncStatus: Equatable {
    case synced(date: Date?)
    case localOnly
    case unavailable

    var title: String {
        switch self {
        case .synced: return "iCloud Sync"
        case .localOnly: return "iCloud Sync"
        case .unavailable: return "iCloud Sync"
        }
    }

    var detail: String {
        switch self {
        case .synced(let date):
            if let date {
                return "Synced · Last push \(Self.shortTime(date))"
            }
            return "Synced with iCloud"
        case .localOnly:
            return "Local only — sign in to iCloud in Settings to sync iPhone ↔ iPad."
        case .unavailable:
            return "iCloud Key-Value Storage unavailable on this device."
        }
    }

    private static func shortTime(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .none
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }
}
