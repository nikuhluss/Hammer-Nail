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
    static let minimumCycleNails = 100

    /// Nails per visible nail once every job is done. Scales with output so that each hit or
    /// helper tick is a small step; a fixed length would wrap and make the nail appear to rise.
    static func cycleNails(nailsPerHit: Int, nailsPerSecond: Double) -> Int {
        max(minimumCycleNails, GameNumber.multiply(nailsPerHit, 12), GameNumber.int((nailsPerSecond * 3).rounded(.up)))
    }

    /// 0…1 progress for the visible nail, including a looping cycle when every job is done.
    static func progress(
        currentJobProgress: Int,
        nailsRequired: Int?,
        isAllJobsComplete: Bool,
        totalNailsHammered: Int,
        cycleNails: Int
    ) -> Float {
        if isAllJobsComplete {
            let cycle = max(cycleNails, 1)
            return Float(totalNailsHammered % cycle) / Float(cycle)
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
        previousTotal: Int,
        totalNailsHammered: Int,
        cycleNails: Int
    ) -> Bool {
        if jobsJustCompleted > 0 { return true }
        guard isAllJobsComplete else { return false }
        let cycle = max(cycleNails, 1)
        return totalNailsHammered / cycle > previousTotal / cycle
    }
}
