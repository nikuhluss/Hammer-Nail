//
//  SaveTiers.swift
//  Hammer + Nail
//
//  Says which part of the save each field belongs to. A renovation clears the
//  run tier and nothing else; only a wipe clears the rest. Screen preferences
//  live outside the save, in `PlayerFeedbackPreferences`.
//

import Foundation

enum SaveTier: Equatable {
    /// Cleared by a Blueprint Renovation.
    case run
    /// Kept for good. Cleared only by wiping the save.
    case meta
    /// Real purchases. Kept even through a wipe.
    case paid
    /// Bookkeeping about the save file itself.
    case envelope
}

extension GameState {
    /// Exhaustive on purpose: a new saved field won't compile until it is given a tier.
    static func tier(of key: CodingKeys) -> SaveTier {
        switch key {
        case .runNailsHammered, .builderBucks, .currentJobIndex, .currentJobProgress, .helperCounts,
             .ownedUpgradeIDs, .activeSeason, .dogLevel, .dogTrick, .nightShiftOn, .powerSwingsOn,
             .powerCharges, .runStartedAt:
            return .run
        case .totalNailsHammered, .handleTier, .blueprints, .totalBlueprintsEarned, .renovationCount,
             .blueprintPerkRanks, .unlockedSynergies, .dailyCheckInDayKey, .dailyCheckInStreak,
             .dailyCheckInLastClaimDate, .lifetimeCompletedJobIDs, .lifetimeWorkOrdersCompleted,
             .lifetimeGoldenNailsCaught, .unlockedCosmeticIDs, .equippedNailFinishID, .equippedBoardStainID,
             .unlockedAchievementIDs, .unlockedSkillNodeIDs, .keptUpgradeIDs, .gameStartedAt, .lifetimeTaps,
             .lifetimeHandNails, .lastFetchDate:
            return .meta
        case .hasProHammer, .purchasedBuilderBucks, .creditedTransactionIDs:
            return .paid
        case .schemaVersion, .lastSaveDate, .saveEpoch:
            return .envelope
        }
    }

    /// Soft reset. Unspent purchased Builder Bucks and Kept Tools carry into the new run.
    mutating func beginNewRun(now: Date) {
        let clean = GameState.fresh(now: now)
        runNailsHammered = clean.runNailsHammered
        builderBucks = purchasedBuilderBucks
        currentJobIndex = clean.currentJobIndex
        currentJobProgress = clean.currentJobProgress
        helperCounts = clean.helperCounts
        ownedUpgradeIDs = keptUpgradeIDs
        activeSeason = clean.activeSeason
        dogLevel = clean.dogLevel
        dogTrick = clean.dogTrick
        nightShiftOn = clean.nightShiftOn
        powerSwingsOn = clean.powerSwingsOn
        powerCharges = clean.powerCharges
        runStartedAt = now
    }

    /// Hard reset. Everything goes except what the player paid real money for.
    func wiped(now: Date = Date()) -> GameState {
        var clean = GameState.fresh(now: now)
        clean.keepPurchases(from: self)
        clean.saveEpoch = Self.nextEpoch(after: saveEpoch, now: now)
        return clean
    }

    /// The state to play after importing `self` over `current`.
    func imported(over current: GameState, now: Date = Date()) -> GameState {
        var state = self
        state.keepPurchases(from: current)
        state.saveEpoch = Self.nextEpoch(after: max(saveEpoch, current.saveEpoch), now: now)
        // Time between the export and now is not time away.
        state.lastSaveDate = now
        return GameState.migrated(from: state)
    }

    /// Real purchases follow the device, never the save being loaded.
    mutating func keepPurchases(from current: GameState) {
        hasProHammer = current.hasProHammer
        purchasedBuilderBucks = max(purchasedBuilderBucks, current.purchasedBuilderBucks)
        builderBucks = max(builderBucks, purchasedBuilderBucks)
        creditedTransactionIDs = Array(
            Set(creditedTransactionIDs).union(current.creditedTransactionIDs).sorted().suffix(200)
        )
    }

    /// Always newer than the save it replaces, including on another device.
    static func nextEpoch(after epoch: Int, now: Date) -> Int {
        max(epoch + 1, Int(now.timeIntervalSince1970))
    }
}
