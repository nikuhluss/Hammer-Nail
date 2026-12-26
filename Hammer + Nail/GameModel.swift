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
}

struct HammerResult: Equatable {
    let nailsAdded: Int
    let jobsCompleted: [JobDefinition]
    let builderBucksEarned: Int
}

struct PurchaseResult: Equatable {
    let success: Bool
    let message: String
}

struct GameState: Codable, Equatable {
    /// Bump when adding/renaming persisted fields. Load path migrates older payloads.
    static let currentSchemaVersion = 1

    var schemaVersion: Int
    var totalNailsHammered: Int
    var builderBucks: Int
    var currentJobIndex: Int
    var currentJobProgress: Int
    /// 0 = Basic Grip; higher values are Journeyman handle tiers.
    var handleTier: Int
    var helperCounts: [String: Int]
    var lastSaveDate: Date
    var hasProHammer: Bool
    /// Finished StoreKit transaction IDs already credited (consumables).
    var creditedTransactionIDs: [String]

    static func fresh(now: Date = Date()) -> GameState {
        GameState(
            schemaVersion: currentSchemaVersion,
            totalNailsHammered: 0,
            builderBucks: 0,
            currentJobIndex: 0,
            currentJobProgress: 0,
            handleTier: 0,
            helperCounts: Dictionary(uniqueKeysWithValues: GameCatalog.helpers.map { ($0.id, 0) }),
            lastSaveDate: now,
            hasProHammer: false,
            creditedTransactionIDs: []
        )
    }

    /// Normalizes values after decode so older or partially bad saves remain playable.
    static func migrated(from raw: GameState) -> GameState {
        var state = raw
        state.schemaVersion = currentSchemaVersion
        state.totalNailsHammered = max(0, state.totalNailsHammered)
        state.builderBucks = max(0, state.builderBucks)
        state.currentJobIndex = max(0, state.currentJobIndex)
        state.currentJobProgress = max(0, state.currentJobProgress)
        state.handleTier = max(0, min(state.handleTier, GameCatalog.handles.count - 1))

        // Ensure every catalog helper key exists; drop unknown helper keys gently.
        var helpers: [String: Int] = [:]
        for helper in GameCatalog.helpers {
            helpers[helper.id] = max(0, state.helperCounts[helper.id] ?? 0)
        }
        state.helperCounts = helpers

        // Bound credited TX list.
        if state.creditedTransactionIDs.count > 200 {
            state.creditedTransactionIDs = Array(state.creditedTransactionIDs.suffix(200))
        }

        return state
    }

    enum CodingKeys: String, CodingKey {
        case schemaVersion
        case totalNailsHammered
        case builderBucks
        case currentJobIndex
        case currentJobProgress
        case handleTier
        case helperCounts
        case lastSaveDate
        case hasProHammer
        case creditedTransactionIDs
    }

    init(
        schemaVersion: Int = GameState.currentSchemaVersion,
        totalNailsHammered: Int,
        builderBucks: Int,
        currentJobIndex: Int,
        currentJobProgress: Int,
        handleTier: Int,
        helperCounts: [String: Int],
        lastSaveDate: Date,
        hasProHammer: Bool,
        creditedTransactionIDs: [String]
    ) {
        self.schemaVersion = schemaVersion
        self.totalNailsHammered = totalNailsHammered
        self.builderBucks = builderBucks
        self.currentJobIndex = currentJobIndex
        self.currentJobProgress = currentJobProgress
        self.handleTier = handleTier
        self.helperCounts = helperCounts
        self.lastSaveDate = lastSaveDate
        self.hasProHammer = hasProHammer
        self.creditedTransactionIDs = creditedTransactionIDs
    }

    /// Tolerant decode: missing fields use safe defaults so schema additions don't wipe progress.
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        schemaVersion = try container.decodeIfPresent(Int.self, forKey: .schemaVersion) ?? 0
        totalNailsHammered = try container.decodeIfPresent(Int.self, forKey: .totalNailsHammered) ?? 0
        builderBucks = try container.decodeIfPresent(Int.self, forKey: .builderBucks) ?? 0
        currentJobIndex = try container.decodeIfPresent(Int.self, forKey: .currentJobIndex) ?? 0
        currentJobProgress = try container.decodeIfPresent(Int.self, forKey: .currentJobProgress) ?? 0
        handleTier = try container.decodeIfPresent(Int.self, forKey: .handleTier) ?? 0
        helperCounts = try container.decodeIfPresent([String: Int].self, forKey: .helperCounts) ?? [:]
        lastSaveDate = try container.decodeIfPresent(Date.self, forKey: .lastSaveDate) ?? Date()
        hasProHammer = try container.decodeIfPresent(Bool.self, forKey: .hasProHammer) ?? false
        creditedTransactionIDs = try container.decodeIfPresent([String].self, forKey: .creditedTransactionIDs) ?? []
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(schemaVersion, forKey: .schemaVersion)
        try container.encode(totalNailsHammered, forKey: .totalNailsHammered)
        try container.encode(builderBucks, forKey: .builderBucks)
        try container.encode(currentJobIndex, forKey: .currentJobIndex)
        try container.encode(currentJobProgress, forKey: .currentJobProgress)
        try container.encode(handleTier, forKey: .handleTier)
        try container.encode(helperCounts, forKey: .helperCounts)
        try container.encode(lastSaveDate, forKey: .lastSaveDate)
        try container.encode(hasProHammer, forKey: .hasProHammer)
        try container.encode(creditedTransactionIDs, forKey: .creditedTransactionIDs)
    }
}

final class GameModel {
    private(set) var state: GameState
    private var nailRemainder: Double = 0

    var onStateChange: (() -> Void)?

    init(state: GameState = .fresh()) {
        self.state = GameState.migrated(from: state)
    }

    // MARK: - Derived stats

    var productionMultiplier: Double {
        state.hasProHammer ? GameCatalog.proProductionMultiplier : 1.0
    }

    var offlineCapSeconds: TimeInterval {
        state.hasProHammer ? GameCatalog.proOfflineCapSeconds : GameCatalog.offlineCapSeconds
    }

    var nailsPerHit: Int {
        let base = GameCatalog.handle(at: state.handleTier).nailsPerHit
        return max(1, Int((Double(base) * productionMultiplier).rounded()))
    }

    var nailsPerSecond: Double {
        let base = GameCatalog.helpers.reduce(0.0) { partial, helper in
            let owned = Double(state.helperCounts[helper.id] ?? 0)
            return partial + owned * helper.nailsPerSecond
        }
        return base * productionMultiplier
    }

    var currentJob: JobDefinition? {
        GameCatalog.job(at: state.currentJobIndex)
    }

    var isAllJobsComplete: Bool {
        state.currentJobIndex >= GameCatalog.jobs.count
    }

    var nextHandle: HandleDefinition? {
        let next = state.handleTier + 1
        guard next < GameCatalog.handles.count else { return nil }
        return GameCatalog.handles[next]
    }

    // MARK: - Core actions

    @discardableResult
    func hammer(times: Int = 1, extraNails: Int = 0) -> HammerResult {
        guard times > 0 else {
            return HammerResult(nailsAdded: 0, jobsCompleted: [], builderBucksEarned: 0)
        }
        let nails = nailsPerHit * times + max(0, extraNails)
        return applyNails(nails)
    }

    /// Applies idle production for `delta` seconds.
    @discardableResult
    func tick(delta: TimeInterval) -> HammerResult {
        guard delta > 0, nailsPerSecond > 0 else {
            return HammerResult(nailsAdded: 0, jobsCompleted: [], builderBucksEarned: 0)
        }
        nailRemainder += nailsPerSecond * delta
        let whole = Int(nailRemainder)
        guard whole > 0 else {
            return HammerResult(nailsAdded: 0, jobsCompleted: [], builderBucksEarned: 0)
        }
        nailRemainder -= Double(whole)
        return applyNails(whole)
    }

    @discardableResult
    func applyNails(_ amount: Int) -> HammerResult {
        guard amount > 0 else {
            return HammerResult(nailsAdded: 0, jobsCompleted: [], builderBucksEarned: 0)
        }

        var remaining = amount
        var completed: [JobDefinition] = []
        var bucks = 0

        state.totalNailsHammered += amount

        while remaining > 0 {
            guard let job = currentJob else {
                // All jobs done — nails still count toward lifetime total / leaderboard.
                break
            }

            let needed = job.nailsRequired - state.currentJobProgress
            if remaining < needed {
                state.currentJobProgress += remaining
                remaining = 0
            } else {
                remaining -= needed
                completed.append(job)
                bucks += job.builderBucksReward
                state.builderBucks += job.builderBucksReward
                state.currentJobIndex += 1
                state.currentJobProgress = 0
            }
        }

        notify()
        return HammerResult(nailsAdded: amount, jobsCompleted: completed, builderBucksEarned: bucks)
    }

    // MARK: - Upgrades

    @discardableResult
    func buyNextHandle() -> PurchaseResult {
        guard let next = nextHandle else {
            return PurchaseResult(success: false, message: "You already own the Titanium Core.")
        }
        guard state.builderBucks >= next.cost else {
            return PurchaseResult(success: false, message: "Need \(next.cost) Builder Bucks for \(next.name).")
        }
        state.builderBucks -= next.cost
        state.handleTier += 1
        notify()
        return PurchaseResult(success: true, message: "Equipped \(next.name)! \(next.nailsPerHit) nails per hit.")
    }

    @discardableResult
    func buyHelper(id: String) -> PurchaseResult {
        guard let helper = GameCatalog.helper(id: id) else {
            return PurchaseResult(success: false, message: "Unknown helper.")
        }
        let owned = state.helperCounts[id] ?? 0
        let cost = GameCatalog.helperCost(id: id, owned: owned)
        guard state.builderBucks >= cost else {
            return PurchaseResult(success: false, message: "Need \(cost) Builder Bucks for \(helper.name).")
        }
        state.builderBucks -= cost
        state.helperCounts[id] = owned + 1
        notify()
        return PurchaseResult(success: true, message: "Hired \(helper.name). Crew size: \(owned + 1).")
    }

    func helperCost(id: String) -> Int {
        GameCatalog.helperCost(id: id, owned: state.helperCounts[id] ?? 0)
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
        notify()
        return true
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

        guard result.nailsAdded > 0 || result.builderBucksEarned > 0 else {
            return OfflineProgressSummary(
                secondsAway: elapsed,
                cappedSeconds: capped,
                nailsEarned: 0,
                builderBucksEarned: 0,
                jobsCompleted: 0
            )
        }

        return OfflineProgressSummary(
            secondsAway: elapsed,
            cappedSeconds: capped,
            nailsEarned: result.nailsAdded,
            builderBucksEarned: state.builderBucks - beforeBucks,
            jobsCompleted: state.currentJobIndex - beforeJob
        )
    }

    func markSaved(at date: Date = Date()) {
        state.lastSaveDate = date
    }

    func replaceState(_ newState: GameState) {
        state = GameState.migrated(from: newState)
        nailRemainder = 0
        notify()
    }

    private func notify() {
        onStateChange?()
    }
}
