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
        rewardRoll: Double
    ) -> GoldenNailSpawn? {
        pruneExpired(now: now)
        guard activeNail == nil else { return nil }
        guard now >= nextSpawnAt else { return nil }

        let kind: GoldenNailRewardKind = rewardRoll < Phase3Catalog.foremanRushChance
            ? .foremanRush
            : .builderBucksBurst
        let burst = kind == .builderBucksBurst
            ? Phase3Catalog.goldenNailBurstAmount(jobReward: jobReward)
            : 0
        let spawn = GoldenNailSpawn(
            spawnedAt: now,
            expiresAt: now.addingTimeInterval(Phase3Catalog.goldenNailCatchWindow),
            rewardKind: kind,
            burstBuilderBucks: burst
        )
        activeNail = spawn
        // Schedule the next attempt after the catch window so misses stay pure upside.
        let interval = Phase3Catalog.goldenNailInterval(luckyRank: luckyRank, roll: intervalRoll)
        nextSpawnAt = spawn.expiresAt.addingTimeInterval(interval)
        return spawn
    }

    /// Claims the active Golden Nail if still within the catch window.
    mutating func claim(
        now: Date,
        luckyRank: Int
    ) -> GoldenNailClaimResult? {
        pruneExpired(now: now)
        guard let nail = activeNail, now < nail.expiresAt else {
            activeNail = nil
            return nil
        }
        activeNail = nil

        switch nail.rewardKind {
        case .foremanRush:
            let duration = Phase3Catalog.foremanRushDuration(luckyRank: luckyRank)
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
