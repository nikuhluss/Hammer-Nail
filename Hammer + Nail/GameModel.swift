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
            nailsEarned: GameNumber.add(nailsEarned, later.nailsEarned),
            builderBucksEarned: GameNumber.add(builderBucksEarned, later.builderBucksEarned),
            jobsCompleted: jobsCompleted + later.jobsCompleted,
            completedJobNames: Array((completedJobNames + later.completedJobNames).prefix(8))
        )
    }
}

struct HammerResult: Equatable {
    let nailsAdded: Int
    let jobsCompleted: [JobDefinition]
    let builderBucksEarned: Int

    static let none = HammerResult(nailsAdded: 0, jobsCompleted: [], builderBucksEarned: 0)
}

struct PurchaseResult: Equatable {
    let success: Bool
    let message: String
}

struct GameState: Codable, Equatable {
    /// Bump when adding/renaming persisted fields. Load path migrates older payloads.
    /// v1 → v2: Phase 2 fields (blueprints, run nails, work-order-ready job board).
    /// v2 → v3: Phase 3 fields (perk ranks, synergies, daily check-in, lifetime blueprints).
    /// v3 → v4: Phase 4 fields (trophy shelf, earnable cosmetics, achievement unlocks, Golden Nail lifetime).
    /// v4 → v5: same fields; rescales job progress and run nails for the longer pacing curve.
    /// v5 → v6: regular upgrades, the Blueprint tree, Shop Dog, seasons, Power Swings, lifetime tap counters.
    /// v6 → v7: nails pay Builder Bucks directly; side systems removed and their Blueprints refunded.
    /// v7 → v8: finished houses replace Blueprints, perks, and the Blueprint tree.
    static let currentSchemaVersion = 8

    var schemaVersion: Int
    var totalNailsHammered: Int
    /// Nails driven on the house being built.
    var runNailsHammered: Int
    var builderBucks: Int
    /// Part of `builderBucks` that came from Supply Crates and hasn't been spent. Kept when a new house starts.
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
    /// Houses finished. Each one doubles every nail for good. See `HouseCatalog`.
    var housesBuilt: Int
    /// Main job IDs finished at least once — kept for every house (Trophy Shelf).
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

    // MARK: Run state added in v6 (cleared when a new house starts)

    /// Regular upgrades owned this run (`UpgradeDefinition.id`).
    var ownedUpgradeIDs: [String] = []
    var runStartedAt: Date

    // MARK: Permanent state added in v6

    var gameStartedAt: Date
    var lifetimeTaps: Int = 0
    var lifetimeHandNails: Int = 0
    /// Raised by a wipe or an import, so an older iCloud copy can't bring the replaced game back.
    var saveEpoch: Int = 0

    /// Builder Bucks paid for synergies in a pre-v7 save. Read once by the migration, never written.
    var retiredSynergyIDs: [String] = []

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
            housesBuilt: 0,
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

        state.totalNailsHammered = min(max(0, state.totalNailsHammered), GameNumber.ceiling)
        state.builderBucks = min(max(0, state.builderBucks), GameNumber.ceiling)
        state.purchasedBuilderBucks = min(max(0, state.purchasedBuilderBucks), state.builderBucks)
        state.currentJobIndex = min(max(0, state.currentJobIndex), 1_000_000_000)
        state.currentJobProgress = min(max(0, state.currentJobProgress), GameNumber.ceiling)
        state.handleTier = max(0, min(state.handleTier, GameCatalog.handles.count - 1))
        state.housesBuilt = min(max(0, state.housesBuilt), HouseCatalog.maximumHouses)

        // v1 → v2: run nails default to lifetime total so mid-run prestige math stays fair.
        if previousSchema < 2 {
            if state.runNailsHammered <= 0 {
                state.runNailsHammered = state.totalNailsHammered
            }
        }
        state.runNailsHammered = min(max(0, state.runNailsHammered), GameNumber.ceiling)

        // v3 → v4: infer lifetime trophy progress from current board / renovation history.
        if previousSchema < 4 {
            state.lifetimeCompletedJobIDs = Self.inferredLifetimeJobIDs(from: state)
            // Work-order count can't be recovered once a new run started; use active board progress.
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
            helpers[helper.id] = min(max(0, state.helperCounts[helper.id] ?? 0), 1_000_000)
        }
        state.helperCounts = helpers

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

        // Rescales the run and refunds removed features. Runs before unknown IDs are dropped.
        if previousSchema < 7 {
            EconomyMigration.migrate(&state, from: previousSchema)
        }

        // Upgrades: known IDs only, no duplicates.
        state.ownedUpgradeIDs = Set(state.ownedUpgradeIDs).filter { UpgradeCatalog.upgrade(id: $0) != nil }.sorted()
        state.lifetimeTaps = min(max(0, state.lifetimeTaps), GameNumber.ceiling)
        state.saveEpoch = min(state.saveEpoch, GameNumber.ceiling)
        state.lifetimeHandNails = min(max(0, state.lifetimeHandNails), GameNumber.ceiling)
        state.gameStartedAt = min(state.gameStartedAt, state.runStartedAt)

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
        if state.housesBuilt > 0 {
            // Back then a renovation required finishing Mountain Cabin — all main chapters earned at least once.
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
        case housesBuilt
        case retiredSynergyIDs = "unlockedSynergies"
        case lifetimeCompletedJobIDs
        case lifetimeWorkOrdersCompleted
        case lifetimeGoldenNailsCaught
        case unlockedCosmeticIDs
        case equippedNailFinishID
        case equippedBoardStainID
        case unlockedAchievementIDs
        case ownedUpgradeIDs
        case runStartedAt
        case gameStartedAt
        case lifetimeTaps
        case lifetimeHandNails
        case saveEpoch
    }

    /// Read from saves before v8, never written.
    private enum RetiredKeys: String, CodingKey {
        case blueprints, totalBlueprintsEarned, renovationCount, blueprintPerkRanks, unlockedSkillNodeIDs
    }

    private static func retiredHouses(from decoder: Decoder) throws -> Int {
        let old = try decoder.container(keyedBy: RetiredKeys.self)
        let unspent = try old.decodeIfPresent(Int.self, forKey: .blueprints) ?? 0
        let earned = try old.decodeIfPresent(Int.self, forKey: .totalBlueprintsEarned) ?? 0
        let ranks = try old.decodeIfPresent([String: Int].self, forKey: .blueprintPerkRanks) ?? [:]
        let nodes = try old.decodeIfPresent([String].self, forKey: .unlockedSkillNodeIDs) ?? []
        return HouseCatalog.houses(
            forRetiredBlueprints: max(unspent, earned),
            renovations: try old.decodeIfPresent(Int.self, forKey: .renovationCount) ?? 0,
            hadPerks: ranks.values.contains { $0 > 0 } || !nodes.isEmpty
        )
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
        housesBuilt: Int = 0,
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
        self.housesBuilt = housesBuilt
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
        housesBuilt = try container.decodeIfPresent(Int.self, forKey: .housesBuilt)
            ?? Self.retiredHouses(from: decoder)
        purchasedBuilderBucks = try container.decodeIfPresent(Int.self, forKey: .purchasedBuilderBucks)
            ?? Self.estimatedPurchasedBuilderBucks(balance: builderBucks, crateCount: creditedTransactionIDs.count)
        retiredSynergyIDs = try container.decodeIfPresent([String].self, forKey: .retiredSynergyIDs) ?? []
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
        runStartedAt = try container.decodeIfPresent(Date.self, forKey: .runStartedAt) ?? lastSaveDate
        gameStartedAt = try container.decodeIfPresent(Date.self, forKey: .gameStartedAt) ?? lastSaveDate
        lifetimeTaps = try container.decodeIfPresent(Int.self, forKey: .lifetimeTaps) ?? 0
        lifetimeHandNails = try container.decodeIfPresent(Int.self, forKey: .lifetimeHandNails) ?? 0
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
        try container.encode(housesBuilt, forKey: .housesBuilt)
        try container.encode(lifetimeCompletedJobIDs, forKey: .lifetimeCompletedJobIDs)
        try container.encode(lifetimeWorkOrdersCompleted, forKey: .lifetimeWorkOrdersCompleted)
        try container.encode(lifetimeGoldenNailsCaught, forKey: .lifetimeGoldenNailsCaught)
        try container.encode(unlockedCosmeticIDs, forKey: .unlockedCosmeticIDs)
        try container.encode(equippedNailFinishID, forKey: .equippedNailFinishID)
        try container.encode(equippedBoardStainID, forKey: .equippedBoardStainID)
        try container.encode(unlockedAchievementIDs, forKey: .unlockedAchievementIDs)
        try container.encode(ownedUpgradeIDs, forKey: .ownedUpgradeIDs)
        try container.encode(runStartedAt, forKey: .runStartedAt)
        try container.encode(gameStartedAt, forKey: .gameStartedAt)
        try container.encode(lifetimeTaps, forKey: .lifetimeTaps)
        try container.encode(lifetimeHandNails, forKey: .lifetimeHandNails)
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
        self.activeEvents = ActiveEventEngine.fresh(now: now, roll: 0.45)
    }

    // MARK: - Derived stats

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

    var nailsPerHit: Int {
        let base = Double(GameCatalog.handle(at: state.handleTier).nailsPerHit)
        return max(1, GameNumber.int((base * productionMultiplier + nailsPerSecond * modifiers.swingFromCrew).rounded()))
    }

    /// The crew's usual speed, so Store previews don't jump during a Foreman Rush.
    var nailsPerSecondBeforeForemanRush: Double {
        let base = GameCatalog.helpers.reduce(0.0) { $0 + helperNailsPerSecond(id: $1.id) }
        return base * modifiers.production
    }

    var nailsPerSecond: Double {
        nailsPerSecondBeforeForemanRush * foremanRushMultiplier
    }

    /// Nails/sec for one helper type (its own upgrades; no global multipliers).
    func helperNailsPerSecond(id: String) -> Double {
        guard let helper = GameCatalog.helper(id: id) else { return 0 }
        let owned = state.helperCounts[id] ?? 0
        return Double(owned) * helper.nailsPerSecond
            * (modifiers.perHelper[id] ?? 1)
    }

    /// Nails/sec for one helper type with every multiplier, as the player sees it.
    func helperTotalNailsPerSecond(id: String) -> Double {
        helperNailsPerSecond(id: id) * productionMultiplier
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

    var houseProgress: HouseProgress { HouseProgress(state: state) }

    var nextHandle: HandleDefinition? {
        let next = state.handleTier + 1
        guard next < GameCatalog.handles.count else { return nil }
        return GameCatalog.handles[next]
    }

    // MARK: - Core actions

    /// One swing, or several at once. Every nail pays 1 Builder Buck.
    @discardableResult
    func hammer(times: Int = 1) -> HammerResult {
        guard times > 0 else { return .none }
        let nails = GameNumber.multiply(nailsPerHit, times)
        state.lifetimeTaps += times
        state.lifetimeHandNails = GameNumber.add(state.lifetimeHandNails, nails)
        return applyNails(nails)
    }

    /// Applies idle production for `delta` seconds.
    @discardableResult
    func tick(delta: TimeInterval) -> HammerResult {
        guard delta > 0, nailsPerSecond > 0 else {
            return .none
        }
        nailRemainder = min(nailRemainder + nailsPerSecond * delta, Double(GameNumber.ceiling))
        let whole = GameNumber.int(nailRemainder)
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
        var bucks = amount

        state.totalNailsHammered = GameNumber.add(state.totalNailsHammered, amount)
        state.runNailsHammered = GameNumber.add(state.runNailsHammered, amount)
        state.builderBucks = GameNumber.add(state.builderBucks, amount)

        while remaining > 0 {
            guard let job = currentJob else {
                // Should not happen — Work Orders are unbounded — but keep nails counted.
                break
            }

            let needed = job.nailsRequired - state.currentJobProgress
            if remaining < needed {
                state.currentJobProgress += remaining
                remaining = 0
            } else {
                remaining -= needed
                completed.append(job)
                bucks = GameNumber.add(bucks, job.builderBucksReward)
                state.builderBucks = GameNumber.add(state.builderBucks, job.builderBucksReward)
                recordLifetimeJobCompletion(job)
                state.currentJobIndex += 1
                state.currentJobProgress = 0
            }
        }

        notify()
        return HammerResult(nailsAdded: amount, jobsCompleted: completed, builderBucksEarned: bucks)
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
        let price = next.cost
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
            return PurchaseResult(success: false, message: "Need \(ShortNumberFormatter.words(quote.totalCost)) Builder Bucks for \(label).")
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
        GameCatalog.helperCost(id: id, owned: state.helperCounts[id] ?? 0)
    }

    func helperBulkQuote(id: String, buyQuantity: HelperBuyQuantity) -> HelperBulkQuote {
        GameCatalog.helperBulkQuote(
            id: id,
            owned: state.helperCounts[id] ?? 0,
            budget: state.builderBucks,
            buyQuantity: buyQuantity
        )
    }

    // MARK: - Golden Nail / Foreman Rush

    @discardableResult
    func updateActiveEvents(
        now: Date = Date(),
        intervalRoll: Double = Double.random(in: 0...1),
        rewardRoll: Double = Double.random(in: 0...1)
    ) -> GoldenNailSpawn? {
        guard ProgressionReveal.goldenNailUnlocked(state: state) else { return nil }
        return activeEvents.considerSpawn(
            now: now,
            burst: goldenNailBurst,
            intervalRoll: intervalRoll,
            rewardRoll: rewardRoll,
            intervalFactor: modifiers.goldenInterval
        )
    }

    /// What a Builder Bucks Golden Nail pays right now.
    var goldenNailBurst: Int {
        GameNumber.add(
            GameNumber.int((nailsPerSecondBeforeForemanRush * Phase3Catalog.goldenNailBurstSeconds).rounded()),
            GameNumber.multiply(nailsPerHit, Phase3Catalog.goldenNailBurstSwings)
        )
    }

    func pruneActiveEvents(now: Date = Date()) {
        activeEvents.pruneExpired(now: now)
    }

    @discardableResult
    func claimGoldenNail(now: Date = Date()) -> GoldenNailClaimResult? {
        guard let result = activeEvents.claim(
            now: now,
            durationFactor: modifiers.rushDuration
        ) else {
            notify()
            return nil
        }
        state.lifetimeGoldenNailsCaught += 1
        if case .builderBucksBurst(let amount) = result {
            state.builderBucks = GameNumber.add(state.builderBucks, amount)
        }
        notify()
        return result
    }

    // MARK: - Houses

    /// Finishes the house and starts the next one. Returns the finished house, or nil if it isn't done.
    @discardableResult
    func startNextHouse() -> HouseDefinition? {
        let progress = houseProgress
        guard progress.isDone, state.housesBuilt < HouseCatalog.maximumHouses else { return nil }
        state.beginNewRun(now: clock())
        state.housesBuilt += 1
        for (id, count) in HouseCatalog.starterHelpers(built: state.housesBuilt) {
            state.helperCounts[id, default: 0] += count
        }
        nailRemainder = 0
        notify()
        return progress.house
    }

    // MARK: - Upgrades list

    func price(of item: StoreUpgradeItem) -> Int { item.baseCost }

    /// What an upgrade does, in the player's own numbers.
    func effectLine(of item: StoreUpgradeItem) -> String {
        switch item {
        case .handle(let handle): return "\(ShortNumberFormatter.string(handle.nailsPerHit)) nails per hit"
        case .upgrade(let upgrade): 
            return upgrade.effectLine(
                crewPerSecond: nailsPerSecondBeforeForemanRush,
                marks: state.unlockedAchievementIDs.count,
                goldenInterval: modifiers.goldenInterval,
                rushDuration: modifiers.rushDuration
            )
        }
    }

    /// Everything the Upgrades list offers right now, cheapest first.
    var availableUpgrades: [StoreUpgradeItem] {
        var items: [StoreUpgradeItem] = []
        if let nextHandle { items.append(.handle(nextHandle)) }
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
        let price = upgrade.cost
        guard state.builderBucks >= price else {
            return PurchaseResult(success: false, message: "Need \(price) Builder Bucks for \(upgrade.name).")
        }
        let line = effectLine(of: .upgrade(upgrade))
        spendBuilderBucks(price)
        state.ownedUpgradeIDs.append(id)
        notify()
        return PurchaseResult(success: true, message: "\(upgrade.name): \(line).")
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
        // The listed amount is kept for the next house. Any extra is for this one.
        state.builderBucks = GameNumber.add(state.builderBucks, crateValue(amount))
        state.purchasedBuilderBucks += amount
        notify()
        return true
    }

    /// A crate pays its listed amount, or a matching stretch of crew work when that is worth more,
    /// so a paid crate never turns into pocket change late in the game.
    func crateValue(_ listed: Int) -> Int {
        max(listed, GameNumber.int((nailsPerSecondBeforeForemanRush * Double(listed) * GameCatalog.crateSecondsPerBuck).rounded()))
    }

    func hasCredited(transactionID: String) -> Bool {
        state.creditedTransactionIDs.contains(transactionID)
    }

    // MARK: - Offline

    /// Applies helper production since `lastSaveDate`, capped by Pro status.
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
        let result = tick(delta: capped)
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
        activeEvents = .fresh(now: now, roll: 0.45)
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
