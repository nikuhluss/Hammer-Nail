import Foundation
import Testing
@testable import HammerAndNail

struct Phase3ProgressionTests {

    // MARK: - Golden Nail & Foreman Rush

    @Test func goldenNailSpawnAndExpiryArePureUpside() {
        var engine = ActiveEventEngine.fresh(now: Date(timeIntervalSinceReferenceDate: 0), luckyRank: 0, roll: 0)
        #expect(engine.activeNail == nil)

        let spawn = engine.considerSpawn(
            now: Date(timeIntervalSinceReferenceDate: 200),
            luckyRank: 0,
            burst: 640,
            intervalRoll: 0.5,
            rewardRoll: 0.9 // burst
        )
        #expect(spawn != nil)
        #expect(spawn?.rewardKind == .builderBucksBurst)
        #expect(spawn?.burstBuilderBucks == 640)

        // Missing the nail — prune after catch window, no penalty state.
        engine.pruneExpired(now: spawn!.expiresAt.addingTimeInterval(0.1))
        #expect(engine.activeNail == nil)
        #expect(engine.claim(now: Date(timeIntervalSinceReferenceDate: 999), luckyRank: 0) == nil)
    }

    @Test func claimingGoldenNailStartsForemanRushMultiplier() {
        let now = Date()
        var state = GameState.fresh(now: now)
        state.helperCounts["framing"] = 1 // 8 nps base
        let model = GameModel(state: state, now: now)
        #expect(abs(model.nailsPerSecond - 8.0) < 0.0001)

        var events = ActiveEventEngine.fresh(now: now, luckyRank: 0, roll: 0)
        events.activeNail = GoldenNailSpawn(
            spawnedAt: now,
            expiresAt: now.addingTimeInterval(Phase3Catalog.goldenNailCatchWindow),
            rewardKind: .foremanRush,
            burstBuilderBucks: 0
        )
        model.setActiveEventsForTesting(events)

        let claim = model.claimGoldenNail(now: now)
        guard case .foremanRush(let duration, let multiplier) = claim else {
            Issue.record("Expected foreman rush claim, got \(String(describing: claim))")
            return
        }
        #expect(multiplier == Phase3Catalog.foremanRushMultiplier)
        #expect(abs(duration - Phase3Catalog.foremanRushDuration(luckyRank: 0)) < 0.001)
        #expect(abs(model.nailsPerSecond - 56.0) < 0.0001)
        #expect(model.nailsPerHit == 7) // 1 × 7 rush
    }

    @Test func burstFollowsTheCrewAndPaysBeforeTheFirstHire() {
        #expect(GameModel().goldenNailBurst == Phase3Catalog.goldenNailBurstSwings)
        var state = GameState.fresh()
        state.helperCounts["framing"] = 10
        let model = GameModel(state: state)
        #expect(model.goldenNailBurst == Int(model.nailsPerSecond * 90) + 20)

        let now = Date()
        var events = ActiveEventEngine.fresh(now: now, luckyRank: 0, roll: 0)
        events.activeNail = GoldenNailSpawn(
            spawnedAt: now, expiresAt: now.addingTimeInterval(10),
            rewardKind: .builderBucksBurst, burstBuilderBucks: model.goldenNailBurst
        )
        model.setActiveEventsForTesting(events)
        #expect(model.claimGoldenNail(now: now) != nil)
        #expect(model.state.builderBucks == model.goldenNailBurst)
    }

    @Test func luckyJobsiteLengthensRushAndSpeedsSpawns() {
        let base = Phase3Catalog.goldenNailInterval(luckyRank: 0, roll: 0.5)
        let lucky = Phase3Catalog.goldenNailInterval(luckyRank: 5, roll: 0.5)
        #expect(lucky < base)
        #expect(Phase3Catalog.foremanRushDuration(luckyRank: 5)
            == Phase3Catalog.foremanRushBaseDuration + 20)
    }

    // MARK: - Blueprint Perk Tree

    @Test func buyingPerkSpendsUnspentBlueprintsButKeepsLifetimeMultiplier() {
        var state = GameState.fresh()
        state.blueprints = 5
        state.totalBlueprintsEarned = 5
        let model = GameModel(state: state)
        let beforeMult = model.blueprintMultiplier
        #expect(abs(beforeMult - 1.5) < 0.0001)

        let result = model.buyBlueprintPerkRank(.perfectStrike)
        #expect(result.success)
        #expect(model.state.blueprints == 4)
        #expect(model.state.totalBlueprintsEarned == 5)
        #expect(model.blueprintPerkRank(.perfectStrike) == 1)
        #expect(abs(model.blueprintMultiplier - beforeMult) < 0.0001)
    }

    @Test func perkEffectsMatchCatalogMath() {
        #expect(Phase3Catalog.strongArmMultiplier(rank: 0) == 1)
        #expect(Phase3Catalog.strongArmMultiplier(rank: 5) == 2.25)
        #expect(Phase3Catalog.offlineCapBonusSeconds(rank: 3) == 6 * 3600)
        #expect(Phase3Catalog.offlineEfficiency(rank: 2) == 1.2)
        #expect(Phase3Catalog.starterToolboxBuilderBucks(rank: 3) == 50_000)
        #expect(Phase3Catalog.crewDiscountMultiplier(rank: 5) == 0.75)
    }

    @Test func renovationKeepsPerksAndAppliesStarterToolbox() throws {
        var state = GameState.fresh()
        state.currentJobIndex = GameCatalog.jobs.count
        state.runNailsHammered = 1_000_000
        state.blueprints = 3
        state.totalBlueprintsEarned = 3
        state.builderBucks = 100
        state.purchasedBuilderBucks = 40
        state.blueprintPerkRanks[BlueprintPerkID.starterToolbox.rawValue] = 2
        state.blueprintPerkRanks[BlueprintPerkID.crewDiscount.rawValue] = 1

        let model = GameModel(state: state)
        let preview = try #require(model.renovationPreview)
        #expect(model.performBlueprintRenovation().success)

        #expect(model.blueprintPerkRank(.starterToolbox) == 2)
        #expect(model.blueprintPerkRank(.crewDiscount) == 1)
        let starter = Phase3Catalog.starterToolboxBuilderBucks(rank: 2)
        #expect(model.state.builderBucks == 40 + starter)
        #expect(model.state.purchasedBuilderBucks == 40)
        #expect(model.state.blueprints == 3 + preview.blueprintsToEarn)
        #expect(model.state.totalBlueprintsEarned == 3 + preview.blueprintsToEarn)
        #expect(model.state.helperCounts.values.allSatisfy { $0 == 0 })
    }

    @Test func crewDiscountLowersHelperHireCost() {
        var state = GameState.fresh()
        state.blueprintPerkRanks[BlueprintPerkID.crewDiscount.rawValue] = 5 // 25% off
        state.builderBucks = 10_000
        let model = GameModel(state: state)
        let base = GameCatalog.helperCost(id: "apprentice", owned: 0)
        let discounted = model.helperCost(id: "apprentice")
        #expect(discounted == max(1, Int((Double(base) * 0.75).rounded())))
        #expect(model.buyHelper(id: "apprentice").success)
        #expect(model.state.builderBucks == 10_000 - discounted)
    }

    // MARK: - Offline Welcome Back

    @Test func unseenOfflineSummariesMerge() {
        let first = OfflineProgressSummary(secondsAway: 100, cappedSeconds: 80, nailsEarned: 5, builderBucksEarned: 10, jobsCompleted: 1, completedJobNames: ["A"])
        let second = OfflineProgressSummary(secondsAway: 50, cappedSeconds: 50, nailsEarned: 3, builderBucksEarned: 20, jobsCompleted: 1, completedJobNames: ["B"])
        let merged = first.merged(with: second)
        #expect(merged == OfflineProgressSummary(secondsAway: 150, cappedSeconds: 130, nailsEarned: 8, builderBucksEarned: 30, jobsCompleted: 2, completedJobNames: ["A", "B"]))
        let notes = WelcomeBackViewController.notes(for: merged)
        #expect(notes.count == 2)
        #expect(notes[0].contains("Offline cap applied"))
        #expect(notes[0].contains(ConstructionTheme.formatDuration(130)))
        #expect(notes[0].contains(ConstructionTheme.formatDuration(150)))
        #expect(notes[1] == "Finished: A, B")
    }

    @Test func offlineSummaryIncludesCompletedJobNames() throws {
        var state = GameState.fresh()
        state.handleTier = GameCatalog.handles.count - 1
        state.helperCounts["crane"] = 10
        state.currentJobIndex = 0
        state.lastSaveDate = Date().addingTimeInterval(-3_600)
        let model = GameModel(state: state)
        let summary = try #require(model.applyOfflineProgress())
        #expect(summary.nailsEarned > 0)
        #expect(summary.jobsCompleted >= 1)
        #expect(!summary.completedJobNames.isEmpty)
        #expect(WelcomeBackViewController.notes(for: summary).contains { $0.hasPrefix("Finished: ") })
    }

    @Test func offlineCrewPerkExtendsCapAndEfficiency() {
        var state = GameState.fresh()
        state.blueprintPerkRanks[BlueprintPerkID.offlineCrew.rawValue] = 2
        state.helperCounts["framing"] = 1 // 8 nps
        state.lastSaveDate = Date().addingTimeInterval(-100_000)
        let model = GameModel(state: state)
        #expect(model.offlineCapSeconds == GameCatalog.offlineCapSeconds + 4 * 3600)
        #expect(abs(model.offlineEfficiency - 1.2) < 0.0001)

        let summary = model.applyOfflineProgress()!
        let expected = Int(model.offlineCapSeconds * model.offlineEfficiency * 8.0)
        #expect(summary.nailsEarned == expected)
    }

    // MARK: - Next Goal & pacing

    @Test func nextGoalPrefersAffordableHandle() {
        var state = GameState.fresh()
        state.builderBucks = 60
        state.helperCounts = Dictionary(uniqueKeysWithValues: GameCatalog.helpers.map { ($0.id, 1) })
        let model = GameModel(state: state)
        let cue = NextGoalAdvisor.cue(for: model)
        guard case .handle(let name, let cost) = cue.kind else {
            Issue.record("Expected handle goal, got \(cue.kind)")
            return
        }
        #expect(name == "Worn Grip")
        #expect(cost == 60)
        #expect(cue.detail.contains("In the Store"))
    }

    @Test func nextGoalReportsProgressTowardUnaffordablePurchase() {
        var state = GameState.fresh()
        state.builderBucks = 48
        state.helperCounts = Dictionary(uniqueKeysWithValues: GameCatalog.helpers.map { ($0.id, 40) })
        let cue = NextGoalAdvisor.cue(for: GameModel(state: state))
        guard case .handle = cue.kind else {
            Issue.record("Expected handle goal, got \(cue.kind)")
            return
        }
        #expect(cue.progress == 0.8)
    }

    @Test func earlyJobPacingStillIncreases() {
        for index in 1..<GameCatalog.jobs.count {
            #expect(GameCatalog.jobs[index].nailsRequired > GameCatalog.jobs[index - 1].nailsRequired)
            #expect(GameCatalog.jobs[index].builderBucksReward > GameCatalog.jobs[index - 1].builderBucksReward)
        }
    }
}
