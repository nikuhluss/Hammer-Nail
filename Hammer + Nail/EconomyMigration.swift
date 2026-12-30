//
//  EconomyMigration.swift
//  Hammer + Nail
//
//  One-time move of older saves to the economy where nails pay Builder Bucks directly.
//

import Foundation

enum EconomyMigration {
    /// Job lengths as shipped: v4 and earlier, then v5 and v6.
    private static let jobsV4: [Double] = [
        25, 55, 140, 350, 800, 2_000, 5_000, 15_000, 50_000, 110_000, 280_000, 750_000, 2_000_000,
    ]
    private static let jobsV6: [Double] = [
        35, 100, 300, 600, 1_600, 4_500, 17_000, 65_000, 320_000, 1_100_000, 4_000_000, 15_000_000, 34_000_000,
    ]

    static func legacyNailsRequired(jobIndex: Int, schema: Int) -> Double {
        let jobs = schema < 5 ? jobsV4 : jobsV6
        if jobIndex < jobs.count { return jobs[max(0, jobIndex)] }
        let order = Double(jobIndex - jobs.count)
        let nails = schema < 5 ? 100_000 * pow(1.35, order) : 15_000_000 * pow(1.2, order)
        return max(1, min(1e15, nails.rounded()))
    }

    static let retiredSynergyCosts: [String: Int] = [
        "apprenticeFraming": 750, "nailgunTapAssist": 1_500, "pneumaticCrane": 12_000,
    ]

    static func migrate(_ state: inout GameState, from schema: Int) {
        // Refund what was spent on features that are gone.
        let synergyRefund = Set(state.retiredSynergyIDs).reduce(0) { $0 + (retiredSynergyCosts[$1] ?? 0) }
        let bucks = state.builderBucks.addingReportingOverflow(synergyRefund)
        state.builderBucks = bucks.overflow ? Int.max : bucks.partialValue
        state.retiredSynergyIDs = []

        // Finishing every main job opened a renovation. That player's house is done.
        if state.currentJobIndex >= jobsV6.count {
            state.runNailsHammered = max(
                state.runNailsHammered, HouseCatalog.nailsRequired(at: state.housesBuilt)
            )
        }
        state.runNailsHammered = min(Int.max / 4, state.runNailsHammered)

        // Same share of the current job.
        guard state.currentJobProgress > 0, let job = GameCatalog.activeJob(at: state.currentJobIndex) else { return }
        let fraction = Double(state.currentJobProgress)
            / legacyNailsRequired(jobIndex: state.currentJobIndex, schema: schema)
        let rescaled = Int((min(1, fraction) * Double(job.nailsRequired)).rounded())
        state.currentJobProgress = min(job.nailsRequired - 1, max(1, rescaled))
    }
}
