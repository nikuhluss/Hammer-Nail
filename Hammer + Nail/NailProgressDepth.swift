//
//  NailProgressDepth.swift
//  Hammer + Nail
//
//  Maps job progress to SceneKit nail Y so the nail sinks into the maple board.
//

import Foundation

enum NailProgressDepth {
    /// Nail tip sitting proud of the board before the first hit.
    static let fullyRaisedY: Float = 0.5
    /// Nail nearly flush with the maple face when the job is about to finish.
    static let fullySeatedY: Float = -0.28
    /// Fake cycle length used after all contractor jobs are done so hammering still sinks a nail.
    static let postCampaignCycleNails = 100

    /// 0…1 progress for the visible nail, including a looping cycle when every job is done.
    static func progress(
        currentJobProgress: Int,
        nailsRequired: Int?,
        isAllJobsComplete: Bool,
        totalNailsHammered: Int
    ) -> Float {
        if isAllJobsComplete {
            let cycle = max(postCampaignCycleNails, 1)
            let within = totalNailsHammered % cycle
            // Snap back to a fresh nail right after a cycle completes.
            if within == 0 && totalNailsHammered > 0 {
                return 0
            }
            return Float(within) / Float(cycle)
        }

        guard let nailsRequired, nailsRequired > 0 else { return 0 }
        return min(1, max(0, Float(currentJobProgress) / Float(nailsRequired)))
    }

    /// World-space Y for `nailNode` given 0…1 sink progress.
    static func worldY(progress: Float) -> Float {
        let t = min(1, max(0, progress))
        return fullyRaisedY + (fullySeatedY - fullyRaisedY) * t
    }

    /// Whether the nail should visually reset (fresh nail) after the previous job finished.
    static func shouldPresentFreshNail(
        jobsJustCompleted: Int,
        isAllJobsComplete: Bool,
        totalNailsHammered: Int
    ) -> Bool {
        if jobsJustCompleted > 0 { return true }
        if isAllJobsComplete {
            let cycle = max(postCampaignCycleNails, 1)
            return totalNailsHammered > 0 && totalNailsHammered % cycle == 0
        }
        return false
    }
}
