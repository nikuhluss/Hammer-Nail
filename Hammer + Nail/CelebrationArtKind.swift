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
    /// A finished house, by its place in the street.
    case house(Int)
    case workshop
    case subtle

    var assetName: String {
        if case .house(let index) = self { return "house-" + HouseCatalog.house(at: index).id }
        return "celebration-" + assetSuffix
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
            }
        case .yardHoldUp: return "yard-holdup"
        case .foremanRush: return "foreman-rush"
        case .goldenNail: return "golden-nail"
        case .toolboxStamp: return "toolbox"
        case .supplyCrate: return "supply-crate"
        case .welcomeBack: return "welcome-back"
        case .house: return ""
        case .workshop: return "workshop"
        case .subtle: return "note"
        }
    }

    /// Width divided by height of the source artwork.
    var aspectRatio: Double {
        switch self {
        case .yardPurchase, .yardHoldUp, .workshop, .subtle: return 1
        case .welcomeBack: return 2
        case .house: return 160.0 / 136.0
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
