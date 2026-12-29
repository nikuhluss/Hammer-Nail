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

    var entranceScale: CGFloat {
        switch self {
        case .minor: return 0.94
        case .medium: return 0.88
        case .major: return 0.82
        }
    }

    var artSize: CGFloat {
        switch self {
        case .minor: return 64
        case .medium: return 88
        case .major: return 112
        }
    }
}

enum CelebrationTheme: Equatable {
    case kraft
    case brass
    case blueprint
    case stampGreen

    var cardFill: UIColor {
        switch self {
        case .kraft: return Phase3Chrome.clipboard
        case .brass: return ConstructionTheme.cardFill
        case .blueprint: return Phase3Chrome.blueprintNavy
        case .stampGreen: return Phase3Chrome.clipboard
        }
    }

    var border: UIColor {
        switch self {
        case .kraft: return ConstructionTheme.safetyOrange
        case .brass: return Phase3Chrome.brassDark
        case .blueprint: return Phase3Chrome.brass
        case .stampGreen: return Phase3Chrome.stampFill
        }
    }

    var ribbonFill: UIColor {
        switch self {
        case .kraft: return ConstructionTheme.darkWood
        case .brass: return Phase3Chrome.brass
        case .blueprint: return Phase3Chrome.brassDark
        case .stampGreen: return Phase3Chrome.stampFill
        }
    }

    var ribbonInk: UIColor {
        switch self {
        case .kraft, .blueprint, .stampGreen: return .white
        case .brass: return Phase3Chrome.brassInk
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
        case .blueprint: return Phase3Chrome.blueprintInk.withAlphaComponent(0.88)
        default: return ConstructionTheme.inkSecondary
        }
    }

    var badgeFill: UIColor {
        switch self {
        case .kraft: return ConstructionTheme.hardHat
        case .brass: return Phase3Chrome.brassLight
        case .blueprint: return Phase3Chrome.brass
        case .stampGreen: return Phase3Chrome.stampFill
        }
    }

    var badgeInk: UIColor {
        switch self {
        case .stampGreen: return .white
        default: return ConstructionTheme.ink
        }
    }
}

struct CelebrationContent: Equatable {
    let stamp: String
    let title: String
    let message: String
    let symbolName: String
    let intensity: CelebrationIntensity
    let theme: CelebrationTheme
    let artKind: CelebrationArtKind

    var accessibilityAnnouncement: String {
        [stamp, title, message].joined(separator: ". ")
    }

    // MARK: - Factories

    static func jobComplete(_ item: JobCompletionBannerItem) -> CelebrationContent {
        let shortMessage: String
        if item.completedJobCount == 1 {
            shortMessage = "\(item.jobName)\n+\(item.builderBucksEarned) Builder Bucks"
        } else {
            let noun = item.isWorkOrdersOnly ? "work orders" : "jobs"
            shortMessage = "\(item.completedJobCount) \(noun) · +\(item.builderBucksEarned) Builder Bucks"
        }
        return CelebrationContent(
            stamp: item.completedJobCount > 1 ? "BOARD CLEAR!" : "JOB DONE!",
            title: item.title,
            message: shortMessage,
            symbolName: item.isWorkOrdersOnly ? "list.clipboard.fill" : "checkmark.seal.fill",
            intensity: .medium,
            theme: .kraft,
            artKind: item.isWorkOrdersOnly ? .job(jobID: nil) : .job(jobID: item.jobID)
        )
    }

    static func craftsmanshipMark(title: String) -> CelebrationContent {
        CelebrationContent(
            stamp: "MARKED!",
            title: "Craftsmanship Mark",
            message: title,
            symbolName: "rosette",
            intensity: .medium,
            theme: .brass,
            artKind: .achievement
        )
    }

    static func yardPurchase(message: String, success: Bool) -> CelebrationContent {
        CelebrationContent(
            stamp: success ? "EQUIPPED" : "HOLD UP",
            title: success ? "Yard Update" : "Can't Buy Yet",
            message: message,
            symbolName: success ? "hammer.fill" : "exclamationmark.triangle.fill",
            intensity: .minor,
            theme: success ? .kraft : .brass,
            artKind: .yardPurchase(success: success)
        )
    }

    static func foremanRush(duration: Int, multiplier: Int) -> CelebrationContent {
        CelebrationContent(
            stamp: "RUSH!",
            title: "Foreman Rush!",
            message: "×\(multiplier) for \(duration)s",
            symbolName: "bolt.fill",
            intensity: .medium,
            theme: .brass,
            artKind: .foremanRush
        )
    }

    static func brassBurst(amount: Int) -> CelebrationContent {
        CelebrationContent(
            stamp: "BRASS!",
            title: "Brass Burst!",
            message: "+\(ConstructionTheme.formatBucks(amount)) Builder Bucks",
            symbolName: "sparkles",
            intensity: .medium,
            theme: .brass,
            artKind: .goldenNail
        )
    }

    static func toolboxStamped(streakDay: Int, bucks: Int, jobSharePercent: Int) -> CelebrationContent {
        CelebrationContent(
            stamp: "STAMPED!",
            title: "Toolbox Stamped",
            message: "Day \(streakDay)/7 · +\(ConstructionTheme.formatBucks(bucks)) Builder Bucks",
            symbolName: "checkmark.rectangle.portrait.fill",
            intensity: .medium,
            theme: .stampGreen,
            artKind: .toolboxStamp
        )
    }

    static func supplyCrateOpened(bucks: Int) -> CelebrationContent {
        CelebrationContent(
            stamp: "OPENED!",
            title: "Supply Crate",
            message: "+\(ShopProductCopy.formatExactCount(bucks)) Builder Bucks",
            symbolName: "shippingbox.fill",
            intensity: .medium,
            theme: .kraft,
            artKind: .supplyCrate
        )
    }

    static func renovationComplete(blueprintsEarned: Int, message: String) -> CelebrationContent {
        let short: String
        if message.isEmpty {
            short = "+\(blueprintsEarned) Blueprints — build faster forever"
        } else {
            // Prefer a punchy line when the caller passes a long status string.
            short = message.count > 90
                ? "+\(blueprintsEarned) Blueprints locked in"
                : message
        }
        return CelebrationContent(
            stamp: "RENOVATED!",
            title: "Fresh Job Site!",
            message: short,
            symbolName: "building.2.fill",
            intensity: .major,
            theme: .blueprint,
            artKind: .renovated
        )
    }

    static func workshopToast(title: String, message: String) -> CelebrationContent {
        CelebrationContent(
            stamp: "FOREMAN",
            title: title,
            message: message,
            symbolName: "megaphone.fill",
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
            symbolName: "info.circle.fill",
            intensity: .minor,
            theme: .kraft,
            artKind: .subtle
        )
    }

    static func welcomeBackShift() -> CelebrationContent {
        CelebrationContent(
            stamp: "SHIFT REPORT",
            title: "While You Were Away",
            message: "Helpers kept the jobsite humming.",
            symbolName: "sun.horizon.fill",
            intensity: .medium,
            theme: .kraft,
            artKind: .welcomeBack
        )
    }
}
