//
//  CelebrationArtKind.swift
//  Hammer + Nail
//
//  Maps each celebration to its vector illustration in
//  Assets.xcassets/Celebrations.
//

import Foundation

enum YardPurchaseKind: Equatable {
    case handle
    case helper(id: String)
    case perk
    case synergy
}

enum CelebrationArtKind: Equatable {
    /// Catalog job id; nil or unknown ids use the Work Order clipboard.
    case job(jobID: String?)
    case achievement
    case yardPurchase(YardPurchaseKind)
    case yardHoldUp
    case foremanRush
    case goldenNail
    case toolboxStamp
    case supplyCrate
    case welcomeBack
    case renovated
    case workshop
    case shopDog
    case subtle

    var assetName: String {
        "celebration-" + assetSuffix
    }

    private var assetSuffix: String {
        switch self {
        case .job(let jobID):
            guard let jobID, GameCatalog.jobs.contains(where: { $0.id == jobID }) else { return "job-workorder" }
            return "job-\(jobID)"
        case .achievement: return "achievement"
        case .yardPurchase(let kind):
            switch kind {
            case .handle: return "yard-handle"
            case .helper(let id):
                return GameCatalog.helpers.contains { $0.id == id } ? "yard-\(id)" : "yard-apprentice"
            case .perk: return "yard-perk"
            case .synergy: return "yard-synergy"
            }
        case .yardHoldUp: return "yard-holdup"
        case .foremanRush: return "foreman-rush"
        case .goldenNail: return "golden-nail"
        case .toolboxStamp: return "toolbox"
        case .supplyCrate: return "supply-crate"
        case .welcomeBack: return "welcome-back"
        case .renovated: return "renovated"
        case .workshop: return "workshop"
        case .shopDog: return "shop-dog"
        case .subtle: return "note"
        }
    }

    /// Width divided by height of the source artwork.
    var aspectRatio: Double {
        switch self {
        case .yardPurchase, .yardHoldUp, .workshop, .shopDog, .subtle: return 1
        case .welcomeBack: return 2
        case .renovated: return 200.0 / 130.0
        default: return 4.0 / 3.0
        }
    }

    var hasSparkles: Bool {
        switch self {
        case .yardHoldUp, .subtle, .workshop: return false
        default: return true
        }
    }
}
