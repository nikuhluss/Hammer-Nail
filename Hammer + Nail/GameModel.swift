//
//  GameModel.swift
//  Hammer + Nail
//
//  Saved game state and pure rules for the idle clicker loop.
//

import Foundation

struct OfflineProgressSummary: Equatable {
    let secondsAway: TimeInterval
    let cappedSeconds: TimeInterval
    let nailsEarned: Int
    let builderBucksEarned: Int
    let jobsCompleted: Int
    /// Names of main jobs / Work Orders finished while away (capped for UI).
    let completedJobNames: [String]

    /// Combines two absences the player hasn't seen a report for yet.
    func merged(with later: OfflineProgressSummary) -> OfflineProgressSummary {
        OfflineProgressSummary(
            secondsAway: secondsAway + later.secondsAway,
            cappedSeconds: cappedSeconds + later.cappedSeconds,
            nailsEarned: nailsEarned + later.nailsEarned,
            builderBucksEarned: builderBucksEarned + later.builderBucksEarned,
            jobsCompleted: jobsCompleted + later.jobsCompleted,
            completedJobNames: Array((completedJobNames + later.completedJobNames).prefix(8))
        )
    }
}

struct HammerResult: Equatable {
    let nailsAdded: Int
    let jobsCompleted: [JobDefinition]
    let builderBucksEarned: Int
    /// True when Power Swing charges boosted this swing.
    var usedPowerSwing = false

    static let none = HammerResult(nailsAdded: 0, jobsCompleted: [], builderBucksEarned: 0)
}

struct PurchaseResult: Equatable {
    let success: Bool
    let message: String
}

struct RenovationResult: Equatable {
    let success: Bool
    let message: String
    let blueprintsEarned: Int
}

struct GameState: Codable, Equatable {
    /// Bump when adding/renaming persisted fields. Load path migrates older payloads.
    /// v1 → v2: Phase 2 fields (blueprints, run nails, work-order-ready job board).
    /// v2 → v3: Phase 3 fields (perk ranks, synergies, daily check-in, lifetime blueprints).
    /// v3 → v4: Phase 4 fields (trophy shelf, earnable cosmetics, achievement unlocks, Golden Nail lifetime).
    /// v4 → v5: same fields; rescales job progress and run nails for the longer pacing curve.
    /// v5 → v6: regular upgrades, the Blueprint tree, Shop Dog, seasons, Power Swings, lifetime tap counters.
    static let currentSchemaVersion = 6

    var schemaVersion: Int
    var totalNailsHammered: Int
    /// Nails driven since the last Blueprint Renovation (or since first install).
    var runNailsHammered: Int
    var builderBucks: Int
    /// Part of `builderBucks` that came from Supply Crates and hasn't been spent. Survives renovation.
    var purchasedBuilderBucks: Int
    var currentJobIndex: Int
    var currentJobProgress: Int
    /// 0 = Basic Grip; higher values are Journeyman handle tiers.
    var handleTier: Int
    var helperCounts: [String: Int]
    var lastSaveDate: Date
    var hasProHammer: Bool
    /// Finished StoreKit transaction IDs already credited (consumables).
    var creditedTransactionIDs: [String]
    /// Unspent Blueprints — spend these on the Blueprint Perk Tree.
    var blueprints: Int
    /// Lifetime Blueprints ever earned from Renovation. Powers the flat +10% production bonus
    /// so spending on perks never reduces that prestige multiplier.
    var totalBlueprintsEarned: Int
    /// How many times the player has completed Blueprint Renovation.
    var renovationCount: Int
    /// Blueprint Perk Tree ranks keyed by `BlueprintPerkID.rawValue`.
    var blueprintPerkRanks: [String: Int]
    /// Purchased Crew Synergy IDs (`CrewSynergyID.rawValue`).
    var unlockedSynergies: [String]
    /// Calendar day key (yyyy-MM-dd) of the last Daily Jobsite Bonus claim.
    var dailyCheckInDayKey: String?
    /// Current consecutive-day streak (1...7 after a claim).
    var dailyCheckInStreak: Int
    /// Wall-clock time of last claim — rejects clock jumps into the past after claiming.
    var dailyCheckInLastClaimDate: Date?
    /// Main job IDs finished at least once — persists across Blueprint Renovation (Trophy Shelf).
    var lifetimeCompletedJobIDs: [String]
    /// Lifetime Work Orders finished (for trophy plaque + achievements).
    var lifetimeWorkOrdersCompleted: Int
    /// Lifetime Golden Nails caught (cosmetic unlocks + achievements).
    var lifetimeGoldenNailsCaught: Int
    /// Earnable cosmetic IDs the player has unlocked.
    var unlockedCosmeticIDs: [String]
    /// Equipped nail finish cosmetic ID.
    var equippedNailFinishID: String
    /// Equipped board stain cosmetic ID (`stain.natural` = chapter wood).
    var equippedBoardStainID: String
    /// In-app / Game Center achievement IDs already unlocked (`AchievementID.rawValue`).
    var unlockedAchievementIDs: [String]

    // MARK: Run state added in v6 (cleared by a renovation)

    /// Regular upgrades owned this run (`UpgradeDefinition.id`).
    var ownedUpgradeIDs: [String] = []
    var activeSeason: Season?
    var dogLevel: Int = 0
    var dogTrick: DogTrick?
    var nightShiftOn: Bool = false
    var powerSwingsOn: Bool = false
    var powerCharges: Double = 0
    var runStartedAt: Date

    // MARK: Permanent state added in v6

    /// One-time Blueprint tree nodes (`SkillNodeID.rawValue`). Ranked nodes use `blueprintPerkRanks`.
    var unlockedSkillNodeIDs: [String] = []
    /// Upgrades placed in Kept Tool slots.
    var keptUpgradeIDs: [String] = []
    var gameStartedAt: Date
    var lifetimeTaps: Int = 0
    var lifetimeHandNails: Int = 0
    var lastFetchDate: Date?
    /// Raised by a wipe or an import, so an older iCloud copy can't bring the replaced game back.
    var saveEpoch: Int = 0

    /// Sum of all hired helpers (crew size).
    var totalCrewOwned: Int {
        helperCounts.values.reduce(0, +)
    }

    static func fresh(now: Date = Date()) -> GameState {
        GameState(
            schemaVersion: currentSchemaVersion,
            totalNailsHammered: 0,
            runNailsHammered: 0,
            builderBucks: 0,
            purchasedBuilderBucks: 0,
            currentJobIndex: 0,
            currentJobProgress: 0,
            handleTier: 0,
            helperCounts: Dictionary(uniqueKeysWithValues: GameCatalog.helpers.map { ($0.id, 0) }),
            lastSaveDate: now,
            hasProHammer: false,
            creditedTransactionIDs: [],
            blueprints: 0,
            totalBlueprintsEarned: 0,
            renovationCount: 0,
            blueprintPerkRanks: [:],
            unlockedSynergies: [],
            dailyCheckInDayKey: nil,
            dailyCheckInStreak: 0,
            dailyCheckInLastClaimDate: nil,
            lifetimeCompletedJobIDs: [],
            lifetimeWorkOrdersCompleted: 0,
            lifetimeGoldenNailsCaught: 0,
            unlockedCosmeticIDs: [
                EarnableCosmeticCatalog.defaultNailFinishID,
                EarnableCosmeticCatalog.defaultBoardStainID
            ],
            equippedNailFinishID: EarnableCosmeticCatalog.defaultNailFinishID,
            equippedBoardStainID: EarnableCosmeticCatalog.defaultBoardStainID,
            unlockedAchievementIDs: []
        )
    }

    /// Normalizes values after decode so older or partially bad saves remain playable.
    static func migrated(from raw: GameState) -> GameState {
        var state = raw
        let previousSchema = state.schemaVersion

        state.totalNailsHammered = max(0, state.totalNailsHammered)
        state.builderBucks = max(0, state.builderBucks)
        state.purchasedBuilderBucks = min(max(0, state.purchasedBuilderBucks), state.builderBucks)
        state.currentJobIndex = max(0, state.currentJobIndex)
        state.currentJobProgress = max(0, state.currentJobProgress)
        state.handleTier = max(0, min(state.handleTier, GameCatalog.handles.count - 1))
        state.blueprints = max(0, state.blueprints)
        state.renovationCount = max(0, state.renovationCount)
        state.dailyCheckInStreak = max(0, min(state.dailyCheckInStreak, Phase3Catalog.dailyMaxStreakDay))

        // v1 → v2: run nails default to lifetime total so mid-run prestige math stays fair.
        if previousSchema < 2 {
            if state.runNailsHammered <= 0 {
                state.runNailsHammered = state.totalNailsHammered
            }
        }
        state.runNailsHammered = max(0, state.runNailsHammered)

        // v2 → v3: lifetime blueprints start equal to unspent (nothing spent yet).
        if previousSchema < 3 {
            if state.totalBlueprintsEarned <= 0 {
                state.totalBlueprintsEarned = state.blueprints
            }
        }
        state.totalBlueprintsEarned = max(state.totalBlueprintsEarned, state.blueprints)

        // v3 → v4: infer lifetime trophy progress from current board / renovation history.
        if previousSchema < 4 {
            state.lifetimeCompletedJobIDs = Self.inferredLifetimeJobIDs(from: state)
            // Work-order count can't be recovered after renovation; use active board progress.
            if state.lifetimeWorkOrdersCompleted <= 0 {
                state.lifetimeWorkOrdersCompleted = max(0, state.currentJobIndex - GameCatalog.jobs.count)
            }
            if state.unlockedCosmeticIDs.isEmpty {
                state.unlockedCosmeticIDs = [
                    EarnableCosmeticCatalog.defaultNailFinishID,
                    EarnableCosmeticCatalog.defaultBoardStainID
                ]
            }
            if state.equippedNailFinishID.isEmpty {
                state.equippedNailFinishID = EarnableCosmeticCatalog.defaultNailFinishID
            }
            if state.equippedBoardStainID.isEmpty {
                state.equippedBoardStainID = EarnableCosmeticCatalog.defaultBoardStainID
            }
        }

        state.lifetimeWorkOrdersCompleted = max(0, state.lifetimeWorkOrdersCompleted)
        state.lifetimeGoldenNailsCaught = max(0, state.lifetimeGoldenNailsCaught)

        // Ensure every catalog helper key exists; drop unknown helper keys gently.
        var helpers: [String: Int] = [:]
        for helper in GameCatalog.helpers {
            helpers[helper.id] = max(0, state.helperCounts[helper.id] ?? 0)
        }
        state.helperCounts = helpers

        // Normalize perk ranks to known IDs / max ranks.
        var ranks: [String: Int] = [:]
        for perk in Phase3Catalog.blueprintPerks {
            let rawRank = state.blueprintPerkRanks[perk.id.rawValue] ?? 0
            ranks[perk.id.rawValue] = max(0, min(rawRank, perk.maxRank))
        }
        state.blueprintPerkRanks = ranks

        // Keep only known synergy IDs.
        let knownSynergies = Set(Phase3Catalog.crewSynergies.map(\.id.rawValue))
        state.unlockedSynergies = Array(Set(state.unlockedSynergies.filter { knownSynergies.contains($0) })).sorted()

        // Normalize lifetime job IDs to known main chapters.
        let knownJobs = Set(GameCatalog.jobs.map(\.id))
        state.lifetimeCompletedJobIDs = Array(Set(state.lifetimeCompletedJobIDs.filter { knownJobs.contains($0) })).sorted()

        // Keep known cosmetics; always include free defaults.
        let knownCosmetics = Set(EarnableCosmeticCatalog.all.map(\.id))
        var cosmetics = Set(state.unlockedCosmeticIDs.filter { knownCosmetics.contains($0) })
        cosmetics.insert(EarnableCosmeticCatalog.defaultNailFinishID)
        cosmetics.insert(EarnableCosmeticCatalog.defaultBoardStainID)
        // Re-grant cosmetics whose unlock conditions are already met.
        for cosmetic in EarnableCosmeticCatalog.all where EarnableCosmeticCatalog.meetsUnlock(cosmetic.unlock, state: state) {
            cosmetics.insert(cosmetic.id)
        }
        state.unlockedCosmeticIDs = Array(cosmetics).sorted()

        if !knownCosmetics.contains(state.equippedNailFinishID)
            || !state.unlockedCosmeticIDs.contains(state.equippedNailFinishID) {
            state.equippedNailFinishID = EarnableCosmeticCatalog.defaultNailFinishID
        }
        if !knownCosmetics.contains(state.equippedBoardStainID)
            || !state.unlockedCosmeticIDs.contains(state.equippedBoardStainID) {
            state.equippedBoardStainID = EarnableCosmeticCatalog.defaultBoardStainID
        }

        let knownAchievements = Set(AchievementID.allCases.map(\.rawValue))
        state.unlockedAchievementIDs = Array(Set(state.unlockedAchievementIDs.filter { knownAchievements.contains($0) })).sorted()
        // On upgrade to v4 only: seal already-earned achievements so first launch after
        // update does not spam unlock toasts. Ongoing play seals via grantPending.
        if previousSchema < 4 {
            for progress in AchievementEvaluator.evaluate(state: state) where progress.current >= progress.target {
                if !state.unlockedAchievementIDs.contains(progress.id.rawValue) {
                    state.unlockedAchievementIDs.append(progress.id.rawValue)
                }
            }
            state.unlockedAchievementIDs = Array(Set(state.unlockedAchievementIDs)).sorted()
        }

        // Upgrades, tree nodes, and Kept Tools: known IDs only, no duplicates.
        state.ownedUpgradeIDs = Set(state.ownedUpgradeIDs).filter { UpgradeCatalog.upgrade(id: $0) != nil }.sorted()
        state.unlockedSkillNodeIDs = Set(state.unlockedSkillNodeIDs)
            .filter { SkillNodeID(rawValue: $0).map { SkillTreeCatalog.node($0).perk == nil } ?? false }
            .sorted()
        var kept: [String] = []
        for id in state.keptUpgradeIDs where UpgradeCatalog.upgrade(id: id) != nil && !kept.contains(id) {
            kept.append(id)
        }
        state.keptUpgradeIDs = kept
        state.dogLevel = max(0, min(state.dogLevel, ShopDog.maxLevel))
        if let trick = state.dogTrick, !ShopDog.knownTricks(level: state.dogLevel).contains(trick) {
            state.dogTrick = nil
        }
        state.powerCharges = state.powerCharges.isFinite
            ? max(0, min(state.powerCharges, Double(PowerSwings.cap(state: state))))
            : 0
        state.lifetimeTaps = max(0, state.lifetimeTaps)
        state.lifetimeHandNails = max(0, state.lifetimeHandNails)
        state.gameStartedAt = min(state.gameStartedAt, state.runStartedAt)

        // v4 → v5: keep the same share of the current job and the same pending Blueprints.
        if previousSchema < 5 {
            PacingMigration.migrate(&state)
        }

        // Bound credited TX list.
        if state.creditedTransactionIDs.count > 200 {
            state.creditedTransactionIDs = Array(state.creditedTransactionIDs.suffix(200))
        }

        state.schemaVersion = currentSchemaVersion
        return state
    }

    /// Best-effort trophy recovery for pre-v4 saves.
    private static func inferredLifetimeJobIDs(from state: GameState) -> [String] {
        var ids = Set(state.lifetimeCompletedJobIDs)
        if state.renovationCount > 0 {
            // Renovation requires finishing Mountain Cabin — all main chapters earned at least once.
            for job in GameCatalog.jobs {
                ids.insert(job.id)
            }
        } else {
            let finished = min(max(0, state.currentJobIndex), GameCatalog.jobs.count)
            for index in 0..<finished {
                ids.insert(GameCatalog.jobs[index].id)
            }
        }
        return Array(ids).sorted()
    }

    enum CodingKeys: String, CodingKey, CaseIterable {
        case schemaVersion
        case totalNailsHammered
        case runNailsHammered
        case builderBucks
        case purchasedBuilderBucks
        case currentJobIndex
        case currentJobProgress
        case handleTier
        case helperCounts
        case lastSaveDate
        case hasProHammer
        case creditedTransactionIDs
        case blueprints
        case totalBlueprintsEarned
        case renovationCount
        case blueprintPerkRanks
        case unlockedSynergies
        case dailyCheckInDayKey
        case dailyCheckInStreak
        case dailyCheckInLastClaimDate
        case lifetimeCompletedJobIDs
        case lifetimeWorkOrdersCompleted
        case lifetimeGoldenNailsCaught
        case unlockedCosmeticIDs
        case equippedNailFinishID
        case equippedBoardStainID
        case unlockedAchievementIDs
        case ownedUpgradeIDs
        case activeSeason
        case dogLevel
        case dogTrick
        case nightShiftOn
        case powerSwingsOn
        case powerCharges
        case runStartedAt
        case unlockedSkillNodeIDs
        case keptUpgradeIDs
        case gameStartedAt
        case lifetimeTaps
        case lifetimeHandNails
        case lastFetchDate
        case saveEpoch
    }

    init(
        schemaVersion: Int = GameState.currentSchemaVersion,
        totalNailsHammered: Int,
        runNailsHammered: Int = 0,
        builderBucks: Int,
        purchasedBuilderBucks: Int = 0,
        currentJobIndex: Int,
        currentJobProgress: Int,
        handleTier: Int,
        helperCounts: [String: Int],
        lastSaveDate: Date,
        hasProHammer: Bool,
        creditedTransactionIDs: [String],
        blueprints: Int = 0,
        totalBlueprintsEarned: Int = 0,
        renovationCount: Int = 0,
        blueprintPerkRanks: [String: Int] = [:],
        unlockedSynergies: [String] = [],
        dailyCheckInDayKey: String? = nil,
        dailyCheckInStreak: Int = 0,
        dailyCheckInLastClaimDate: Date? = nil,
        lifetimeCompletedJobIDs: [String] = [],
        lifetimeWorkOrdersCompleted: Int = 0,
        lifetimeGoldenNailsCaught: Int = 0,
        unlockedCosmeticIDs: [String] = [
            EarnableCosmeticCatalog.defaultNailFinishID,
            EarnableCosmeticCatalog.defaultBoardStainID
        ],
        equippedNailFinishID: String = EarnableCosmeticCatalog.defaultNailFinishID,
        equippedBoardStainID: String = EarnableCosmeticCatalog.defaultBoardStainID,
        unlockedAchievementIDs: [String] = []
    ) {
        self.schemaVersion = schemaVersion
        self.totalNailsHammered = totalNailsHammered
        self.runNailsHammered = runNailsHammered
        self.builderBucks = builderBucks
        self.purchasedBuilderBucks = purchasedBuilderBucks
        self.currentJobIndex = currentJobIndex
        self.currentJobProgress = currentJobProgress
        self.handleTier = handleTier
        self.helperCounts = helperCounts
        self.lastSaveDate = lastSaveDate
        self.hasProHammer = hasProHammer
        self.creditedTransactionIDs = creditedTransactionIDs
        self.blueprints = blueprints
        self.totalBlueprintsEarned = totalBlueprintsEarned
        self.renovationCount = renovationCount
        self.blueprintPerkRanks = blueprintPerkRanks
        self.unlockedSynergies = unlockedSynergies
        self.dailyCheckInDayKey = dailyCheckInDayKey
        self.dailyCheckInStreak = dailyCheckInStreak
        self.dailyCheckInLastClaimDate = dailyCheckInLastClaimDate
        self.lifetimeCompletedJobIDs = lifetimeCompletedJobIDs
        self.lifetimeWorkOrdersCompleted = lifetimeWorkOrdersCompleted
        self.lifetimeGoldenNailsCaught = lifetimeGoldenNailsCaught
        self.unlockedCosmeticIDs = unlockedCosmeticIDs
        self.equippedNailFinishID = equippedNailFinishID
        self.equippedBoardStainID = equippedBoardStainID
        self.unlockedAchievementIDs = unlockedAchievementIDs
        self.runStartedAt = lastSaveDate
        self.gameStartedAt = lastSaveDate
    }

    /// Tolerant decode: missing fields use safe defaults so schema additions don't wipe progress.
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        schemaVersion = try container.decodeIfPresent(Int.self, forKey: .schemaVersion) ?? 0
        totalNailsHammered = try container.decodeIfPresent(Int.self, forKey: .totalNailsHammered) ?? 0
        runNailsHammered = try container.decodeIfPresent(Int.self, forKey: .runNailsHammered) ?? 0
        builderBucks = try container.decodeIfPresent(Int.self, forKey: .builderBucks) ?? 0
        currentJobIndex = try container.decodeIfPresent(Int.self, forKey: .currentJobIndex) ?? 0
        currentJobProgress = try container.decodeIfPresent(Int.self, forKey: .currentJobProgress) ?? 0
        handleTier = try container.decodeIfPresent(Int.self, forKey: .handleTier) ?? 0
        helperCounts = try container.decodeIfPresent([String: Int].self, forKey: .helperCounts) ?? [:]
        lastSaveDate = try container.decodeIfPresent(Date.self, forKey: .lastSaveDate) ?? Date()
        hasProHammer = try container.decodeIfPresent(Bool.self, forKey: .hasProHammer) ?? false
        creditedTransactionIDs = try container.decodeIfPresent([String].self, forKey: .creditedTransactionIDs) ?? []
        blueprints = try container.decodeIfPresent(Int.self, forKey: .blueprints) ?? 0
        renovationCount = try container.decodeIfPresent(Int.self, forKey: .renovationCount) ?? 0
        purchasedBuilderBucks = try container.decodeIfPresent(Int.self, forKey: .purchasedBuilderBucks)
            ?? Self.estimatedPurchasedBuilderBucks(balance: builderBucks, crateCount: creditedTransactionIDs.count)
        totalBlueprintsEarned = try container.decodeIfPresent(Int.self, forKey: .totalBlueprintsEarned) ?? 0
        blueprintPerkRanks = try container.decodeIfPresent([String: Int].self, forKey: .blueprintPerkRanks) ?? [:]
        unlockedSynergies = try container.decodeIfPresent([String].self, forKey: .unlockedSynergies) ?? []
        dailyCheckInDayKey = try container.decodeIfPresent(String.self, forKey: .dailyCheckInDayKey)
        dailyCheckInStreak = try container.decodeIfPresent(Int.self, forKey: .dailyCheckInStreak) ?? 0
        dailyCheckInLastClaimDate = try container.decodeIfPresent(Date.self, forKey: .dailyCheckInLastClaimDate)
        lifetimeCompletedJobIDs = try container.decodeIfPresent([String].self, forKey: .lifetimeCompletedJobIDs) ?? []
        lifetimeWorkOrdersCompleted = try container.decodeIfPresent(Int.self, forKey: .lifetimeWorkOrdersCompleted) ?? 0
        lifetimeGoldenNailsCaught = try container.decodeIfPresent(Int.self, forKey: .lifetimeGoldenNailsCaught) ?? 0
        unlockedCosmeticIDs = try container.decodeIfPresent([String].self, forKey: .unlockedCosmeticIDs) ?? []
        equippedNailFinishID = try container.decodeIfPresent(String.self, forKey: .equippedNailFinishID)
            ?? EarnableCosmeticCatalog.defaultNailFinishID
        equippedBoardStainID = try container.decodeIfPresent(String.self, forKey: .equippedBoardStainID)
            ?? EarnableCosmeticCatalog.defaultBoardStainID
        unlockedAchievementIDs = try container.decodeIfPresent([String].self, forKey: .unlockedAchievementIDs) ?? []
        ownedUpgradeIDs = try container.decodeIfPresent([String].self, forKey: .ownedUpgradeIDs) ?? []
        activeSeason = try container.decodeIfPresent(String.self, forKey: .activeSeason).flatMap(Season.init(rawValue:))
        dogLevel = try container.decodeIfPresent(Int.self, forKey: .dogLevel) ?? 0
        dogTrick = try container.decodeIfPresent(String.self, forKey: .dogTrick).flatMap(DogTrick.init(rawValue:))
        nightShiftOn = try container.decodeIfPresent(Bool.self, forKey: .nightShiftOn) ?? false
        powerSwingsOn = try container.decodeIfPresent(Bool.self, forKey: .powerSwingsOn) ?? false
        powerCharges = try container.decodeIfPresent(Double.self, forKey: .powerCharges) ?? 0
        runStartedAt = try container.decodeIfPresent(Date.self, forKey: .runStartedAt) ?? lastSaveDate
        unlockedSkillNodeIDs = try container.decodeIfPresent([String].self, forKey: .unlockedSkillNodeIDs) ?? []
        keptUpgradeIDs = try container.decodeIfPresent([String].self, forKey: .keptUpgradeIDs) ?? []
        gameStartedAt = try container.decodeIfPresent(Date.self, forKey: .gameStartedAt) ?? lastSaveDate
        lifetimeTaps = try container.decodeIfPresent(Int.self, forKey: .lifetimeTaps) ?? 0
        lifetimeHandNails = try container.decodeIfPresent(Int.self, forKey: .lifetimeHandNails) ?? 0
        lastFetchDate = try container.decodeIfPresent(Date.self, forKey: .lastFetchDate)
        saveEpoch = try container.decodeIfPresent(Int.self, forKey: .saveEpoch) ?? 0
    }

    /// Older saves record that crates were bought but not which size. Assume the largest, so a
    /// paying player never loses purchased Builder Bucks.
    private static func estimatedPurchasedBuilderBucks(balance: Int, crateCount: Int) -> Int {
        let largestCrate = GameCatalog.crateBuilderBucks.values.max() ?? 0
        return min(max(0, balance), crateCount * largestCrate)
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(schemaVersion, forKey: .schemaVersion)
        try container.encode(totalNailsHammered, forKey: .totalNailsHammered)
        try container.encode(runNailsHammered, forKey: .runNailsHammered)
        try container.encode(builderBucks, forKey: .builderBucks)
        try container.encode(purchasedBuilderBucks, forKey: .purchasedBuilderBucks)
        try container.encode(currentJobIndex, forKey: .currentJobIndex)
        try container.encode(currentJobProgress, forKey: .currentJobProgress)
        try container.encode(handleTier, forKey: .handleTier)
        try container.encode(helperCounts, forKey: .helperCounts)
        try container.encode(lastSaveDate, forKey: .lastSaveDate)
        try container.encode(hasProHammer, forKey: .hasProHammer)
        try container.encode(creditedTransactionIDs, forKey: .creditedTransactionIDs)
        try container.encode(blueprints, forKey: .blueprints)
        try container.encode(totalBlueprintsEarned, forKey: .totalBlueprintsEarned)
        try container.encode(renovationCount, forKey: .renovationCount)
        try container.encode(blueprintPerkRanks, forKey: .blueprintPerkRanks)
        try container.encode(unlockedSynergies, forKey: .unlockedSynergies)
        try container.encodeIfPresent(dailyCheckInDayKey, forKey: .dailyCheckInDayKey)
        try container.encode(dailyCheckInStreak, forKey: .dailyCheckInStreak)
        try container.encodeIfPresent(dailyCheckInLastClaimDate, forKey: .dailyCheckInLastClaimDate)
        try container.encode(lifetimeCompletedJobIDs, forKey: .lifetimeCompletedJobIDs)
        try container.encode(lifetimeWorkOrdersCompleted, forKey: .lifetimeWorkOrdersCompleted)
        try container.encode(lifetimeGoldenNailsCaught, forKey: .lifetimeGoldenNailsCaught)
        try container.encode(unlockedCosmeticIDs, forKey: .unlockedCosmeticIDs)
        try container.encode(equippedNailFinishID, forKey: .equippedNailFinishID)
        try container.encode(equippedBoardStainID, forKey: .equippedBoardStainID)
        try container.encode(unlockedAchievementIDs, forKey: .unlockedAchievementIDs)
        try container.encode(ownedUpgradeIDs, forKey: .ownedUpgradeIDs)
        try container.encodeIfPresent(activeSeason, forKey: .activeSeason)
        try container.encode(dogLevel, forKey: .dogLevel)
        try container.encodeIfPresent(dogTrick, forKey: .dogTrick)
        try container.encode(nightShiftOn, forKey: .nightShiftOn)
        try container.encode(powerSwingsOn, forKey: .powerSwingsOn)
        try container.encode(powerCharges, forKey: .powerCharges)
        try container.encode(runStartedAt, forKey: .runStartedAt)
        try container.encode(unlockedSkillNodeIDs, forKey: .unlockedSkillNodeIDs)
        try container.encode(keptUpgradeIDs, forKey: .keptUpgradeIDs)
        try container.encode(gameStartedAt, forKey: .gameStartedAt)
        try container.encode(lifetimeTaps, forKey: .lifetimeTaps)
        try container.encode(lifetimeHandNails, forKey: .lifetimeHandNails)
        try container.encodeIfPresent(lastFetchDate, forKey: .lastFetchDate)
        try container.encode(saveEpoch, forKey: .saveEpoch)
    }
}

final class GameModel {
    private(set) var state: GameState {
        didSet { cachedModifiers = nil }
    }
    private var cachedModifiers: GameModifiers?
    private var nailRemainder: Double = 0
    /// Runtime-only Golden Nail / Foreman Rush tracker (not persisted).
    private(set) var activeEvents: ActiveEventEngine

    var onStateChange: (() -> Void)?
    /// Wall clock for Foreman Rush. The pacing simulation replaces it.
    var clock: () -> Date = { Date() }

    init(state: GameState = .fresh(), now: Date = Date()) {
        self.state = GameState.migrated(from: state)
        let lucky = self.state.blueprintPerkRanks[BlueprintPerkID.luckyJobsite.rawValue] ?? 0
        self.activeEvents = ActiveEventEngine.fresh(now: now, luckyRank: lucky, roll: 0.45)
    }

    // MARK: - Derived stats

    /// Flat prestige bonus from lifetime Blueprints earned (+10% each). Spending perks does not reduce this.
    var blueprintMultiplier: Double {
        GameCatalog.blueprintMultiplier(blueprints: state.totalBlueprintsEarned)
    }

    /// Every bonus the save grants, resolved once per change.
    var modifiers: GameModifiers {
        if let cachedModifiers { return cachedModifiers }
        let resolved = GameModifiers.resolve(state)
        cachedModifiers = resolved
        return resolved
    }

    var productionMultiplier: Double {
        modifiers.production * foremanRushMultiplier
    }

    var foremanRushMultiplier: Double {
        activeEvents.foremanRushMultiplier(at: clock())
    }

    var offlineCapSeconds: TimeInterval { modifiers.offlineCap }

    var offlineEfficiency: Double { modifiers.offlineEfficiency }

    var nailsPerHit: Int {
        let base = Double(GameCatalog.handle(at: state.handleTier).nailsPerHit)
        return max(1, Int((base * productionMultiplier * modifiers.swing).rounded()))
    }

    /// Nails the crew adds to each manual tap (Nail Gun Tap Assist and swing upgrades).
    var tapAssistBonusNails: Int {
        max(0, Int((nailsPerSecondBeforeForemanRush * modifiers.swingFromCrew).rounded()))
    }

    private var nailsPerSecondBeforeForemanRush: Double {
        let base = GameCatalog.helpers.reduce(0.0) { $0 + helperNailsPerSecond(id: $1.id) }
        return base * modifiers.crew * modifiers.production
    }

    var nailsPerSecond: Double {
        nailsPerSecondBeforeForemanRush * foremanRushMultiplier
    }

    /// Nails/sec for one helper type (milestones, upgrades, and synergies; no global multipliers).
    func helperNailsPerSecond(id: String) -> Double {
        guard let helper = GameCatalog.helper(id: id) else { return 0 }
        let owned = state.helperCounts[id] ?? 0
        return Double(owned) * helper.nailsPerSecond
            * GameCatalog.crewMilestoneMultiplier(owned: owned)
            * (modifiers.perHelper[id] ?? 1)
    }

    /// Nails/sec for one helper type with every multiplier, as the player sees it.
    func helperTotalNailsPerSecond(id: String) -> Double {
        helperNailsPerSecond(id: id) * modifiers.crew * productionMultiplier
    }

    /// Live synergy contribution text helpers for the Yard.
    func synergyContributionDetail(id: CrewSynergyID) -> String {
        switch id {
        case .apprenticeFraming:
            let apprentices = state.helperCounts["apprentice"] ?? 0
            let pct = Int((Double(apprentices) * Phase3Catalog.apprenticeFramingBonusPerApprentice * 100).rounded())
            let framing = helperNailsPerSecond(id: "framing")
            return "Live: +\(pct)% Framing Crew · \(ConstructionTheme.formatNailsPerSecond(framing))/s"
        case .nailgunTapAssist:
            let bonus = tapAssistBonusNails
            return "Live: +\(bonus) nails on every hammer tap"
        case .pneumaticCrane:
            let rigs = state.helperCounts["pneumatic"] ?? 0
            let pct = Int((Double(rigs) * Phase3Catalog.pneumaticCraneBonusPerRig * 100).rounded())
            let crane = helperNailsPerSecond(id: "crane")
            return "Live: +\(pct)% Crane Crew · \(ConstructionTheme.formatNailsPerSecond(crane))/s"
        }
    }

    var currentJob: JobDefinition? {
        GameCatalog.activeJob(at: state.currentJobIndex)
    }

    /// True once every main job chapter is finished (Work Orders may still be active).
    var isAllMainJobsComplete: Bool {
        state.currentJobIndex >= GameCatalog.jobs.count
    }

    /// Legacy name — true when the player has finished the main board (Work Orders unlock).
    var isAllJobsComplete: Bool {
        isAllMainJobsComplete
    }

    var isOnWorkOrder: Bool {
        GameCatalog.workOrderNumber(forJobIndex: state.currentJobIndex) != nil
    }

    var currentWoodSpecies: WoodSpecies {
        GameCatalog.woodSpecies(forJobIndex: state.currentJobIndex)
    }

    var canRenovate: Bool {
        GameCatalog.renovationPreview(
            currentJobIndex: state.currentJobIndex,
            runNailsHammered: state.runNailsHammered,
            currentBlueprints: state.blueprints,
            totalBlueprintsEarned: state.totalBlueprintsEarned
        ) != nil
    }

    var renovationPreview: BlueprintRenovationPreview? {
        GameCatalog.renovationPreview(
            currentJobIndex: state.currentJobIndex,
            runNailsHammered: state.runNailsHammered,
            currentBlueprints: state.blueprints,
            totalBlueprintsEarned: state.totalBlueprintsEarned
        )
    }

    var nextHandle: HandleDefinition? {
        let next = state.handleTier + 1
        guard next < GameCatalog.handles.count else { return nil }
        return GameCatalog.handles[next]
    }

    func blueprintPerkRank(_ id: BlueprintPerkID) -> Int {
        state.blueprintPerkRanks[id.rawValue] ?? 0
    }

    func hasSynergy(_ id: CrewSynergyID) -> Bool {
        state.unlockedSynergies.contains(id.rawValue)
    }

    var perfectStrikeBonusFraction: Double {
        Phase3Catalog.perfectStrikeBonusFraction(rank: blueprintPerkRank(.perfectStrike))
    }

    var perfectStrikeWindowDuration: TimeInterval {
        PerfectStrikeTiming.windowDuration + Phase3Catalog.perfectStrikeWindowBonus(rank: blueprintPerkRank(.perfectStrike))
    }

    // MARK: - Core actions

    @discardableResult
    func hammer(times: Int = 1, extraNails: Int = 0) -> HammerResult {
        guard times > 0 else {
            return .none
        }
        var nails = nailsPerHit * times + max(0, extraNails)
        let powered = isPowerSwingReady && state.powerCharges >= Double(times)
        if powered {
            nails *= PowerSwings.multiplier(state: state)
            state.powerCharges -= Double(times)
            // Out of charges: switch off, so new charges bank up instead of trickling away.
            if state.powerCharges < 1 { state.powerSwingsOn = false }
        }
        state.lifetimeTaps += times
        state.lifetimeHandNails += nails
        var result = applyNails(nails)
        result.usedPowerSwing = powered
        return result
    }

    var isPowerSwingReady: Bool {
        state.powerSwingsOn && state.powerCharges >= 1 && owns(.powerSwings)
    }

    func owns(_ node: SkillNodeID) -> Bool {
        SkillTreeCatalog.isOwned(node, in: state)
    }

    private func bankPowerCharges(seconds: TimeInterval) {
        guard seconds > 0, owns(.powerSwings) else { return }
        let cap = Double(PowerSwings.cap(state: state))
        guard state.powerCharges < cap else { return }
        let gained = seconds / PowerSwings.secondsPerCharge * modifiers.powerChargeRate
        state.powerCharges = min(cap, state.powerCharges + gained)
    }

    /// Applies idle production for `delta` seconds.
    @discardableResult
    func tick(delta: TimeInterval) -> HammerResult {
        bankPowerCharges(seconds: delta)
        return produce(delta: delta)
    }

    private func produce(delta: TimeInterval) -> HammerResult {
        guard delta > 0, nailsPerSecond > 0 else {
            return .none
        }
        nailRemainder += nailsPerSecond * delta
        let whole = Int(nailRemainder)
        guard whole > 0 else {
            return .none
        }
        nailRemainder -= Double(whole)
        return applyNails(whole)
    }

    @discardableResult
    func applyNails(_ amount: Int) -> HammerResult {
        guard amount > 0 else {
            return .none
        }

        var remaining = amount
        var completed: [JobDefinition] = []
        var bucks = 0

        state.totalNailsHammered += amount
        state.runNailsHammered += amount

        while remaining > 0 {
            guard let job = currentJob else {
                // Should not happen — Work Orders are unbounded — but keep nails counted.
                break
            }

            let needed = job.nailsRequired - state.currentJobProgress
            let alreadyPaid = GameCatalog.stagePaymentsEarned(for: job, progress: state.currentJobProgress)
            if remaining < needed {
                state.currentJobProgress += remaining
                remaining = 0
                let stagePay = paidOut(GameCatalog.stagePaymentsEarned(for: job, progress: state.currentJobProgress) - alreadyPaid)
                bucks += stagePay
                state.builderBucks += stagePay
            } else {
                remaining -= needed
                completed.append(job)
                let finalPay = paidOut(job.builderBucksReward - alreadyPaid)
                bucks += finalPay
                state.builderBucks += finalPay
                recordLifetimeJobCompletion(job)
                state.currentJobIndex += 1
                state.currentJobProgress = 0
            }
        }

        notify()
        return HammerResult(nailsAdded: amount, jobsCompleted: completed, builderBucksEarned: bucks)
    }

    private func paidOut(_ amount: Int) -> Int {
        modifiers.jobPay == 1 ? amount : Int((Double(amount) * modifiers.jobPay).rounded())
    }

    private func recordLifetimeJobCompletion(_ job: JobDefinition) {
        if job.id.hasPrefix("workorder-") {
            state.lifetimeWorkOrdersCompleted += 1
        } else if GameCatalog.jobs.contains(where: { $0.id == job.id }) {
            if !state.lifetimeCompletedJobIDs.contains(job.id) {
                state.lifetimeCompletedJobIDs.append(job.id)
                state.lifetimeCompletedJobIDs.sort()
            }
        }
    }

    /// Unlocks earnable cosmetics + seals newly completed achievements (no Game Center I/O).
    @discardableResult
    func grantPendingCosmeticsAndAchievements() -> (cosmetics: [EarnableCosmetic], achievements: [AchievementID]) {
        let cosmetics = EarnableCosmeticCatalog.newlyUnlocked(state: state)
        if !cosmetics.isEmpty {
            var set = Set(state.unlockedCosmeticIDs)
            for cosmetic in cosmetics {
                set.insert(cosmetic.id)
            }
            state.unlockedCosmeticIDs = Array(set).sorted()
        }
        let achievements = AchievementEvaluator.newlyCompleted(state: state)
        if !achievements.isEmpty {
            var set = Set(state.unlockedAchievementIDs)
            for id in achievements {
                set.insert(id.rawValue)
            }
            state.unlockedAchievementIDs = Array(set).sorted()
        }
        return (cosmetics, achievements)
    }

    @discardableResult
    func equipNailFinish(id: String) -> Bool {
        guard let cosmetic = EarnableCosmeticCatalog.cosmetic(id: id),
              cosmetic.kind == .nailFinish,
              EarnableCosmeticCatalog.isUnlocked(cosmetic, state: state) else {
            return false
        }
        state.equippedNailFinishID = id
        notify()
        return true
    }

    @discardableResult
    func equipBoardStain(id: String) -> Bool {
        guard let cosmetic = EarnableCosmeticCatalog.cosmetic(id: id),
              cosmetic.kind == .boardStain,
              EarnableCosmeticCatalog.isUnlocked(cosmetic, state: state) else {
            return false
        }
        state.equippedBoardStainID = id
        notify()
        return true
    }

    /// Effective board wood after optional stain override.
    var displayWoodSpecies: WoodSpecies {
        EarnableCosmeticCatalog.effectiveWoodSpecies(
            state: state,
            chapterSpecies: currentWoodSpecies
        )
    }

    // MARK: - Upgrades

    @discardableResult
    func buyNextHandle() -> PurchaseResult {
        guard let next = nextHandle else {
            return PurchaseResult(success: false, message: "You already own the Titanium Core.")
        }
        let price = upgradePrice(next.cost)
        guard state.builderBucks >= price else {
            return PurchaseResult(success: false, message: "Need \(price) Builder Bucks for \(next.name).")
        }
        spendBuilderBucks(price)
        state.handleTier += 1
        notify()
        return PurchaseResult(success: true, message: "Equipped \(next.name)! \(next.nailsPerHit) nails per hit.")
    }

    @discardableResult
    func buyHelper(id: String, quantity: HelperBuyQuantity = .one) -> PurchaseResult {
        guard let helper = GameCatalog.helper(id: id) else {
            return PurchaseResult(success: false, message: "Unknown helper.")
        }
        let owned = state.helperCounts[id] ?? 0
        let quote = helperBulkQuote(id: id, buyQuantity: quantity)
        guard quote.affordable, quote.quantity > 0 else {
            if quantity == .max {
                return PurchaseResult(success: false, message: "Need more Builder Bucks for \(helper.name).")
            }
            let label = quantity == .one ? helper.name : "\(quote.quantity)× \(helper.name)"
            return PurchaseResult(success: false, message: "Need \(quote.totalCost) Builder Bucks for \(label).")
        }

        spendBuilderBucks(quote.totalCost)
        state.helperCounts[id] = owned + quote.quantity
        let newOwned = owned + quote.quantity
        notify()
        let qtyLabel = quote.quantity == 1 ? helper.name : "\(quote.quantity)× \(helper.name)"
        return PurchaseResult(success: true, message: "Hired \(qtyLabel). Crew size: \(newOwned).")
    }

    /// Spends earned Builder Bucks before purchased ones.
    private func spendBuilderBucks(_ amount: Int) {
        state.builderBucks -= amount
        state.purchasedBuilderBucks = min(state.purchasedBuilderBucks, state.builderBucks)
    }

    func helperCost(id: String) -> Int {
        discountedHelperCost(id: id, owned: state.helperCounts[id] ?? 0)
    }

    func helperBulkQuote(id: String, buyQuantity: HelperBuyQuantity) -> HelperBulkQuote {
        let owned = state.helperCounts[id] ?? 0
        if buyQuantity == .max {
            let quantity = maxAffordableDiscountedHelpers(id: id, owned: owned, budget: state.builderBucks)
            guard quantity > 0 else {
                return HelperBulkQuote(quantity: 0, totalCost: discountedHelperCost(id: id, owned: owned), affordable: false)
            }
            let cost = discountedHelperBulkCost(id: id, owned: owned, quantity: quantity)
            return HelperBulkQuote(quantity: quantity, totalCost: cost, affordable: true)
        }
        let quantity = buyQuantity.rawValue
        let cost = discountedHelperBulkCost(id: id, owned: owned, quantity: quantity)
        return HelperBulkQuote(
            quantity: quantity,
            totalCost: cost,
            affordable: cost != Int.max && state.builderBucks >= cost
        )
    }

    // MARK: Selling

    /// Selling returns this share of what the helpers cost today.
    static let sellRefundShare = 0.25

    /// How many would go, and what they return. `affordable` is false when there are none to sell.
    func helperSellQuote(id: String, quantity: HelperBuyQuantity) -> HelperBulkQuote {
        let owned = state.helperCounts[id] ?? 0
        let count = quantity == .max ? owned : min(owned, quantity.rawValue)
        guard count > 0 else { return HelperBulkQuote(quantity: 0, totalCost: 0, affordable: false) }
        let paid = discountedHelperBulkCost(id: id, owned: owned - count, quantity: count)
        let refund = paid == Int.max ? 0 : Int(Double(paid) * Self.sellRefundShare)
        return HelperBulkQuote(quantity: count, totalCost: refund, affordable: true)
    }

    @discardableResult
    func sellHelper(id: String, quantity: HelperBuyQuantity) -> PurchaseResult {
        let quote = helperSellQuote(id: id, quantity: quantity)
        guard quote.affordable, let helper = GameCatalog.helper(id: id) else {
            return PurchaseResult(success: false, message: "Nobody to let go.")
        }
        state.helperCounts[id] = (state.helperCounts[id] ?? 0) - quote.quantity
        state.builderBucks += quote.totalCost
        notify()
        return PurchaseResult(
            success: true,
            message: "Sold \(quote.quantity)× \(helper.name) for \(quote.totalCost) Builder Bucks."
        )
    }

    private func discountedHelperCost(id: String, owned: Int) -> Int {
        let base = GameCatalog.helperCost(id: id, owned: owned)
        guard base != Int.max else { return Int.max }
        return max(1, Int((Double(base) * modifiers.helperCost).rounded()))
    }

    private func discountedHelperBulkCost(id: String, owned: Int, quantity: Int) -> Int {
        guard quantity > 0 else { return 0 }
        var total = 0
        for offset in 0..<quantity {
            let step = discountedHelperCost(id: id, owned: owned + offset)
            if step == Int.max { return Int.max }
            let next = total.addingReportingOverflow(step)
            if next.overflow { return Int.max }
            total = next.partialValue
        }
        return total
    }

    private func maxAffordableDiscountedHelpers(id: String, owned: Int, budget: Int, limit: Int = 10_000) -> Int {
        guard budget > 0 else { return 0 }
        var count = 0
        var spent = 0
        while count < limit {
            let step = discountedHelperCost(id: id, owned: owned + count)
            if step == Int.max { break }
            let next = spent.addingReportingOverflow(step)
            if next.overflow || next.partialValue > budget { break }
            spent = next.partialValue
            count += 1
        }
        return count
    }

    // MARK: - Blueprint Perk Tree

    @discardableResult
    func buyBlueprintPerkRank(_ id: BlueprintPerkID) -> PurchaseResult {
        let perk = Phase3Catalog.blueprintPerk(id: id)
        let current = blueprintPerkRank(id)
        guard current < perk.maxRank else {
            return PurchaseResult(success: false, message: "\(perk.id.displayName) is already maxed.")
        }
        let nextRank = current + 1
        guard let cost = Phase3Catalog.perkRankCost(id: id, nextRank: nextRank) else {
            return PurchaseResult(success: false, message: "Unknown perk rank.")
        }
        guard state.blueprints >= cost else {
            return PurchaseResult(
                success: false,
                message: "Need \(cost) Blueprint\(cost == 1 ? "" : "s") for \(perk.id.displayName) rank \(nextRank)."
            )
        }
        state.blueprints -= cost
        state.blueprintPerkRanks[id.rawValue] = nextRank
        var message = "\(perk.id.displayName) rank \(nextRank)/\(perk.maxRank) unlocked!"
        // Ranks bought at the start of a run pay out now, so the first purchase isn't delayed a full run.
        if id == .starterToolbox, state.renovationCount > 0, state.currentJobIndex < Phase3Catalog.starterToolboxGraceJobs {
            let topUp = Phase3Catalog.starterToolboxBuilderBucks(rank: nextRank)
                - Phase3Catalog.starterToolboxBuilderBucks(rank: current)
            state.builderBucks += topUp
            message += " +\(topUp) Builder Bucks."
        }
        notify()
        return PurchaseResult(success: true, message: message)
    }

    // MARK: - Crew Synergies

    @discardableResult
    func buyCrewSynergy(_ id: CrewSynergyID) -> PurchaseResult {
        let synergy = Phase3Catalog.crewSynergy(id: id)
        guard !hasSynergy(id) else {
            return PurchaseResult(success: false, message: "\(synergy.displayName) already unlocked.")
        }
        for prereq in synergy.prerequisites {
            let owned = state.helperCounts[prereq.helperID] ?? 0
            guard owned >= prereq.ownedRequired else {
                let name = GameCatalog.helper(id: prereq.helperID)?.name ?? prereq.helperID
                return PurchaseResult(
                    success: false,
                    message: "Need \(prereq.ownedRequired)× \(name) (have \(owned))."
                )
            }
        }
        let price = upgradePrice(synergy.cost)
        guard state.builderBucks >= price else {
            return PurchaseResult(
                success: false,
                message: "Need \(price) Builder Bucks for \(synergy.displayName)."
            )
        }
        spendBuilderBucks(price)
        state.unlockedSynergies.append(id.rawValue)
        state.unlockedSynergies = Array(Set(state.unlockedSynergies)).sorted()
        notify()
        return PurchaseResult(success: true, message: "Unlocked \(synergy.displayName)!")
    }

    // MARK: - Golden Nail / Foreman Rush

    @discardableResult
    func updateActiveEvents(
        now: Date = Date(),
        intervalRoll: Double = Double.random(in: 0...1),
        rewardRoll: Double = Double.random(in: 0...1)
    ) -> GoldenNailSpawn? {
        guard ProgressionReveal.goldenNailUnlocked(state: state), !modifiers.goldenNailsPaused else { return nil }
        let jobReward = currentJob?.builderBucksReward ?? GameCatalog.jobs.first?.builderBucksReward ?? 25
        return activeEvents.considerSpawn(
            now: now,
            luckyRank: blueprintPerkRank(.luckyJobsite),
            jobReward: jobReward,
            intervalRoll: intervalRoll,
            rewardRoll: rewardRoll,
            intervalFactor: modifiers.goldenInterval,
            windowFactor: modifiers.goldenWindow
        )
    }

    func pruneActiveEvents(now: Date = Date()) {
        activeEvents.pruneExpired(now: now)
    }

    @discardableResult
    func claimGoldenNail(now: Date = Date()) -> GoldenNailClaimResult? {
        guard let result = activeEvents.claim(
            now: now,
            luckyRank: blueprintPerkRank(.luckyJobsite),
            durationFactor: modifiers.rushDuration
        ) else {
            notify()
            return nil
        }
        state.lifetimeGoldenNailsCaught += 1
        if case .builderBucksBurst(let amount) = result {
            state.builderBucks += amount
        }
        notify()
        return result
    }

    // MARK: - Daily Jobsite Bonus

    /// Whether the player can claim today's Morning Toolbox Check-In.
    func canClaimDailyBonus(
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> Bool {
        // Reject claims if the clock jumped backward past the last claim.
        if let last = state.dailyCheckInLastClaimDate, now < last {
            return false
        }
        let today = Phase3Catalog.calendarDayKey(for: now, calendar: calendar)
        // Keys sort by date. Travelling west can make today an already-claimed or earlier day.
        if let lastKey = state.dailyCheckInDayKey, today <= lastKey {
            return false
        }
        return true
    }

    /// Preview of what today's claim would award (does not mutate).
    func dailyBonusPreview(
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> DailyCheckInResult? {
        guard canClaimDailyBonus(now: now, calendar: calendar) else { return nil }
        let streak = nextDailyStreakDay(now: now, calendar: calendar)
        let jobReward = currentJob?.builderBucksReward ?? 25
        let bucks = Phase3Catalog.dailyBuilderBucksReward(streakDay: streak, jobReward: jobReward)
        return DailyCheckInResult(streakDay: streak, builderBucksAwarded: bucks, jobRewardBasis: jobReward)
    }

    @discardableResult
    func claimDailyBonus(
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> DailyCheckInResult? {
        guard let preview = dailyBonusPreview(now: now, calendar: calendar) else { return nil }
        let today = Phase3Catalog.calendarDayKey(for: now, calendar: calendar)
        state.dailyCheckInDayKey = today
        state.dailyCheckInStreak = preview.streakDay
        state.dailyCheckInLastClaimDate = now
        state.builderBucks += preview.builderBucksAwarded
        notify()
        return preview
    }

    private func nextDailyStreakDay(now: Date, calendar: Calendar) -> Int {
        let today = Phase3Catalog.calendarDayKey(for: now, calendar: calendar)
        guard let lastKey = state.dailyCheckInDayKey,
              let gap = Phase3Catalog.calendarDaysBetween(fromKey: lastKey, toKey: today, calendar: calendar) else {
            return 1
        }
        if gap == 1 {
            return min(Phase3Catalog.dailyMaxStreakDay, max(1, state.dailyCheckInStreak) + 1)
        }
        return 1
    }

    // MARK: - Blueprint Renovation (prestige)

    @discardableResult
    func performBlueprintRenovation() -> RenovationResult {
        guard let preview = renovationPreview else {
            return RenovationResult(
                success: false,
                message: "Finish Build a Mountain Cabin to unlock Blueprint Renovation.",
                blueprintsEarned: 0
            )
        }

        let earned = preview.blueprintsToEarn
        state.beginNewRun(now: clock())
        state.blueprints += earned
        state.totalBlueprintsEarned += earned
        state.renovationCount += 1
        let starterBucks = Phase3Catalog.starterToolboxBuilderBucks(rank: blueprintPerkRank(.starterToolbox))
        state.builderBucks += starterBucks
        grantStarterHelpers()
        nailRemainder = 0
        notify()

        let pct = Int((GameCatalog.blueprintBonusPerBlueprint * 100).rounded())
        var message = "Blueprint Renovation complete! +\(earned) Blueprints (\(state.blueprints) unspent, \(state.totalBlueprintsEarned) lifetime, +\(pct)% each)."
        if starterBucks > 0 {
            message += " Starter Toolbox: +\(starterBucks) Builder Bucks."
        }
        return RenovationResult(
            success: true,
            message: message,
            blueprintsEarned: earned
        )
    }

    /// Helpers from Starter Crew and Full Van.
    private func grantStarterHelpers() {
        if owns(.starterCrew) { addStarterHelpers(for: .starterCrew) }
        if owns(.fullVan) { addStarterHelpers(for: .fullVan) }
    }

    private func addStarterHelpers(for node: SkillNodeID) {
        for (id, count) in Self.starterHelpers[node] ?? [:] {
            state.helperCounts[id, default: 0] += count
        }
    }

    static let starterHelpers: [SkillNodeID: [String: Int]] = [
        .starterCrew: ["apprentice": 5],
        .fullVan: ["nailgun": 3, "framing": 1],
    ]

    // MARK: - Blueprint tree

    @discardableResult
    func buySkillNode(_ id: SkillNodeID) -> PurchaseResult {
        let node = SkillTreeCatalog.node(id)
        switch SkillTreeCatalog.status(id, in: state) {
        case .purchased:
            return PurchaseResult(success: false, message: "You already own \(node.title).")
        case .locked:
            let missing = node.parentIDs.first { !owns($0) }.map { SkillTreeCatalog.node($0).title }
            return PurchaseResult(
                success: false,
                message: id == .legacy || missing == SkillTreeCatalog.node(.legacy).title
                    ? "Finish your first Blueprint Renovation to open the tree."
                    : "Unlock \(missing ?? "the node before it") first."
            )
        case .tooExpensive:
            let cost = SkillTreeCatalog.nextCost(id, in: state) ?? 0
            return PurchaseResult(success: false, message: "Need \(cost) Blueprint\(cost == 1 ? "" : "s") for \(node.title).")
        case .available:
            break
        }
        if let perk = node.perk { return buyBlueprintPerkRank(perk) }

        state.blueprints -= node.cost
        state.unlockedSkillNodeIDs = (state.unlockedSkillNodeIDs + [id.rawValue]).sorted()
        // Head starts bought early in a run help right away, like Starter Toolbox.
        if state.renovationCount > 0, state.currentJobIndex < Phase3Catalog.starterToolboxGraceJobs {
            addStarterHelpers(for: id)
        }
        notify()
        return PurchaseResult(success: true, message: "Unlocked \(node.title)!")
    }

    // MARK: - Upgrades list

    func upgradePrice(_ base: Int) -> Int {
        modifiers.upgradeCost == 1 ? base : max(1, Int((Double(base) * modifiers.upgradeCost).rounded()))
    }

    func price(of item: StoreUpgradeItem) -> Int { upgradePrice(item.baseCost) }

    /// Everything the Upgrades list offers right now, cheapest first.
    var availableUpgrades: [StoreUpgradeItem] {
        var items: [StoreUpgradeItem] = []
        if let nextHandle { items.append(.handle(nextHandle)) }
        items += Phase3Catalog.crewSynergies
            .filter { synergy in
                !hasSynergy(synergy.id) && synergy.prerequisites.allSatisfy {
                    (state.helperCounts[$0.helperID] ?? 0) >= $0.ownedRequired
                }
            }
            .map { .synergy($0) }
        let owned = Set(state.ownedUpgradeIDs)
        items += UpgradeCatalog.all
            .filter { !owned.contains($0.id) && UpgradeCatalog.isUnlocked($0, state: state) }
            .map { .upgrade($0) }
        return items.sorted { ($0.baseCost, $0.id) < ($1.baseCost, $1.id) }
    }

    @discardableResult
    func buy(_ item: StoreUpgradeItem) -> PurchaseResult {
        switch item {
        case .handle(let handle):
            guard handle == nextHandle else {
                return PurchaseResult(success: false, message: "Buy the handle before it first.")
            }
            return buyNextHandle()
        case .synergy(let synergy): return buyCrewSynergy(synergy.id)
        case .upgrade(let upgrade): return buyUpgrade(id: upgrade.id)
        }
    }

    @discardableResult
    func buyUpgrade(id: String) -> PurchaseResult {
        guard let upgrade = UpgradeCatalog.upgrade(id: id), !state.ownedUpgradeIDs.contains(id) else {
            return PurchaseResult(success: false, message: "You already own that.")
        }
        guard UpgradeCatalog.isUnlocked(upgrade, state: state) else {
            return PurchaseResult(success: false, message: "\(upgrade.name) isn’t available yet.")
        }
        let price = upgradePrice(upgrade.cost)
        guard state.builderBucks >= price else {
            return PurchaseResult(success: false, message: "Need \(price) Builder Bucks for \(upgrade.name).")
        }
        spendBuilderBucks(price)
        state.ownedUpgradeIDs.append(id)
        notify()
        return PurchaseResult(success: true, message: "\(upgrade.name): \(upgrade.effectLine).")
    }

    /// Buys from the cheapest up until the money runs out, then reports one change.
    @discardableResult
    func buyAllUpgrades() -> [StoreUpgradeItem] {
        var bought: [StoreUpgradeItem] = []
        let listener = onStateChange
        onStateChange = nil
        while let next = availableUpgrades.first, price(of: next) <= state.builderBucks, buy(next).success {
            bought.append(next)
        }
        onStateChange = listener
        if !bought.isEmpty { notify() }
        return bought
    }

    // MARK: - Kept Tools

    var keptToolSlots: Int {
        [SkillNodeID.keptTool, .keptToolII, .keptToolIII].filter { owns($0) }.count
    }

    /// Adds or removes an owned upgrade from the Kept Tool slots.
    @discardableResult
    func toggleKeptUpgrade(id: String) -> PurchaseResult {
        guard let upgrade = UpgradeCatalog.upgrade(id: id) else {
            return PurchaseResult(success: false, message: "Unknown upgrade.")
        }
        if let index = state.keptUpgradeIDs.firstIndex(of: id) {
            state.keptUpgradeIDs.remove(at: index)
            notify()
            return PurchaseResult(success: true, message: "\(upgrade.name) is no longer kept.")
        }
        guard state.ownedUpgradeIDs.contains(id) else {
            return PurchaseResult(success: false, message: "Buy \(upgrade.name) before keeping it.")
        }
        guard state.keptUpgradeIDs.count < keptToolSlots else {
            return PurchaseResult(success: false, message: "Every Kept Tool slot is full.")
        }
        state.keptUpgradeIDs.append(id)
        notify()
        return PurchaseResult(success: true, message: "\(upgrade.name) will survive your next renovation.")
    }

    // MARK: - Switches

    @discardableResult
    func togglePowerSwings() -> Bool {
        guard owns(.powerSwings), state.powerSwingsOn || state.powerCharges >= 1 else { return false }
        state.powerSwingsOn.toggle()
        notify()
        return true
    }

    @discardableResult
    func toggleNightShift() -> Bool {
        guard owns(.nightShift) else { return false }
        state.nightShiftOn.toggle()
        notify()
        return true
    }

    // MARK: - Shop Dog

    @discardableResult
    func trainDog() -> PurchaseResult {
        guard owns(.shopDog) else {
            return PurchaseResult(success: false, message: "Adopt the Shop Dog in the Blueprint tree first.")
        }
        guard let next = ShopDog.nextTraining(level: state.dogLevel),
              let helper = GameCatalog.helper(id: next.helperID) else {
            return PurchaseResult(success: false, message: "\(ShopDog.name) knows every trick.")
        }
        let owned = state.helperCounts[next.helperID] ?? 0
        guard owned >= next.count else {
            return PurchaseResult(success: false, message: "Needs \(next.count)× \(helper.name) (have \(owned)).")
        }
        state.helperCounts[next.helperID] = owned - next.count
        state.dogLevel += 1
        if state.dogTrick == nil { state.dogTrick = next.teaches }
        notify()
        return PurchaseResult(success: true, message: "\(ShopDog.name) learned \(next.teaches.title)!")
    }

    @discardableResult
    func setDogTrick(_ trick: DogTrick) -> Bool {
        guard owns(.shopDog), ShopDog.knownTricks(level: state.dogLevel).contains(trick) else { return false }
        state.dogTrick = trick
        notify()
        return true
    }

    /// Steps to the next trick the dog knows, for the Build screen's quick button.
    @discardableResult
    func cycleDogTrick() -> DogTrick? {
        let known = ShopDog.knownTricks(level: state.dogLevel)
        guard owns(.shopDog), !known.isEmpty else { return nil }
        let index = state.dogTrick.flatMap { known.firstIndex(of: $0) } ?? -1
        let next = known[(index + 1) % known.count]
        setDogTrick(next)
        return next
    }

    func canFetch(now: Date = Date()) -> Bool {
        guard owns(.shopDog), owns(.fetch), !modifiers.goldenNailsPaused, activeEvents.activeNail == nil else {
            return false
        }
        guard let last = state.lastFetchDate else { return true }
        return now.timeIntervalSince(last) >= ShopDog.fetchCooldown
    }

    /// Pets the dog. Returns a Golden Nail when it had one to bring.
    @discardableResult
    func petDog(now: Date = Date(), rewardRoll: Double = Double.random(in: 0...1)) -> GoldenNailSpawn? {
        guard canFetch(now: now) else { return nil }
        state.lastFetchDate = now
        let spawn = activeEvents.spawn(
            now: now,
            jobReward: currentJob?.builderBucksReward ?? 25,
            rewardRoll: rewardRoll,
            windowFactor: modifiers.goldenWindow
        )
        notify()
        return spawn
    }

    // MARK: - Seasons

    /// Free to end a season or to pick the first one of a run.
    func seasonSwitchCost(to season: Season?) -> Int {
        guard season != nil, state.activeSeason != nil, season != state.activeSeason else { return 0 }
        return Int((Double(currentJob?.builderBucksReward ?? 0) * Season.switchJobShare).rounded())
    }

    @discardableResult
    func setSeason(_ season: Season?) -> PurchaseResult {
        guard owns(.seasonCalendar) else {
            return PurchaseResult(success: false, message: "Get the Season Calendar in the Blueprint tree first.")
        }
        guard season != state.activeSeason else {
            return PurchaseResult(success: false, message: "That season is already on.")
        }
        let cost = seasonSwitchCost(to: season)
        guard state.builderBucks >= cost else {
            return PurchaseResult(success: false, message: "Need \(cost) Builder Bucks to change seasons.")
        }
        spendBuilderBucks(cost)
        state.activeSeason = season
        notify()
        return PurchaseResult(success: true, message: season.map { "\($0.title) has begun." } ?? "Back to ordinary weather.")
    }

    // MARK: - Monetization hooks

    func setProHammer(_ owned: Bool) {
        guard state.hasProHammer != owned else { return }
        state.hasProHammer = owned
        notify()
    }

    @discardableResult
    func creditBuilderBucks(_ amount: Int, transactionID: String?) -> Bool {
        guard amount > 0 else { return false }
        if let transactionID, !transactionID.isEmpty {
            if state.creditedTransactionIDs.contains(transactionID) {
                return false
            }
            state.creditedTransactionIDs.append(transactionID)
            // Keep the list bounded so save files stay small.
            if state.creditedTransactionIDs.count > 200 {
                state.creditedTransactionIDs.removeFirst(state.creditedTransactionIDs.count - 200)
            }
        }
        state.builderBucks += amount
        state.purchasedBuilderBucks += amount
        notify()
        return true
    }

    func hasCredited(transactionID: String) -> Bool {
        state.creditedTransactionIDs.contains(transactionID)
    }

    // MARK: - Offline

    /// Applies helper production since `lastSaveDate`, capped by Pro status + Offline Crew perk.
    @discardableResult
    func applyOfflineProgress(now: Date = Date()) -> OfflineProgressSummary? {
        let elapsed = now.timeIntervalSince(state.lastSaveDate)
        guard elapsed > 1 else {
            state.lastSaveDate = now
            return nil
        }

        let capped = min(elapsed, offlineCapSeconds)
        let beforeBucks = state.builderBucks
        let beforeJob = state.currentJobIndex
        // Offline efficiency perk scales effective production time.
        let effectiveDelta = capped * offlineEfficiency
        bankPowerCharges(seconds: capped)
        let result = produce(delta: effectiveDelta)
        state.lastSaveDate = now
        notify()

        let names = Array(result.jobsCompleted.prefix(8).map(\.name))

        guard result.nailsAdded > 0 || result.builderBucksEarned > 0 else {
            return OfflineProgressSummary(
                secondsAway: elapsed,
                cappedSeconds: capped,
                nailsEarned: 0,
                builderBucksEarned: 0,
                jobsCompleted: 0,
                completedJobNames: []
            )
        }

        return OfflineProgressSummary(
            secondsAway: elapsed,
            cappedSeconds: capped,
            nailsEarned: result.nailsAdded,
            builderBucksEarned: state.builderBucks - beforeBucks,
            jobsCompleted: state.currentJobIndex - beforeJob,
            completedJobNames: names
        )
    }

    func markSaved(at date: Date = Date()) {
        state.lastSaveDate = date
    }

    func replaceState(_ newState: GameState, now: Date = Date()) {
        state = GameState.migrated(from: newState)
        nailRemainder = 0
        let lucky = blueprintPerkRank(.luckyJobsite)
        activeEvents = .fresh(now: now, luckyRank: lucky, roll: 0.45)
        notify()
    }

    /// Test seam for Golden Nail / Foreman Rush timing.
    func setActiveEventsForTesting(_ events: ActiveEventEngine) {
        activeEvents = events
    }

    private func notify() {
        onStateChange?()
    }
}
