//
//  CelebrationArtKind.swift
//  Hammer + Nail
//
//  Event-specific illustration kinds for celebration banners.
//

import Foundation

enum CelebrationArtKind: Equatable {
    case job(jobID: String?)
    case achievement
    case yardPurchase(success: Bool)
    case foremanRush
    case goldenNail
    case toolboxStamp
    case supplyCrate
    case welcomeBack
    case renovated
    case workshop
    case subtle

    /// Best-effort match from a finished job id (or nil → generic picnic-table build).
    static func jobArt(jobID: String?) -> CelebrationArtKind {
        .job(jobID: jobID)
    }
}
