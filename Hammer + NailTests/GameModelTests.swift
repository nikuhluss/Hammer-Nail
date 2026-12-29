import Foundation
import Testing
@testable import HammerAndNail

struct GameModelTests {

    @Test func freshStateStartsAtFirstJob() {
        let model = GameModel(state: .fresh())
        #expect(model.state.currentJobIndex == 0)
        #expect(model.state.builderBucks == 0)
        #expect(model.state.handleTier == 0)
        #expect(model.state.schemaVersion == GameState.currentSchemaVersion)
        #expect(model.nailsPerHit == 1)
        #expect(model.currentJob?.name == "Hang a Picture Frame")
    }

    @Test func hammeringCompletesJobAndPaysBuilderBucks() {
        let model = GameModel(state: .fresh())
        let firstJob = GameCatalog.jobs[0]
        var completed = false

        while model.state.currentJobIndex == 0 {
            let result = model.hammer()
            if !result.jobsCompleted.isEmpty {
                completed = true
                #expect(result.jobsCompleted.first?.id == firstJob.id)
                #expect(result.builderBucksEarned == firstJob.builderBucksReward)
            }
        }

        #expect(completed)
        #expect(model.state.builderBucks == firstJob.builderBucksReward)
        #expect(model.state.currentJobIndex == 1)
        #expect(model.state.currentJobProgress == 0)
        #expect(model.state.totalNailsHammered >= firstJob.nailsRequired)
    }

    @Test func nailsPerTapMatchesHandleTierAndProMultiplier() {
        var state = GameState.fresh()
        let model = GameModel(state: state)
        #expect(model.nailsPerHit == 1)

        state.handleTier = 3 // Hickory = 12
        state.hasProHammer = false
        model.replaceState(state)
        #expect(model.nailsPerHit == 12)

        state.hasProHammer = true
        model.replaceState(state)
        #expect(model.nailsPerHit == 24) // 12 * 2
    }

    @Test func firstHandleUpgradeAffordableAfterEarlyJobs() {
        var state = GameState.fresh()
        // First job payout alone covers Worn Grip.
        state.builderBucks = GameCatalog.jobs[0].builderBucksReward
        let model = GameModel(state: state)

        let next = model.nextHandle
        #expect(next?.id == "worn")
        #expect(next?.cost == 15)
        #expect(model.state.builderBucks >= next!.cost)

        let result = model.buyNextHandle()
        #expect(result.success)
        #expect(model.state.handleTier == 1)
        #expect(model.nailsPerHit == 2)
        #expect(model.state.builderBucks == GameCatalog.jobs[0].builderBucksReward - 15)
    }

    @Test func handleCostsIncreaseAndCapAtTitanium() {
        var state = GameState.fresh()
        state.builderBucks = 1_000_000
        let model = GameModel(state: state)

        for expectedTier in 1..<GameCatalog.handles.count {
            let result = model.buyNextHandle()
            #expect(result.success)
            #expect(model.state.handleTier == expectedTier)
        }

        let final = model.buyNextHandle()
        #expect(!final.success)
        #expect(model.nextHandle == nil)
        #expect(model.nailsPerHit == GameCatalog.handles.last!.nailsPerHit)
    }

    @Test func helperCostGrowsLikeCookieClicker() {
        let first = GameCatalog.helperCost(id: "apprentice", owned: 0)
        let second = GameCatalog.helperCost(id: "apprentice", owned: 1)
        let tenth = GameCatalog.helperCost(id: "apprentice", owned: 10)
        #expect(first == 60)
        #expect(second == Int((60.0 * 1.15).rounded()))
        #expect(second > first)
        #expect(tenth > second)
        #expect(tenth == Int((60.0 * pow(1.15, 10)).rounded()))
    }

    @Test func buyingHelpersAddsNailsPerSecond() {
        var state = GameState.fresh()
        state.builderBucks = 10_000
        let model = GameModel(state: state)

        #expect(model.nailsPerSecond == 0)
        let hire = model.buyHelper(id: "apprentice")
        #expect(hire.success)
        #expect(model.state.helperCounts["apprentice"] == 1)
        #expect(abs(model.nailsPerSecond - 0.3) < 0.0001)

        // Nail Gun unlocks via previous helper ownership (chain) or Birdhouse chapter.
        _ = model.buyHelper(id: "nailgun")
        #expect(abs(model.nailsPerSecond - 1.5) < 0.0001)
    }

    @Test func tickProducesNailsFromHelpers() {
        var state = GameState.fresh()
        state.helperCounts["apprentice"] = 2 // 0.6 nps
        let model = GameModel(state: state)

        let result = model.tick(delta: 5)
        #expect(result.nailsAdded == 3) // floor(0.6 * 5)
        #expect(model.state.totalNailsHammered == 3)
        #expect(model.state.currentJobProgress == 3)
    }

    @Test func offlineProgressIsCappedAtEightHoursWithoutPro() {
        var state = GameState.fresh()
        state.helperCounts["pneumatic"] = 1 // 28 nps
        state.lastSaveDate = Date().addingTimeInterval(-24 * 60 * 60) // 24h away
        let model = GameModel(state: state)

        let summary = model.applyOfflineProgress()
        #expect(summary != nil)
        #expect(summary!.cappedSeconds == GameCatalog.offlineCapSeconds)
        let expectedNails = Int(28.0 * GameCatalog.offlineCapSeconds)
        #expect(summary!.nailsEarned == expectedNails)
    }

    @Test func offlineProgressUsesSixteenHourCapWithPro() throws {
        var state = GameState.fresh()
        state.hasProHammer = true
        state.helperCounts["apprentice"] = 2 // 0.6 base → 1.2 with Pro
        state.lastSaveDate = Date().addingTimeInterval(-48 * 60 * 60)
        let model = GameModel(state: state)

        let summary = try #require(model.applyOfflineProgress())
        #expect(summary.cappedSeconds == GameCatalog.proOfflineCapSeconds)
        let expectedNails = Int(1.2 * GameCatalog.proOfflineCapSeconds)
        #expect(summary.nailsEarned == expectedNails)
    }

    @Test func proHammerDoublesProductionAndRaisesOfflineCap() {
        var state = GameState.fresh()
        state.helperCounts["apprentice"] = 2 // 0.6 base nps
        state.hasProHammer = true
        let model = GameModel(state: state)

        #expect(model.nailsPerHit == 2)
        #expect(abs(model.nailsPerSecond - 1.2) < 0.0001)
        #expect(model.offlineCapSeconds == GameCatalog.proOfflineCapSeconds)
        #expect(GameCatalog.proProductionMultiplier == 2.0)
        #expect(GameCatalog.offlineCapSeconds == 8 * 60 * 60)
        #expect(GameCatalog.proOfflineCapSeconds == 16 * 60 * 60)
    }

    @Test func consumableCreditsAreIdempotentByTransactionID() {
        let model = GameModel(state: .fresh())
        let first = model.creditBuilderBucks(500, transactionID: "tx-1")
        let second = model.creditBuilderBucks(500, transactionID: "tx-1")
        #expect(first)
        #expect(!second)
        #expect(model.state.builderBucks == 500)
    }

    @Test func crateProductGrantsMatchCatalogAmounts() {
        let model = GameModel(state: .fresh())
        for (productID, amount) in GameCatalog.crateBuilderBucks {
            #expect(ProductIDs.consumableIDs.contains(productID))
            let credited = model.creditBuilderBucks(amount, transactionID: "crate-\(productID)")
            #expect(credited)
        }
        let expectedTotal = GameCatalog.crateBuilderBucks.values.reduce(0, +)
        #expect(model.state.builderBucks == expectedTotal)
    }

    @Test func entitlementRefreshDoesNotWipeBuilderBucks() {
        // Simulates StoreManager updating only non-consumable ownership while BB stay in GameState.
        var state = GameState.fresh()
        state.builderBucks = 1_500
        state.creditedTransactionIDs = ["crate-tx"]
        let model = GameModel(state: state)

        model.setProHammer(true)
        #expect(model.state.builderBucks == 1_500)
        #expect(model.state.creditedTransactionIDs.contains("crate-tx"))
        #expect(model.state.hasProHammer)
    }

    @Test func finishingJobsUnlocksNextSequentially() {
        var state = GameState.fresh()
        state.handleTier = GameCatalog.handles.count - 1
        let model = GameModel(state: state)

        for index in 0..<GameCatalog.jobs.count {
            let job = GameCatalog.jobs[index]
            #expect(model.state.currentJobIndex == index)
            _ = model.applyNails(job.nailsRequired)
            #expect(model.state.currentJobIndex == index + 1)
        }

        #expect(model.isAllJobsComplete)
        #expect(model.isAllMainJobsComplete)
        // Phase 2: Work Orders continue after the main board.
        #expect(model.currentJob?.id == "workorder-1")
        #expect(model.isOnWorkOrder)
    }

    @Test func jobBoardPaysExactBuilderBucksTotals() {
        var state = GameState.fresh()
        state.handleTier = GameCatalog.handles.count - 1
        let model = GameModel(state: state)
        let expected = GameCatalog.jobs.reduce(0) { $0 + $1.builderBucksReward }

        for job in GameCatalog.jobs {
            _ = model.applyNails(job.nailsRequired)
        }

        #expect(model.state.builderBucks == expected)
        #expect(model.isAllJobsComplete)
    }

    @Test func buyHelperRejectsUnknownAndInsufficientFunds() {
        let model = GameModel(state: .fresh())
        #expect(!model.buyHelper(id: "not-a-helper").success)
        #expect(!model.buyHelper(id: "crane").success)
        #expect(model.state.helperCounts["crane"] == 0)
    }
}
