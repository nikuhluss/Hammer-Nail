import Foundation
import Testing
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

        #expect(state.schemaVersion == GameState.currentSchemaVersion)
        #expect(state.totalNailsHammered == 5_000_000)
        #expect(state.currentJobIndex == 9)
        #expect(state.handleTier == 5)
        #expect(state.helperCounts["apprentice"] == 25)
        #expect(state.helperCounts["crane"] == 3)
        #expect(state.hasProHammer)
        #expect(state.purchasedBuilderBucks == 1_500)
        #expect(state.creditedTransactionIDs == ["tx-1"])
        // ×2.2 needs two doublings, plus one for the perk ranks.
        #expect(state.housesBuilt == 3)
        #expect(state.lifetimeWorkOrdersCompleted == 6 && state.lifetimeGoldenNailsCaught == 9)

        // Halfway through the old job is halfway through the new one.
        let job = GameCatalog.jobs[9]
        #expect(state.currentJobProgress == job.nailsRequired / 2)

        // Finishing the job still pays its whole reward.
        let model = GameModel(state: state)
        model.applyNails(job.nailsRequired - state.currentJobProgress)
        // 1,500 is the refund for the retired synergy.
        #expect(model.state.builderBucks == 10_500 + (job.nailsRequired - job.nailsRequired / 2) + job.builderBucksReward)
    }

    @Test func migrationRunsOnlyOnce() {
        let once = GameState.migrated(from: legacySave(job: 8, progress: 30_000, runNails: 50_000))
        #expect(GameState.migrated(from: once) == once)
    }

    @Test func aWaitingRenovationIsAFinishedHouse() {
        for (orders, nails) in [(0, 3_213_370), (7, 4_500_000), (200, 5_000_000_000)] {
            let index = GameCatalog.jobs.count + orders
            let model = GameModel(state: legacySave(job: index, progress: 50_000, runNails: nails))
            #expect(model.houseProgress.isDone)
            #expect(model.state.currentJobProgress < (model.currentJob?.nailsRequired ?? 0))
        }
        #expect(!GameModel(state: legacySave(job: 8, progress: 30_000, runNails: 50_000)).houseProgress.isDone)
    }

    @Test func paidCratesKeepTheirAmountsAndTheirWorth() {
        #expect(GameCatalog.crateBuilderBucks.values.sorted() == [500, 1_500, 4_000, 10_000])
        let early = GameModel()
        early.creditBuilderBucks(500, transactionID: "a")
        #expect(early.state.builderBucks == 500)

        var state = GameState.fresh()
        state.helperCounts["crane"] = 20
        let late = GameModel(state: state)
        late.creditBuilderBucks(500, transactionID: "b")
        #expect(late.state.builderBucks >= Int(late.nailsPerSecond * 900))
        #expect(late.state.purchasedBuilderBucks == 500)
    }

    @Test func migrationHandlesOutOfRangeValues() {
        let state = GameState.migrated(from: legacySave(job: 5, progress: 99_999, runNails: Int.max / 2))
        #expect(state.currentJobProgress == GameCatalog.jobs[5].nailsRequired - 1)
        let model = GameModel(state: state)
        #expect(model.applyNails(1).jobsCompleted.count == 1)
    }

    // MARK: - Reveals and nudges

    @Test func featuresStayHiddenUntilUseful() {
        var state = GameState.fresh()
        #expect(ProgressionReveal.visibleHelperCount(state: state) == 1)

        let start = Date(timeIntervalSinceReferenceDate: 0)
        let model = GameModel(state: state, now: start)
        #expect(model.updateActiveEvents(now: start.addingTimeInterval(600)) == nil)

        state.currentJobIndex = 3
        state.helperCounts["nailgun"] = 1
        #expect(ProgressionReveal.goldenNailUnlocked(state: state))
        #expect(ProgressionReveal.visibleHelperCount(state: state) == 3)

        state.housesBuilt = 1
        state.currentJobIndex = 0
        state.helperCounts = [:]
        #expect(ProgressionReveal.goldenNailUnlocked(state: state))
    }

    @Test func crateBuyerSeesAndCanHireAnyAffordableHelper() {
        let model = GameModel()
        model.creditBuilderBucks(GameCatalog.helpers[3].baseCost, transactionID: "crate")
        #expect(ProgressionReveal.visibleHelperCount(state: model.state) == 5)
        #expect(model.buyHelper(id: "pneumatic").success)
    }

    @Test func nudgesPointAtNewlyAvailableFeatures() {
        var state = GameState.fresh()
        state.handleTier = 2
        state.builderBucks = 60
        let cue = NextGoalAdvisor.cue(for: GameModel(state: state))
        #expect(cue.kind == .helper(name: "Apprentice", cost: 15))
        #expect(NextGoalAdvisor.isNudge(cue))
        #expect(ProgressionReveal.destination(for: cue.kind) == .store(.crew))
    }
}
