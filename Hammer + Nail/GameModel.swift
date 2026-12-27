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

struct RenovationResult: Equatable {
    let success: Bool
    let message: String
    let blueprintsEarned: Int
}

struct GameState: Codable, Equatable {
    /// Bump when adding/renaming persisted fields. Load path migrates older payloads.
    /// v1 → v2: Phase 2 fields (blueprints, run nails, work-order-ready job board).
    static let currentSchemaVersion = 2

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
    /// Permanent Blueprint Renovation currency.
    var blueprints: Int
    /// How many times the player has completed Blueprint Renovation.
    var renovationCount: Int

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
            renovationCount: 0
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

        // v1 → v2: run nails default to lifetime total so mid-run prestige math stays fair.
        if previousSchema < 2 {
            if state.runNailsHammered <= 0 {
                state.runNailsHammered = state.totalNailsHammered
            }
        }
        state.runNailsHammered = max(0, state.runNailsHammered)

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

        state.schemaVersion = currentSchemaVersion
        return state
    }

    enum CodingKeys: String, CodingKey {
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
        case renovationCount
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
        renovationCount: Int = 0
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
        self.renovationCount = renovationCount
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
        try container.encode(renovationCount, forKey: .renovationCount)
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

    var blueprintMultiplier: Double {
        GameCatalog.blueprintMultiplier(blueprints: state.blueprints)
    }

    var productionMultiplier: Double {
        let pro = state.hasProHammer ? GameCatalog.proProductionMultiplier : 1.0
        return pro * blueprintMultiplier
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
            let owned = state.helperCounts[helper.id] ?? 0
            let milestone = GameCatalog.crewMilestoneMultiplier(owned: owned)
            return partial + Double(owned) * helper.nailsPerSecond * milestone
        }
        return base * productionMultiplier
    }

    /// Nails/sec contribution for one helper type (includes crew milestones, excludes global multipliers).
    func helperNailsPerSecond(id: String) -> Double {
        guard let helper = GameCatalog.helper(id: id) else { return 0 }
        let owned = state.helperCounts[id] ?? 0
        let milestone = GameCatalog.crewMilestoneMultiplier(owned: owned)
        return Double(owned) * helper.nailsPerSecond * milestone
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
            currentBlueprints: state.blueprints
        ) != nil
    }

    var renovationPreview: BlueprintRenovationPreview? {
        GameCatalog.renovationPreview(
            currentJobIndex: state.currentJobIndex,
            runNailsHammered: state.runNailsHammered,
            currentBlueprints: state.blueprints
        )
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
        state.runNailsHammered += amount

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
        spendBuilderBucks(next.cost)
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
        let quote = GameCatalog.helperBulkQuote(
            id: id,
            owned: owned,
            budget: state.builderBucks,
            buyQuantity: quantity
        )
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
        let keptHandleTier = state.handleTier
        let keptPro = state.hasProHammer
        let keptTX = state.creditedTransactionIDs
        let keptBlueprints = state.blueprints + earned
        let keptRenovations = state.renovationCount + 1
        let keptLifetimeNails = state.totalNailsHammered
        let keptSaveDate = state.lastSaveDate
        let keptPurchasedBucks = state.purchasedBuilderBucks

        state = GameState(
            schemaVersion: GameState.currentSchemaVersion,
            totalNailsHammered: keptLifetimeNails,
            runNailsHammered: 0,
            builderBucks: keptPurchasedBucks,
            purchasedBuilderBucks: keptPurchasedBucks,
            currentJobIndex: 0,
            currentJobProgress: 0,
            handleTier: keptHandleTier,
            helperCounts: Dictionary(uniqueKeysWithValues: GameCatalog.helpers.map { ($0.id, 0) }),
            lastSaveDate: keptSaveDate,
            hasProHammer: keptPro,
            creditedTransactionIDs: keptTX,
            blueprints: keptBlueprints,
            renovationCount: keptRenovations
        )
        nailRemainder = 0
        notify()

        let pct = Int((GameCatalog.blueprintBonusPerBlueprint * 100).rounded())
        return RenovationResult(
            success: true,
            message: "Blueprint Renovation complete! +\(earned) Blueprints (\(keptBlueprints) total, +\(pct)% each).",
            blueprintsEarned: earned
        )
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
