//
//  EconomyMigration.swift
//  Hammer + Nail
//
//  One-time move of older saves to the v7 economy, where nails pay Builder Bucks directly.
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

    /// Blueprints a renovation would have paid under the save's own rules.
    static func legacyPendingBlueprints(jobIndex: Int, runNails: Int, schema: Int) -> Int {
        guard jobIndex >= jobsV6.count else { return 0 }
        let divisor = schema < 5 ? 100_000.0 : 2_000_000.0
        return 6 + (jobIndex - jobsV6.count) + Int(sqrt(Double(max(0, runNails)) / divisor))
    }

    /// Blueprint price of every tree node that no longer exists.
    static let retiredNodeCosts: [String: Int] = [
        "powerSwings": 3, "deepPockets": 6, "secondWind": 10, "nightShift": 8,
        "crossTraining": 8, "crossTrainingII": 12, "labelMaker": 2,
        "keptTool": 6, "keptToolII": 15, "keptToolIII": 30,
        "shopDog": 5, "fetch": 8, "seasonCalendar": 6, "peakSeason": 12,
        "freshPaint": 2, "fineFinishes": 4,
    ]

    static let retiredSynergyCosts: [String: Int] = [
        "apprenticeFraming": 750, "nailgunTapAssist": 1_500, "pneumaticCrane": 12_000,
    ]

    static func migrate(_ state: inout GameState, from schema: Int) {
        // Refund what was spent on features that are gone.
        state.blueprints += Set(state.unlockedSkillNodeIDs).reduce(0) { $0 + (retiredNodeCosts[$1] ?? 0) }
        state.totalBlueprintsEarned = max(state.totalBlueprintsEarned, state.blueprints)
        let synergyRefund = Set(state.retiredSynergyIDs).reduce(0) { $0 + (retiredSynergyCosts[$1] ?? 0) }
        let bucks = state.builderBucks.addingReportingOverflow(synergyRefund)
        state.builderBucks = bucks.overflow ? Int.max : bucks.partialValue
        state.retiredSynergyIDs = []

        // Whatever the player could renovate for yesterday, they still can today.
        let pending = min(2_000, legacyPendingBlueprints(
            jobIndex: state.currentJobIndex, runNails: state.runNailsHammered, schema: schema
        ))
        state.runNailsHammered = min(
            Int.max / 4, max(state.runNailsHammered, GameCatalog.runNails(forBlueprints: pending))
        )

        // Same share of the current job.
        guard state.currentJobProgress > 0, let job = GameCatalog.activeJob(at: state.currentJobIndex) else { return }
        let fraction = Double(state.currentJobProgress)
            / legacyNailsRequired(jobIndex: state.currentJobIndex, schema: schema)
        let rescaled = Int((min(1, fraction) * Double(job.nailsRequired)).rounded())
        state.currentJobProgress = min(job.nailsRequired - 1, max(1, rescaled))
    }
}
