import Foundation
import Testing
@testable import HammerAndNail

struct UpgradeStoreTests {
    private func model(bucks: Int = 0, helpers: [String: Int] = [:], configure: (inout GameState) -> Void = { _ in }) -> GameModel {
        var state = GameState.fresh()
        state.builderBucks = bucks
        for (id, count) in helpers { state.helperCounts[id] = count }
        configure(&state)
        return GameModel(state: state)
    }

    // MARK: - Catalog

    @Test func catalogIDsAreUniqueAndEveryHelperHasItsUpgrades() {
        let ids = UpgradeCatalog.all.map(\.id)
        #expect(Set(ids).count == ids.count)
        for helper in GameCatalog.helpers {
            let own = UpgradeCatalog.all.filter { $0.helperID == helper.id }
            #expect(own.count == UpgradeCatalog.helperTiers.count, "\(helper.id)")
            #expect(own.map(\.cost) == own.map(\.cost).sorted())
        }
        for upgrade in UpgradeCatalog.all {
            #expect(!upgrade.name.isEmpty && !upgrade.flavour.isEmpty && !upgrade.effectLine.isEmpty)
            #expect(upgrade.cost > 0)
        }
    }

    @Test func effectLinesUsePlainNumbers() throws {
        #expect(try #require(UpgradeCatalog.upgrade(id: "apprentice.1")).effectLine == "Apprentice: ×1.5 nails/sec")
        #expect(try #require(UpgradeCatalog.upgrade(id: "apprentice.2")).effectLine == "Apprentice: ×2 nails/sec")
        #expect(try #require(UpgradeCatalog.upgrade(id: "pride.1")).effectLine == "+0.5% nails for each workshop mark")
        #expect(try #require(UpgradeCatalog.upgrade(id: "golden.1")).effectLine == "Golden Nails arrive 10% sooner")
        #expect(try #require(UpgradeCatalog.upgrade(id: "all.1")).effectLine == "10% more nails from everything")
    }

    // MARK: - List

    @Test func listShowsOnlyUnlockedUpgradesCheapestFirst() {
        let early = model()
        #expect(early.availableUpgrades.map(\.id) == ["handle.worn"])

        let later = model(helpers: ["apprentice": 25, "nailgun": 5])
        let ids = later.availableUpgrades.map(\.id)
        #expect(ids.contains("apprentice.1") && ids.contains("apprentice.2") && ids.contains("nailgun.1"))
        #expect(!ids.contains("apprentice.3"))
        #expect(ids.contains("synergy.nailgunTapAssist"))
        let costs = later.availableUpgrades.map(\.baseCost)
        #expect(costs == costs.sorted())
    }

    @Test func buyingAnUpgradeDoublesTheHelperAndLeavesTheList() {
        let model = model(bucks: 100_000, helpers: ["apprentice": 25])
        let before = model.helperNailsPerSecond(id: "apprentice")
        #expect(model.buyUpgrade(id: "apprentice.2").success)
        #expect(abs(model.helperNailsPerSecond(id: "apprentice") - before * 2) < 1e-9)
        #expect(!model.availableUpgrades.map(\.id).contains("apprentice.2"))
        let wallet = model.state.builderBucks
        #expect(!model.buyUpgrade(id: "apprentice.2").success)
        #expect(!model.buyUpgrade(id: "crane.1").success)
        #expect(model.state.builderBucks == wallet)
    }

    @Test func buyAllSpendsCheapestFirstAndReportsOnce() {
        let model = model(bucks: 5_000, helpers: ["apprentice": 5, "nailgun": 5])
        var changes = 0
        model.onStateChange = { changes += 1 }
        let bought = model.buyAllUpgrades()
        #expect(!bought.isEmpty)
        #expect(changes == 1)
        #expect(model.state.builderBucks >= 0)
        #expect(model.state.builderBucks == 5_000 - bought.map(\.baseCost).reduce(0, +))
        // Nothing affordable is left behind.
        #expect(model.availableUpgrades.allSatisfy { model.price(of: $0) > model.state.builderBucks })
        #expect(model.buyAllUpgrades().isEmpty)
        #expect(changes == 1)
    }

    @Test func prideUpgradesGrowWithMarks() {
        func multiplier(marks: Int) -> Double {
            var state = GameState.fresh()
            state.unlockedAchievementIDs = AchievementID.allCases.prefix(marks).map(\.rawValue)
            state.ownedUpgradeIDs = ["pride.1"]
            return GameModifiers.resolve(state).production
        }
        #expect(abs(multiplier(marks: 0) - 1) < 1e-9)
        #expect(abs(multiplier(marks: 10) - 1.05) < 1e-9)
        #expect(abs(multiplier(marks: 20) - 1.10) < 1e-9)
    }

    // MARK: - Batches and selling

    @Test func hundredCostsTheSameAsOneHundredSingles() {
        let model = model(bucks: Int(1e15))
        let quote = model.helperBulkQuote(id: "apprentice", buyQuantity: .hundred)
        #expect(quote.quantity == 100)
        #expect(quote.totalCost == (0..<100).map { GameCatalog.helperCost(id: "apprentice", owned: $0) }.reduce(0, +))
        #expect(model.buyHelper(id: "apprentice", quantity: .hundred).success)
        #expect(model.state.helperCounts["apprentice"] == 100)
    }

    @Test func hugeCrewsNeverOverflowThePrice() {
        for helper in GameCatalog.helpers {
            #expect(GameCatalog.helperCost(id: helper.id, owned: 5_000) == Int.max)
        }
        let model = model(bucks: 500, helpers: ["robots": 400])
        #expect(!model.helperBulkQuote(id: "robots", buyQuantity: .hundred).affordable)
        #expect(!model.buyHelper(id: "robots").success)
    }

    @Test func sellingReturnsAQuarterAndNeverPays() {
        let model = model(bucks: 100_000)
        model.buyHelper(id: "framing", quantity: .ten)
        let spent = 100_000 - model.state.builderBucks
        let quote = model.helperSellQuote(id: "framing", quantity: .max)
        #expect(quote.quantity == 10)
        #expect(quote.totalCost == Int(Double(spent) * 0.25))
        #expect(model.sellHelper(id: "framing", quantity: .ten).success)
        #expect(model.state.helperCounts["framing"] == 0)
        #expect(model.state.builderBucks < 100_000)
        #expect(!model.sellHelper(id: "framing", quantity: .one).success)
    }

    @Test func sellingMoreThanOwnedSellsTheRest() {
        let model = model(helpers: ["nailgun": 3])
        #expect(model.helperSellQuote(id: "nailgun", quantity: .hundred).quantity == 3)
    }

    // MARK: - Kept Tools

    @Test func keptUpgradesSurviveARenovationAndOthersDoNot() {
        let model = model(bucks: 100_000, helpers: ["apprentice": 25]) { state in
            state.renovationCount = 1
            state.unlockedSkillNodeIDs = [SkillNodeID.keptTool.rawValue]
            state.currentJobIndex = GameCatalog.jobs.count
        }
        #expect(!model.toggleKeptUpgrade(id: "apprentice.1").success) // not owned yet
        model.buyUpgrade(id: "apprentice.1")
        model.buyUpgrade(id: "apprentice.2")
        #expect(model.toggleKeptUpgrade(id: "apprentice.2").success)
        #expect(!model.toggleKeptUpgrade(id: "apprentice.1").success) // one slot
        #expect(model.performBlueprintRenovation().success)
        #expect(model.state.ownedUpgradeIDs == ["apprentice.2"])
        #expect(model.state.keptUpgradeIDs == ["apprentice.2"])
    }

    // MARK: - Rows ahead of the player

    @Test func silhouettesFollowTheVisibleHelpers() {
        let state = GameState.fresh()
        let shown = ProgressionReveal.visibleHelperCount(state: state)
        let hidden = ProgressionReveal.silhouetteHelpers(state: state)
        #expect(hidden.map(\.id) == GameCatalog.helpers.dropFirst(shown).prefix(2).map(\.id))
        var veteran = state
        veteran.renovationCount = 1
        #expect(ProgressionReveal.silhouetteHelpers(state: veteran).isEmpty)
    }
}
