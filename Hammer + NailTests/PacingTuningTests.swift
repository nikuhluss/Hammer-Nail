import Foundation
import Testing
import UIKit
@testable import HammerAndNail

struct PacingTuningTests {

    // MARK: - Save compatibility

    private func legacySave(job: Int, progress: Int, runNails: Int = 0) -> GameState {
        var state = GameState.fresh()
        state.schemaVersion = 4
        state.currentJobIndex = job
        state.currentJobProgress = progress
        state.runNailsHammered = runNails
        state.totalNailsHammered = runNails
        return state
    }

    @Test func v4SaveKeepsEverythingOwned() throws {
        let json = """
        {
          "schemaVersion": 4,
          "totalNailsHammered": 5000000,
          "runNailsHammered": 200000,
          "builderBucks": 9000,
          "purchasedBuilderBucks": 1500,
          "currentJobIndex": 9,
          "currentJobProgress": 55000,
          "handleTier": 5,
          "helperCounts": {"apprentice": 25, "crane": 3},
          "lastSaveDate": 100,
          "hasProHammer": true,
          "creditedTransactionIDs": ["tx-1"],
          "blueprints": 4,
          "totalBlueprintsEarned": 12,
          "renovationCount": 1,
          "blueprintPerkRanks": {"crewDiscount": 2},
          "unlockedSynergies": ["nailgunTapAssist"],
          "dailyCheckInDayKey": "2026-12-01",
          "dailyCheckInStreak": 3,
          "lifetimeCompletedJobIDs": ["picture", "cabin"],
          "lifetimeWorkOrdersCompleted": 6,
          "lifetimeGoldenNailsCaught": 9
        }
        """
        let raw = try JSONDecoder().decode(GameState.self, from: Data(json.utf8))
        let state = GameState.migrated(from: raw)

        #expect(state.schemaVersion == 5)
        #expect(state.totalNailsHammered == 5_000_000)
        #expect(state.currentJobIndex == 9)
        #expect(state.handleTier == 5)
        #expect(state.helperCounts["apprentice"] == 25)
        #expect(state.helperCounts["crane"] == 3)
        #expect(state.hasProHammer)
        #expect(state.purchasedBuilderBucks == 1_500)
        #expect(state.creditedTransactionIDs == ["tx-1"])
        #expect(state.blueprints == 4 && state.totalBlueprintsEarned == 12 && state.renovationCount == 1)
        #expect(state.blueprintPerkRanks["crewDiscount"] == 2)
        #expect(state.unlockedSynergies == ["nailgunTapAssist"])
        #expect(state.dailyCheckInStreak == 3)
        #expect(state.lifetimeWorkOrdersCompleted == 6 && state.lifetimeGoldenNailsCaught == 9)

        // Halfway through the old job is halfway through the new one.
        let job = GameCatalog.jobs[9]
        #expect(state.currentJobProgress == job.nailsRequired / 2)

        // Finishing the job still pays its whole reward.
        let model = GameModel(state: state)
        model.applyNails(job.nailsRequired - state.currentJobProgress)
        #expect(model.state.builderBucks == 9_000 + job.builderBucksReward)
    }

    @Test func migrationRunsOnlyOnce() {
        let once = GameState.migrated(from: legacySave(job: 8, progress: 30_000, runNails: 50_000))
        #expect(GameState.migrated(from: once) == once)
    }

    @Test func migrationKeepsPendingBlueprints() {
        for (orders, nails) in [(0, 3_213_370), (7, 4_500_000), (30, 90_000_000), (200, 5_000_000_000)] {
            let index = GameCatalog.jobs.count + orders
            let legacy = 6 + orders + Int(floor(sqrt(Double(nails) / 100_000)))
            let state = GameState.migrated(from: legacySave(job: index, progress: 50_000, runNails: nails))
            let model = GameModel(state: state)
            #expect(model.renovationPreview?.blueprintsToEarn == legacy)
            #expect(state.currentJobProgress < (model.currentJob?.nailsRequired ?? 0))
        }
    }

    @Test func migrationHandlesOutOfRangeValues() {
        let state = GameState.migrated(from: legacySave(job: 5, progress: 99_999, runNails: Int.max / 2))
        #expect(state.currentJobProgress == GameCatalog.jobs[5].nailsRequired - 1)
        let model = GameModel(state: state)
        #expect(model.applyNails(1).jobsCompleted.count == 1)
    }

    @Test func retuneNeverWeakensOwnedUpgrades() {
        let legacyHelpers: [(Int, Double)] = [(50, 0.5), (200, 2), (1_000, 10), (5_000, 50), (25_000, 250)]
        for (helper, old) in zip(GameCatalog.helpers, legacyHelpers) {
            #expect(helper.baseCost <= old.0)
            #expect(helper.nailsPerSecond >= old.1)
        }
        let legacyHandles = [(1, 0), (2, 15), (4, 75), (8, 250), (16, 800), (35, 2_500), (75, 10_000)]
        for (handle, old) in zip(GameCatalog.handles, legacyHandles) {
            #expect(handle.nailsPerHit >= old.0)
            #expect(handle.cost <= old.1)
        }
        let legacyRewards = [30, 55, 110, 250, 600, 1_600, 4_500, 15_000, 60_000, 175_000, 420_000, 1_000_000, 2_500_000]
        #expect(zip(GameCatalog.jobs, legacyRewards).allSatisfy { $0.builderBucksReward >= $1 })
        for (rank, old) in [50, 200, 1_000, 5_000, 25_000].enumerated() {
            #expect(Phase3Catalog.starterToolboxBuilderBucks(rank: rank + 1) >= old)
        }
        #expect(GameCatalog.crateBuilderBucks.values.sorted() == [500, 1_500, 4_000, 10_000])
    }

    // MARK: - Stage payments

    @Test func stagePaymentsAddUpToTheFullReward() {
        for index in [4, 8, 12, 13] {
            var state = GameState.fresh()
            state.currentJobIndex = index
            let model = GameModel(state: state)
            let job = model.currentJob!
            let step = job.nailsRequired / 37
            var reported = 0
            var payments = 0
            while model.state.currentJobIndex == index {
                let left = job.nailsRequired - model.state.currentJobProgress
                let result = model.applyNails(min(step, left))
                reported += result.builderBucksEarned
                if result.builderBucksEarned > 0 { payments += 1 }
            }
            #expect(reported == job.builderBucksReward)
            #expect(model.state.builderBucks == job.builderBucksReward)
            #expect(payments == GameCatalog.stagePaymentCount(for: job) + 1)
        }
    }

    @Test func offlineStagePaymentIsReported() throws {
        let start = Date(timeIntervalSinceReferenceDate: 0)
        var state = GameState.fresh(now: start)
        state.currentJobIndex = 4
        state.helperCounts["framing"] = 1 // 15/s
        let model = GameModel(state: state)
        let summary = try #require(model.applyOfflineProgress(now: start.addingTimeInterval(60)))
        #expect(summary.jobsCompleted == 0)
        #expect(summary.builderBucksEarned == GameCatalog.stagePaymentAmount(for: GameCatalog.jobs[4]))
    }

    @Test func starterToolboxBoughtAtRunStartPaysNow() {
        var state = GameState.fresh()
        state.currentJobIndex = GameCatalog.jobs.count
        let model = GameModel(state: state)
        #expect(model.performBlueprintRenovation().success)
        #expect(model.buyBlueprintPerkRank(.starterToolbox).success)
        #expect(model.state.builderBucks == Phase3Catalog.starterToolboxBuilderBucks(rank: 1))

        var later = model.state
        later.currentJobIndex = 6
        let midRun = GameModel(state: later)
        #expect(midRun.buyBlueprintPerkRank(.starterToolbox).success)
        #expect(midRun.state.builderBucks == later.builderBucks)
    }

    // MARK: - Reveals and nudges

    @Test func featuresStayHiddenUntilUseful() {
        var state = GameState.fresh()
        #expect(!ProgressionReveal.showsPerksTab(state: state))
        #expect(!ProgressionReveal.showsSynergies(state: state))
        #expect(!ProgressionReveal.showsDailyBonus(state: state))
        #expect(ProgressionReveal.visibleHelperCount(state: state) == 1)

        let start = Date(timeIntervalSinceReferenceDate: 0)
        let model = GameModel(state: state, now: start)
        #expect(model.updateActiveEvents(now: start.addingTimeInterval(600)) == nil)

        state.currentJobIndex = 3
        state.helperCounts["nailgun"] = 1
        #expect(ProgressionReveal.goldenNailUnlocked(state: state))
        #expect(ProgressionReveal.showsDailyBonus(state: state))
        #expect(ProgressionReveal.showsSynergies(state: state))
        #expect(ProgressionReveal.visibleHelperCount(state: state) == 3)

        state.renovationCount = 1
        state.currentJobIndex = 0
        state.helperCounts = [:]
        #expect(ProgressionReveal.showsPerksTab(state: state))
        #expect(ProgressionReveal.goldenNailUnlocked(state: state))
        #expect(ProgressionReveal.visibleHelperCount(state: state) == GameCatalog.helpers.count)
    }

    @Test func crateBuyerSeesAndCanHireAnyAffordableHelper() {
        let model = GameModel()
        model.creditBuilderBucks(10_000, transactionID: "crate")
        #expect(ProgressionReveal.visibleHelperCount(state: model.state) == 5)
        #expect(model.buyHelper(id: "pneumatic").success)
    }

    @Test func nudgesPointAtNewlyAvailableFeatures() {
        var state = GameState.fresh()
        state.handleTier = 2
        state.builderBucks = 60
        var cue = NextGoalAdvisor.cue(for: GameModel(state: state))
        #expect(cue.kind == .helper(name: "Apprentice", cost: 40))
        #expect(NextGoalAdvisor.isNudge(cue))
        #expect(ProgressionReveal.tab(for: cue.kind) == .helpers)

        state.helperCounts["nailgun"] = 3
        state.builderBucks = 2_000
        cue = NextGoalAdvisor.cue(for: GameModel(state: state))
        #expect(cue.kind == .synergy(name: CrewSynergyID.nailgunTapAssist.displayName, cost: 1_500))

        state.currentJobIndex = GameCatalog.jobs.count
        state.runNailsHammered = 55_000_000
        let model = GameModel(state: state)
        #expect(NextGoalAdvisor.cue(for: model).kind == .renovation)
        #expect(ProgressionReveal.tab(for: .renovation) == .jobs)

        model.performBlueprintRenovation()
        cue = NextGoalAdvisor.cue(for: model)
        #expect(ProgressionReveal.tab(for: cue.kind) == .perks)
    }

    @Test @MainActor func yardOpensOnTheGoalTabAndHidesPerksEarly() throws {
        func segments(_ yard: YardViewController) throws -> UISegmentedControl {
            yard.loadViewIfNeeded()
            return try #require(yard.view.subviews.compactMap { $0 as? UISegmentedControl }.first)
        }
        let early = YardViewController(gameModel: GameModel())
        early.initialTab = .jobs
        let control = try segments(early)
        #expect(control.numberOfSegments == 3)
        #expect(control.titleForSegment(at: control.selectedSegmentIndex) == "Jobs")
        let table = try #require(early.view.subviews.compactMap { $0 as? UITableView }.first)
        #expect(table.numberOfRows(inSection: 0) == GameCatalog.jobs.count)

        var state = GameState.fresh()
        state.renovationCount = 1
        state.blueprints = 5
        let veteran = YardViewController(gameModel: GameModel(state: state))
        veteran.initialTab = .perks
        let full = try segments(veteran)
        #expect(full.numberOfSegments == 4)
        #expect(full.titleForSegment(at: full.selectedSegmentIndex) == "Perks")
    }

    @Test func smallRelativeGainIsNotCalledStrong() {
        let hint = RenovationSummary.timingHint(
            blueprintsToEarn: 11, currentMultiplier: 11, resultingMultiplier: 12.1, renovationCount: 9
        )
        #expect(hint.kind == .early)
    }
}
