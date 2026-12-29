//
//  CelebrationStyle.swift
//  Hammer + Nail
//
//  Intensity, theme, and copy for workshop celebration banners —
//  scaled feedback for idle moments (purchase → job done → renovation).
//

import UIKit

enum CelebrationIntensity: Equatable {
    /// Brief toast — Yard buys, soft confirmations.
    case minor
    /// Banner flourish — jobs, achievements, Golden Nail, daily stamp, crates.
    case medium
    /// Full jobsite flourish — Blueprint Renovation complete.
    case major

    var holdSeconds: TimeInterval {
        switch self {
        case .minor: return 1.6
        case .medium: return 2.5
        case .major: return 3.6
        }
    }

    var confettiBirthRate: Float {
        switch self {
        case .minor: return 0
        case .medium: return 28
        case .major: return 72
        }
    }
}

enum CelebrationTheme: Equatable, CaseIterable {
    case kraft
    case brass
    case blueprint
    case stampGreen

    var cardFill: UIColor {
        switch self {
        case .kraft: return UIColor(red: 0.99, green: 0.93, blue: 0.80, alpha: 1)
        case .brass: return UIColor(red: 1.0, green: 0.96, blue: 0.82, alpha: 1)
        case .blueprint: return Phase3Chrome.blueprintNavy
        case .stampGreen: return UIColor(red: 0.92, green: 0.97, blue: 0.90, alpha: 1)
        }
    }

    var border: UIColor {
        switch self {
        case .kraft: return ConstructionTheme.shopBuyFill
        case .brass: return Phase3Chrome.brassDark
        case .blueprint: return Phase3Chrome.brass
        case .stampGreen: return Phase3Chrome.stampFill
        }
    }

    /// Folded ribbon tails and the stamp label.
    var ribbonFill: UIColor {
        switch self {
        case .kraft: return UIColor(red: 0.72, green: 0.29, blue: 0.05, alpha: 1)
        case .brass: return Phase3Chrome.brass
        case .blueprint: return Phase3Chrome.brass
        case .stampGreen: return Phase3Chrome.stampFill
        }
    }

    var ribbonShade: UIColor {
        switch self {
        case .kraft: return UIColor(red: 0.48, green: 0.18, blue: 0.04, alpha: 1)
        case .brass, .blueprint: return Phase3Chrome.brassDark
        case .stampGreen: return ConstructionTheme.ownedBadgeFill
        }
    }

    var ribbonInk: UIColor {
        switch self {
        case .kraft, .stampGreen: return .white
        case .brass, .blueprint: return Phase3Chrome.brassInk
        }
    }

    var titleColor: UIColor {
        switch self {
        case .blueprint: return Phase3Chrome.blueprintInk
        default: return ConstructionTheme.ink
        }
    }

    var bodyColor: UIColor {
        switch self {
        case .blueprint: return Phase3Chrome.blueprintInk.withAlphaComponent(0.92)
        default: return ConstructionTheme.inkSecondary
        }
    }
}

struct CelebrationContent: Equatable {
    let stamp: String
    let title: String
    let message: String
    let intensity: CelebrationIntensity
    let theme: CelebrationTheme
    let artKind: CelebrationArtKind
    /// Fuller wording for VoiceOver when the visible copy is shortened.
    var spokenMessage: String? = nil

    var accessibilityAnnouncement: String {
        [stamp, title, spokenMessage ?? message].joined(separator: ". ")
    }

    // MARK: - Factories

    static func jobComplete(_ item: JobCompletionBannerItem) -> CelebrationContent {
        let reward = "+\(ConstructionTheme.formatBucks(item.builderBucksEarned)) Builder Bucks"
        let title: String
        if item.completedJobCount == 1 {
            title = item.jobName
        } else {
            title = "\(item.completedJobCount) \(item.isWorkOrdersOnly ? "Work Orders" : "Jobs") Finished!"
        }
        return CelebrationContent(
            stamp: item.completedJobCount > 1 ? "BOARD CLEAR!" : "JOB DONE!",
            title: title,
            message: reward,
            intensity: .medium,
            theme: .kraft,
            artKind: .job(jobID: item.isWorkOrdersOnly ? nil : item.jobID),
            spokenMessage: "\(item.title) \(item.body)"
        )
    }

    static func craftsmanshipMark(title: String) -> CelebrationContent {
        CelebrationContent(
            stamp: "MARKED!",
            title: title,
            message: "Craftsmanship Mark earned",
            intensity: .medium,
            theme: .brass,
            artKind: .achievement
        )
    }

    static func yardPurchase(message: String, success: Bool, kind: YardPurchaseKind = .handle) -> CelebrationContent {
        let title: String
        switch kind {
        case _ where !success: title = "Can't Buy Yet"
        case .handle: title = "New Handle!"
        case .helper: title = "Crew Hired!"
        case .perk: title = "Perk Unlocked!"
        case .synergy: title = "Synergy Unlocked!"
        }
        return CelebrationContent(
            stamp: success ? "EQUIPPED" : "HOLD UP",
            title: title,
            message: message,
            intensity: .minor,
            theme: success ? .kraft : .brass,
            artKind: success ? .yardPurchase(kind) : .yardHoldUp
        )
    }

    static func foremanRush(duration: Int, multiplier: Int) -> CelebrationContent {
        CelebrationContent(
            stamp: "RUSH!",
            title: "Foreman Rush!",
            message: "×\(multiplier) production for \(duration)s",
            intensity: .medium,
            theme: .brass,
            artKind: .foremanRush,
            spokenMessage: "×\(multiplier) production for \(duration)s — taps and helpers."
        )
    }

    static func brassBurst(amount: Int) -> CelebrationContent {
        let reward = "+\(ConstructionTheme.formatBucks(amount)) Builder Bucks"
        return CelebrationContent(
            stamp: "BRASS!",
            title: "Brass Burst!",
            message: reward,
            intensity: .medium,
            theme: .brass,
            artKind: .goldenNail,
            spokenMessage: "\(reward) from the Golden Nail."
        )
    }

    static func toolboxStamped(streakDay: Int, bucks: Int, jobSharePercent: Int) -> CelebrationContent {
        let line = "Day \(streakDay)/7 · +\(ConstructionTheme.formatBucks(bucks)) Builder Bucks"
        return CelebrationContent(
            stamp: "STAMPED!",
            title: "Toolbox Stamped",
            message: line,
            intensity: .medium,
            theme: .stampGreen,
            artKind: .toolboxStamp,
            spokenMessage: "\(line) (\(jobSharePercent)% of job)."
        )
    }

    static func supplyCrateOpened(bucks: Int) -> CelebrationContent {
        CelebrationContent(
            stamp: "OPENED!",
            title: "Supply Crate Opened",
            message: "+\(ShopProductCopy.formatExactCount(bucks)) Builder Bucks",
            intensity: .medium,
            theme: .kraft,
            artKind: .supplyCrate
        )
    }

    static func renovationComplete(
        blueprintsEarned: Int,
        message: String,
        starterToolboxBucks: Int = 0
    ) -> CelebrationContent {
        var lines = ["+\(blueprintsEarned) Blueprint\(blueprintsEarned == 1 ? "" : "s") · build faster forever"]
        if starterToolboxBucks > 0 {
            lines.append("Starter Toolbox: +\(ConstructionTheme.formatBucks(starterToolboxBucks)) Builder Bucks")
        }
        return CelebrationContent(
            stamp: "RENOVATED!",
            title: "Fresh Job Site!",
            message: lines.joined(separator: "\n"),
            intensity: .major,
            theme: .blueprint,
            artKind: .renovated,
            spokenMessage: message.isEmpty ? nil : message
        )
    }

    static func workshopToast(title: String, message: String) -> CelebrationContent {
        CelebrationContent(
            stamp: "FOREMAN",
            title: title,
            message: message,
            intensity: .medium,
            theme: .kraft,
            artKind: .workshop
        )
    }

    static func subtleInfo(title: String, body: String) -> CelebrationContent {
        CelebrationContent(
            stamp: "NOTE",
            title: title,
            message: body,
            intensity: .minor,
            theme: .kraft,
            artKind: .subtle
        )
    }
}
