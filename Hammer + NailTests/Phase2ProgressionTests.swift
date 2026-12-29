import Foundation
import Testing
@testable import HammerAndNail

struct Phase2ProgressionTests {

    // MARK: - New job chapters

    @Test func phase2JobChaptersExtendPastBackyardShed() {
        #expect(GameCatalog.jobs.count == 13)
        #expect(GameCatalog.jobs[8].id == "shed")
        #expect(GameCatalog.jobs[8].nailsRequired == 210_000)

        let phase2 = Array(GameCatalog.jobs.suffix(from: GameCatalog.firstPhase2JobIndex))
        #expect(phase2.map(\.id) == ["treehouse", "barn", "tinyhouse", "cabin"])
        #expect(phase2[0].name == "Build a Treehouse")
        #expect(phase2[1].name == "Raise a Timber Barn")
        #expect(phase2[2].name == "Finish a Tiny House")
        #expect(phase2[3].name == "Build a Mountain Cabin")

        // Pacing: each chapter asks for more nails and pays more Builder Bucks.
        for index in 1..<GameCatalog.jobs.count {
            #expect(GameCatalog.jobs[index].nailsRequired > GameCatalog.jobs[index - 1].nailsRequired)
            #expect(GameCatalog.jobs[index].builderBucksReward > GameCatalog.jobs[index - 1].builderBucksReward)
        }

        #expect(GameCatalog.jobs[9].nailsRequired == 520_000)
        #expect(GameCatalog.jobs[9].builderBucksReward == 280_000)
        #expect(GameCatalog.jobs[12].nailsRequired == 8_000_000)
        #expect(GameCatalog.jobs[12].builderBucksReward == 4_200_000)
    }

    @Test func finishingShedUnlocksTreehouse() {
        var state = GameState.fresh()
        state.handleTier = GameCatalog.handles.count - 1
        state.currentJobIndex = 8
        let model = GameModel(state: state)
        #expect(model.currentJob?.id == "shed")
        _ = model.applyNails(GameCatalog.jobs[8].nailsRequired)
        #expect(model.state.currentJobIndex == 9)
        #expect(model.currentJob?.id == "treehouse")
        #expect(model.currentJob?.builderBucksReward == 280_000)
    }

    // MARK: - Work Orders

    @Test func workOrdersScaleAfterMainBoard() {
        let first = GameCatalog.workOrder(number: 1)
        let second = GameCatalog.workOrder(number: 2)
        let tenth = GameCatalog.workOrder(number: 10)

        #expect(first.id == "workorder-1")
        #expect(first.name == "Work Order #1")
        #expect(first.nailsRequired == Int((GameCatalog.workOrderBaseNails).rounded()))
        #expect(first.builderBucksReward == Int((GameCatalog.workOrderBaseReward).rounded()))

        #expect(second.nailsRequired > first.nailsRequired)
        #expect(second.builderBucksReward > first.builderBucksReward)
        #expect(tenth.nailsRequired > second.nailsRequired)
        #expect(tenth.builderBucksReward > second.builderBucksReward)

        let expectedNails = Int((GameCatalog.workOrderBaseNails * pow(GameCatalog.workOrderGrowth, 9)).rounded())
        #expect(tenth.nailsRequired == expectedNails)
    }

    @Test func completingMainBoardStartsWorkOrderOne() throws {
        var state = GameState.fresh()
        state.handleTier = GameCatalog.handles.count - 1
        state.currentJobIndex = GameCatalog.jobs.count - 1
        let model = GameModel(state: state)
        let cabin = try #require(model.currentJob)
        #expect(cabin.id == "cabin")
        _ = model.applyNails(cabin.nailsRequired)
        #expect(model.isAllMainJobsComplete)
        #expect(model.isOnWorkOrder)
        #expect(model.currentJob?.id == "workorder-1")
        #expect(GameCatalog.workOrderNumber(forJobIndex: model.state.currentJobIndex) == 1)
    }

    @Test func workOrdersPayBuilderBucksAndAdvance() throws {
        var state = GameState.fresh()
        state.currentJobIndex = GameCatalog.jobs.count
        state.builderBucks = 0
        let model = GameModel(state: state)
        let order = try #require(model.currentJob)
        let result = model.applyNails(order.nailsRequired)
        #expect(result.jobsCompleted.count == 1)
        #expect(result.builderBucksEarned == order.builderBucksReward)
        #expect(model.state.builderBucks == order.builderBucksReward)
        #expect(model.currentJob?.id == "workorder-2")
    }

    // MARK: - Bulk helper buys

    @Test func helperBulkCostMatchesGeometricSeries() {
        let owned = 3
        let qty = 10
        var manual = 0
        for offset in 0..<qty {
            manual += GameCatalog.helperCost(id: "apprentice", owned: owned + offset)
        }
        #expect(GameCatalog.helperBulkCost(id: "apprentice", owned: owned, quantity: qty) == manual)
    }

    @Test func buyTenHelpersChargesExactTotal() {
        var state = GameState.fresh()
        let quote = GameCatalog.helperBulkQuote(id: "apprentice", owned: 0, budget: 1_000_000, buyQuantity: .ten)
        #expect(quote.quantity == 10)
        #expect(quote.affordable)
        state.builderBucks = quote.totalCost
        let model = GameModel(state: state)
        let result = model.buyHelper(id: "apprentice", quantity: .ten)
        #expect(result.success)
        #expect(model.state.helperCounts["apprentice"] == 10)
        #expect(model.state.builderBucks == 0)
    }

    @Test func buyMaxHelpersSpendsOnlyWhatFits() {
        var state = GameState.fresh()
        // Enough for a few apprentices but not ten.
        let cost3 = GameCatalog.helperBulkCost(id: "apprentice", owned: 0, quantity: 3)
        let cost4 = GameCatalog.helperBulkCost(id: "apprentice", owned: 0, quantity: 4)
        state.builderBucks = cost4 - 1
        #expect(state.builderBucks >= cost3)

        let model = GameModel(state: state)
        let quote = model.helperBulkQuote(id: "apprentice", buyQuantity: .max)
        #expect(quote.quantity == 3)
        #expect(quote.affordable)
        #expect(quote.totalCost == cost3)

        let result = model.buyHelper(id: "apprentice", quantity: .max)
        #expect(result.success)
        #expect(model.state.helperCounts["apprentice"] == 3)
        #expect(model.state.builderBucks == (cost4 - 1) - cost3)
    }

    @Test func buyMaxWithZeroBudgetFailsCleanly() {
        let model = GameModel(state: .fresh())
        let quote = model.helperBulkQuote(id: "crane", buyQuantity: .max)
        #expect(quote.quantity == 0)
        #expect(!quote.affordable)
        #expect(!model.buyHelper(id: "crane", quantity: .max).success)
    }

    @Test func buyOneStillWorksAsDefault() {
        var state = GameState.fresh()
        state.builderBucks = GameCatalog.helperCost(id: "apprentice", owned: 0)
        let model = GameModel(state: state)
        #expect(model.buyHelper(id: "apprentice").success)
        #expect(model.state.helperCounts["apprentice"] == 1)
        #expect(model.state.builderBucks == 0)
    }

    // MARK: - Crew milestones

    @Test func crewMilestonesUnlockAtTenTwentyFiveFifty() {
        #expect(GameCatalog.crewMilestoneMultiplier(owned: 0) == 1)
        #expect(GameCatalog.crewMilestoneMultiplier(owned: 9) == 1)
        #expect(GameCatalog.crewMilestoneMultiplier(owned: 10) == 2)
        #expect(GameCatalog.crewMilestoneMultiplier(owned: 24) == 2)
        #expect(GameCatalog.crewMilestoneMultiplier(owned: 25) == 4)
        #expect(GameCatalog.crewMilestoneMultiplier(owned: 49) == 4)
        #expect(GameCatalog.crewMilestoneMultiplier(owned: 50) == 8)
        #expect(GameCatalog.unlockedCrewMilestones(owned: 50).count == 3)
        #expect(GameCatalog.nextCrewMilestone(owned: 10)?.ownedRequired == 25)
    }

    @Test func crewMilestonesMultiplyHelperNailsPerSecond() {
        var state = GameState.fresh()
        state.helperCounts["apprentice"] = 10 // 0.3 * 10 * 2× = 6 nps before global multipliers
        let model = GameModel(state: state)
        #expect(abs(model.helperNailsPerSecond(id: "apprentice") - 6.0) < 0.0001)
        #expect(abs(model.nailsPerSecond - 6.0) < 0.0001)

        state.helperCounts["apprentice"] = 50
        model.replaceState(state)
        // 0.3 * 50 * 8× = 120
        #expect(abs(model.helperNailsPerSecond(id: "apprentice") - 120.0) < 0.0001)
    }

    @Test func proAndBlueprintsStackWithCrewMilestones() {
        var state = GameState.fresh()
        state.helperCounts["apprentice"] = 10 // base 6 nps with milestone
        state.hasProHammer = true // ×2
        state.blueprints = 1 // ×1.1
        let model = GameModel(state: state)
        #expect(abs(model.nailsPerSecond - 13.2) < 0.0001)
    }

    // MARK: - Wood species

    @Test func woodSpeciesProgressesAcrossChapters() {
        #expect(GameCatalog.woodSpecies(forJobIndex: 0) == .maple)
        #expect(GameCatalog.woodSpecies(forJobIndex: 1) == .maple)
        #expect(GameCatalog.woodSpecies(forJobIndex: 2) == .pine)
        #expect(GameCatalog.woodSpecies(forJobIndex: 4) == .oak)
        #expect(GameCatalog.woodSpecies(forJobIndex: 6) == .walnut)
        #expect(GameCatalog.woodSpecies(forJobIndex: 8) == .cherry)
        #expect(GameCatalog.woodSpecies(forJobIndex: 10) == .maple) // cycles after cherry
        #expect(GameCatalog.woodSpecies(forJobIndex: 12) == .pine)

        let workSpecies = GameCatalog.woodSpecies(forJobIndex: GameCatalog.jobs.count)
        #expect(workSpecies == .maple) // Work Order #1
        #expect(GameCatalog.woodSpecies(forJobIndex: GameCatalog.jobs.count + 1) == .pine)
    }

    @Test func eachWoodSpeciesHasDistinctFaceTone() {
        let luminances = WoodSpecies.allCases.map { MapleWoodStyle.faceBaseLuminance(for: $0) }
        #expect(Set(luminances.map { round($0 * 1000) / 1000 }).count == WoodSpecies.allCases.count)
        #expect(MapleWoodStyle.boxMaterials(for: .oak).count == 6)
        #expect(MapleWoodStyle.faceGrainImage(for: .walnut, size: 32).size.width == 32)
    }

    @Test func gameModelExposesCurrentWoodSpecies() {
        var state = GameState.fresh()
        state.currentJobIndex = 4
        let model = GameModel(state: state)
        #expect(model.currentWoodSpecies == .oak)
    }

    // MARK: - Blueprint Renovation

    @Test func renovationLockedUntilMountainCabinFinished() {
        var state = GameState.fresh()
        state.currentJobIndex = GameCatalog.jobs.count - 1
        state.runNailsHammered = 5_000_000
        let model = GameModel(state: state)
        #expect(!model.canRenovate)
        #expect(model.renovationPreview == nil)
        #expect(!model.performBlueprintRenovation().success)
    }

    @Test func renovationPreviewUsesExactBlueprintMath() throws {
        var state = GameState.fresh()
        state.currentJobIndex = GameCatalog.jobs.count // just finished cabin
        state.runNailsHammered = 3_000_000 // sqrt(30) ≈ 5
        state.blueprints = 2
        let model = GameModel(state: state)
        let preview = try #require(model.renovationPreview)

        let expected = GameCatalog.blueprintsEarnedForRenovation(
            currentJobIndex: state.currentJobIndex,
            runNailsHammered: state.runNailsHammered
        )
        // fromJobs = 13/2 = 6, workOrders = 0, nailTier = 5 → 11
        #expect(expected == 11)
        #expect(preview.blueprintsToEarn == 11)
        #expect(preview.currentBlueprints == 2)
        #expect(preview.resultingBlueprints == 13)
        #expect(abs(preview.currentMultiplier - 1.2) < 0.0001)
        #expect(abs(preview.resultingMultiplier - 2.3) < 0.0001)
    }

    @Test func renovationResetsRunKeepsPermanents() throws {
        var state = GameState.fresh()
        state.currentJobIndex = GameCatalog.jobs.count + 3
        state.currentJobProgress = 999
        state.runNailsHammered = 4_000_000
        state.totalNailsHammered = 9_000_000
        state.builderBucks = 500_000
        state.handleTier = 5
        state.hasProHammer = true
        state.helperCounts["crane"] = 4
        state.helperCounts["apprentice"] = 50
        state.blueprints = 1
        state.creditedTransactionIDs = ["keep-me"]
        state.renovationCount = 0

        let model = GameModel(state: state)
        let preview = try #require(model.renovationPreview)
        let result = model.performBlueprintRenovation()
        #expect(result.success)
        #expect(result.blueprintsEarned == preview.blueprintsToEarn)

        #expect(model.state.currentJobIndex == 0)
        #expect(model.state.currentJobProgress == 0)
        #expect(model.state.runNailsHammered == 0)
        #expect(model.state.builderBucks == 0)
        #expect(model.state.helperCounts.values.allSatisfy { $0 == 0 })
        #expect(model.state.handleTier == 5)
        #expect(model.state.hasProHammer)
        #expect(model.state.creditedTransactionIDs == ["keep-me"])
        #expect(model.state.totalNailsHammered == 9_000_000)
        #expect(model.state.blueprints == 1 + preview.blueprintsToEarn)
        #expect(model.state.renovationCount == 1)
        #expect(model.state.schemaVersion == GameState.currentSchemaVersion)
        #expect(model.blueprintMultiplier == GameCatalog.blueprintMultiplier(blueprints: model.state.totalBlueprintsEarned))
    }

    @Test func renovationKeepsOnlyUnspentPurchasedBuilderBucks() throws {
        var state = GameState.fresh()
        state.currentJobIndex = GameCatalog.jobs.count
        state.builderBucks = 100
        let model = GameModel(state: state)
        #expect(model.creditBuilderBucks(500, transactionID: "crate"))
        #expect(!model.creditBuilderBucks(500, transactionID: "crate"))
        #expect(model.state.purchasedBuilderBucks == 500)

        // Apprentice (60) comes from the 100 earned, so the purchased 500 is untouched.
        let apprenticeCost = GameCatalog.helperCost(id: "apprentice", owned: 0)
        #expect(model.buyHelper(id: "apprentice").success)
        #expect(model.state.builderBucks == 600 - apprenticeCost)
        #expect(model.state.purchasedBuilderBucks == 500)

        // Nail Gun spends remaining earned, then dips into purchased.
        let beforeNailgun = model.state.builderBucks
        let earnedLeft = beforeNailgun - model.state.purchasedBuilderBucks
        let nailgunCost = model.helperCost(id: "nailgun")
        #expect(model.buyHelper(id: "nailgun").success)
        let purchasedAfter = 500 - max(0, nailgunCost - earnedLeft)
        #expect(model.state.purchasedBuilderBucks == purchasedAfter)

        let preview = try #require(model.renovationPreview)
        let detail = YardRowCopy.renovationPreviewDetail(preview, purchasedBuilderBucks: purchasedAfter)
        #expect(detail.contains("YOU GAIN:"))
        #expect(detail.contains("RESETS:"))
        #expect(detail.contains("KEEPS:"))
        #expect(detail.contains("earned Builder Bucks"))
        #expect(detail.contains("\(purchasedAfter) unspent purchased Builder Bucks"))
        #expect(!YardRowCopy.renovationPreviewDetail(preview, purchasedBuilderBucks: 0).contains("purchased Builder Bucks"))
        #expect(YardRowCopy.renovationGainEffect(preview).contains("Blueprints"))

        #expect(model.performBlueprintRenovation().success)
        #expect(model.state.builderBucks == purchasedAfter)
        #expect(model.state.purchasedBuilderBucks == purchasedAfter)
    }

    @Test func purchasedBuilderBucksNeverExceedBalance() {
        var state = GameState.fresh()
        state.builderBucks = 40
        state.purchasedBuilderBucks = 90
        #expect(GameState.migrated(from: state).purchasedBuilderBucks == 40)
        state.purchasedBuilderBucks = -5
        #expect(GameState.migrated(from: state).purchasedBuilderBucks == 0)
    }

    @Test func blueprintsBoostNailsPerHit() {
        var state = GameState.fresh()
        state.handleTier = 0 // 1 nail
        state.blueprints = 5 // ×1.5
        let model = GameModel(state: state)
        #expect(model.nailsPerHit == 2) // 1 * 1.5 rounded
    }
}
