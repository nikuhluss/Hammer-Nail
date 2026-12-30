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
    /// Length of the sweet-spot window after return (before Blueprint Perks).
    static let windowDuration: TimeInterval = 0.14

    private(set) var lastManualHitTime: Date?

    /// Marks a manual hit so the next tap can land in the sweet spot.
    mutating func markManualHit(at date: Date = Date()) {
        lastManualHitTime = date
    }

    /// True when `date` falls in the return sweet-spot window after the previous manual hit.
    func isInSweetSpot(
        at date: Date = Date(),
        windowDuration: TimeInterval = PerfectStrikeTiming.windowDuration
    ) -> Bool {
        guard let last = lastManualHitTime else { return false }
        let elapsed = date.timeIntervalSince(last)
        return elapsed >= Self.returnCompleteDelay
            && elapsed <= Self.returnCompleteDelay + windowDuration
    }

    /// Modest bonus nails for a perfect strike (never zero so the cue feels rewarding).
    static func bonusNails(for nailsPerHit: Int, bonusFraction: Double = 0.5) -> Int {
        max(1, Int((Double(max(nailsPerHit, 1)) * max(0, bonusFraction)).rounded(.up)))
    }
}

struct HitResolution: Equatable {
    let nailsAdded: Int
    let jobsCompleted: [JobDefinition]
    let builderBucksEarned: Int
    let wasPerfectStrike: Bool
    let usedPowerSwing: Bool
    /// Nails shown on the floating `+N` (includes perfect bonus).
    let displayNails: Int

    init(from result: HammerResult, wasPerfectStrike: Bool, displayNails: Int) {
        nailsAdded = result.nailsAdded
        jobsCompleted = result.jobsCompleted
        builderBucksEarned = result.builderBucksEarned
        self.wasPerfectStrike = wasPerfectStrike
        usedPowerSwing = result.usedPowerSwing
        // A Power Swing multiplies the whole hit, so show what it really drove.
        self.displayNails = result.usedPowerSwing ? result.nailsAdded : displayNails
    }
}

/// Pure hit scoring used by the main screen — every call scores; animation never gates hits.
enum GameplayHitScoring {
    /// Manual / scene tap / hammer button. May award a perfect-strike bonus + tap-assist synergy.
    static func resolveManualHit(
        model: GameModel,
        timing: inout PerfectStrikeTiming,
        now: Date = Date()
    ) -> HitResolution {
        let perfect = timing.isInSweetSpot(at: now, windowDuration: model.perfectStrikeWindowDuration)
        let perfectBonus = perfect
            ? PerfectStrikeTiming.bonusNails(
                for: model.nailsPerHit,
                bonusFraction: model.perfectStrikeBonusFraction
            )
            : 0
        let tapAssist = model.tapAssistBonusNails
        let extra = perfectBonus + tapAssist
        let display = model.nailsPerHit + extra
        let result = model.hammer(extraNails: extra)
        timing.markManualHit(at: now)
        return HitResolution(from: result, wasPerfectStrike: perfect, displayNails: display)
    }

    /// Hold-to-hammer ticks — always score, never require / award perfect timing.
    /// Tap-assist still applies so Nail Gun synergy rewards hold players too.
    static func resolveHoldTick(model: GameModel) -> HitResolution {
        let tapAssist = model.tapAssistBonusNails
        let display = model.nailsPerHit + tapAssist
        let result = model.hammer(extraNails: tapAssist)
        return HitResolution(from: result, wasPerfectStrike: false, displayNails: display)
    }
}
