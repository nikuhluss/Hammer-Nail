//
//  PerfectStrikeTiming.swift
//  Hammer + Nail
//
//  Optional rhythm window: tap as the previous swing returns for a modest bonus.
//  Hold-to-hammer / idle players never need this — it only rewards well-timed taps.
//

import Foundation

struct PerfectStrikeTiming: Equatable {
    /// Delay from a scored hit until the swing has returned to rest.
    static let returnCompleteDelay: TimeInterval = 0.11
    /// Length of the sweet-spot window after return.
    static let windowDuration: TimeInterval = 0.14

    private(set) var lastManualHitTime: Date?

    /// Marks a manual hit so the next tap can land in the sweet spot.
    mutating func markManualHit(at date: Date = Date()) {
        lastManualHitTime = date
    }

    /// True when `date` falls in the return sweet-spot window after the previous manual hit.
    func isInSweetSpot(at date: Date = Date()) -> Bool {
        guard let last = lastManualHitTime else { return false }
        let elapsed = date.timeIntervalSince(last)
        return elapsed >= Self.returnCompleteDelay
            && elapsed <= Self.returnCompleteDelay + Self.windowDuration
    }

    /// Modest bonus nails for a perfect strike (never zero so the cue feels rewarding).
    static func bonusNails(for nailsPerHit: Int) -> Int {
        max(1, Int((Double(max(nailsPerHit, 1)) * 0.5).rounded(.up)))
    }
}

struct HitResolution: Equatable {
    let nailsAdded: Int
    let jobsCompleted: [JobDefinition]
    let builderBucksEarned: Int
    let wasPerfectStrike: Bool
    /// Nails shown on the floating `+N` (includes perfect bonus).
    let displayNails: Int

    init(from result: HammerResult, wasPerfectStrike: Bool, displayNails: Int) {
        nailsAdded = result.nailsAdded
        jobsCompleted = result.jobsCompleted
        builderBucksEarned = result.builderBucksEarned
        self.wasPerfectStrike = wasPerfectStrike
        self.displayNails = displayNails
    }
}

/// Pure hit scoring used by the main screen — every call scores; animation never gates hits.
enum GameplayHitScoring {
    /// Manual / scene tap / hammer button. May award a perfect-strike bonus.
    static func resolveManualHit(
        model: GameModel,
        timing: inout PerfectStrikeTiming,
        now: Date = Date()
    ) -> HitResolution {
        let perfect = timing.isInSweetSpot(at: now)
        let bonus = perfect ? PerfectStrikeTiming.bonusNails(for: model.nailsPerHit) : 0
        let display = model.nailsPerHit + bonus
        let result = model.hammer(extraNails: bonus)
        timing.markManualHit(at: now)
        return HitResolution(from: result, wasPerfectStrike: perfect, displayNails: display)
    }

    /// Hold-to-hammer ticks — always score, never require / award perfect timing.
    static func resolveHoldTick(model: GameModel) -> HitResolution {
        let display = model.nailsPerHit
        let result = model.hammer()
        return HitResolution(from: result, wasPerfectStrike: false, displayNails: display)
    }
}
