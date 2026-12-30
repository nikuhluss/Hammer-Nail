//
//  ActiveEventEngine.swift
//  Hammer + Nail
//
//  Pure timing rules for Golden Nail spawns and Foreman Rush — unit-tested.
//

import Foundation

/// Tracks when the next Golden Nail may appear and the live catch window.
struct ActiveEventEngine: Equatable {
    /// Earliest time another Golden Nail may spawn.
    var nextSpawnAt: Date
    /// Currently visible Golden Nail, if any.
    var activeNail: GoldenNailSpawn?
    /// Active Foreman Rush, if any.
    var foremanRush: ForemanRushState?

    static func fresh(now: Date = Date(), luckyRank: Int = 0, roll: Double = 0.5) -> ActiveEventEngine {
        let interval = Phase3Catalog.goldenNailInterval(luckyRank: luckyRank, roll: roll)
        return ActiveEventEngine(
            nextSpawnAt: now.addingTimeInterval(interval),
            activeNail: nil,
            foremanRush: nil
        )
    }

    /// Clears an expired nail and refreshes Foreman Rush expiry.
    mutating func pruneExpired(now: Date) {
        if let nail = activeNail, now >= nail.expiresAt {
            activeNail = nil
        }
        if let rush = foremanRush, now >= rush.endsAt {
            foremanRush = nil
        }
    }

    /// Spawns a Golden Nail when the schedule allows and nothing is already up.
    /// Missing a nail never penalizes — it simply expires.
    @discardableResult
    mutating func considerSpawn(
        now: Date,
        luckyRank: Int,
        jobReward: Int,
        intervalRoll: Double,
        rewardRoll: Double,
        intervalFactor: Double = 1,
        windowFactor: Double = 1
    ) -> GoldenNailSpawn? {
        pruneExpired(now: now)
        guard activeNail == nil else { return nil }
        guard now >= nextSpawnAt else { return nil }

        let spawned = spawn(now: now, jobReward: jobReward, rewardRoll: rewardRoll, windowFactor: windowFactor)
        // Schedule the next attempt after the catch window so misses stay pure upside.
        let interval = Phase3Catalog.goldenNailInterval(luckyRank: luckyRank, roll: intervalRoll) * intervalFactor
        nextSpawnAt = spawned.expiresAt.addingTimeInterval(interval)
        return spawned
    }

    /// Puts a Golden Nail up right away, without touching the schedule.
    @discardableResult
    mutating func spawn(now: Date, jobReward: Int, rewardRoll: Double, windowFactor: Double = 1) -> GoldenNailSpawn {
        let kind: GoldenNailRewardKind = rewardRoll < Phase3Catalog.foremanRushChance
            ? .foremanRush
            : .builderBucksBurst
        let spawn = GoldenNailSpawn(
            spawnedAt: now,
            expiresAt: now.addingTimeInterval(Phase3Catalog.goldenNailCatchWindow * windowFactor),
            rewardKind: kind,
            burstBuilderBucks: kind == .builderBucksBurst
                ? Phase3Catalog.goldenNailBurstAmount(jobReward: jobReward)
                : 0
        )
        activeNail = spawn
        return spawn
    }

    /// Claims the active Golden Nail if still within the catch window.
    mutating func claim(
        now: Date,
        luckyRank: Int,
        durationFactor: Double = 1
    ) -> GoldenNailClaimResult? {
        pruneExpired(now: now)
        guard let nail = activeNail, now < nail.expiresAt else {
            activeNail = nil
            return nil
        }
        activeNail = nil

        switch nail.rewardKind {
        case .foremanRush:
            let duration = Phase3Catalog.foremanRushDuration(luckyRank: luckyRank) * durationFactor
            let ends = now.addingTimeInterval(duration)
            foremanRush = ForemanRushState(
                endsAt: ends,
                multiplier: Phase3Catalog.foremanRushMultiplier
            )
            return .foremanRush(duration: duration, multiplier: Phase3Catalog.foremanRushMultiplier)
        case .builderBucksBurst:
            return .builderBucksBurst(amount: nail.burstBuilderBucks)
        }
    }

    var isForemanRushActive: Bool {
        guard let rush = foremanRush else { return false }
        return Date() < rush.endsAt
    }

    func foremanRushMultiplier(at now: Date = Date()) -> Double {
        guard let rush = foremanRush, now < rush.endsAt else { return 1.0 }
        return rush.multiplier
    }

    func foremanRushRemaining(at now: Date = Date()) -> TimeInterval {
        guard let rush = foremanRush else { return 0 }
        return max(0, rush.endsAt.timeIntervalSince(now))
    }
}
