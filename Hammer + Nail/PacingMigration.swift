//
//  PacingMigration.swift
//  Hammer + Nail
//
//  One-time v4 → v5 rescale for saves written before the pacing retune.
//

import Foundation

enum PacingMigration {
    /// Job lengths shipped with schema v4 and earlier.
    static let legacyJobNails: [Int] = [
        25, 55, 140, 350, 800, 2_000, 5_000, 15_000, 50_000, 110_000, 280_000, 750_000, 2_000_000,
    ]
    static let legacyWorkOrderBaseNails: Double = 100_000
    static let legacyWorkOrderGrowth: Double = 1.35
    static let legacyBlueprintNailDivisor: Double = 100_000

    static func legacyNailsRequired(jobIndex: Int) -> Double {
        if jobIndex < legacyJobNails.count {
            return Double(legacyJobNails[max(0, jobIndex)])
        }
        let exponent = Double(jobIndex - legacyJobNails.count)
        return max(1, (legacyWorkOrderBaseNails * pow(legacyWorkOrderGrowth, exponent)).rounded())
    }

    static func migrate(_ state: inout GameState) {
        // Run nails only feed the Blueprint formula. Scaling them with the divisor
        // keeps exactly the Blueprints the player had pending.
        let scale = Int((GameCatalog.blueprintNailDivisor / legacyBlueprintNailDivisor).rounded())
        let scaledRun = state.runNailsHammered.multipliedReportingOverflow(by: scale)
        state.runNailsHammered = scaledRun.overflow || scaledRun.partialValue > Int.max / 4
            ? Int.max / 4
            : scaledRun.partialValue

        guard state.currentJobProgress > 0, let job = GameCatalog.activeJob(at: state.currentJobIndex) else {
            return
        }
        let fraction = Double(state.currentJobProgress) / legacyNailsRequired(jobIndex: state.currentJobIndex)
        let rescaled = Int((min(1, fraction) * Double(job.nailsRequired)).rounded())
        state.currentJobProgress = min(job.nailsRequired - 1, max(1, rescaled))

        // Credit stages the player has already passed, so the job still pays in full.
        let credit = GameCatalog.stagePaymentsEarned(for: job, progress: state.currentJobProgress)
        let total = state.builderBucks.addingReportingOverflow(credit)
        state.builderBucks = total.overflow ? Int.max : total.partialValue
    }
}
