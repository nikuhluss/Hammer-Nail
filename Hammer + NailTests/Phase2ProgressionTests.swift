import Foundation
import Testing
@testable import HammerAndNail

struct Phase2ProgressionTests {

    // MARK: - New job chapters

    @Test func phase2JobChaptersExtendPastBackyardShed() {
        #expect(GameCatalog.jobs.count == 13)
        #expect(GameCatalog.jobs[8].id == "shed")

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
        #expect(model.state.builderBucks == GameCatalog.jobs[8].nailsRequired + GameCatalog.jobs[8].builderBucksReward)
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
        #expect(result.builderBucksEarned == order.nailsRequired + order.builderBucksReward)
        #expect(model.state.builderBucks == order.nailsRequired + order.builderBucksReward)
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
        state.builderBucks = 15
        let model = GameModel(state: state)
        #expect(model.buyHelper(id: "apprentice").success)
        #expect(model.state.helperCounts["apprentice"] == 1)
        #expect(model.state.builderBucks == 0)
    }


    @Test func proAndHousesStack() {
        var state = GameState.fresh()
        state.helperCounts["framing"] = 10
        state.hasProHammer = true // ×2
        state.housesBuilt = 1 // ×2
        let model = GameModel(state: state)
        let base = 10 * (GameCatalog.helper(id: "framing")?.nailsPerSecond ?? 0)
        #expect(abs(model.nailsPerSecond - base * 4) < 0.0001)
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

    @Test func purchasedBuilderBucksNeverExceedBalance() {
        var state = GameState.fresh()
        state.builderBucks = 40
        state.purchasedBuilderBucks = 90
        #expect(GameState.migrated(from: state).purchasedBuilderBucks == 40)
        state.purchasedBuilderBucks = -5
        #expect(GameState.migrated(from: state).purchasedBuilderBucks == 0)
    }
}
