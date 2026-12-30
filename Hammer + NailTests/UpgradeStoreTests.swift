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
            #expect(!upgrade.name.isEmpty && !upgrade.flavour.isEmpty && !upgrade.summary.isEmpty)
            #expect(upgrade.cost > 0)
        }
    }

    @Test func effectLinesShowRealNumbers() throws {
        var state = GameState.fresh()
        state.helperCounts["framing"] = 125 // 1,000 nails a second
        state.unlockedAchievementIDs = AchievementID.allCases.prefix(6).map(\.rawValue)
        let model = GameModel(state: state)
        func line(_ id: String) throws -> String {
            model.effectLine(of: .upgrade(try #require(UpgradeCatalog.upgrade(id: id))))
        }
        #expect(try line("apprentice.1") == "Apprentice works ×2")
        #expect(try line("swing.1") == "+10 nails per hit")
        #expect(try line("all.1") == "+100/s from your crew")
        #expect(try line("pride.1") == "+60/s from your crew")
        #expect(try line("golden.1") == "Golden Nail every 110s → 99s")
        #expect(try line("golden.2") == "Foreman Rush 20s → 25s")
    }

    /// The numbers on the row are what the player gets, and nothing reads as a percentage.
    @Test func effectLinesComeTrueWithoutPercentages() throws {
        var state = DemoScreenshotSeed.makeState()
        state.ownedUpgradeIDs = []
        for upgrade in UpgradeCatalog.all {
            let model = GameModel(state: state)
            let item = StoreUpgradeItem.upgrade(upgrade)
            #expect(!(model.effectLine(of: item) + upgrade.summary).contains("%"), "\(upgrade.id)")
            var after = state
            after.ownedUpgradeIDs = [upgrade.id]
            let gain = GameModel(state: after).nailsPerSecond - model.nailsPerSecond
            switch upgrade.effect {
            case .everything, .pride:
                #expect(model.effectLine(of: item) == "+\(ShortNumberFormatter.rate(gain)) from your crew", "\(upgrade.id)")
            default: break
            }
        }
    }

    // MARK: - List

    @Test func listShowsOnlyUnlockedUpgradesCheapestFirst() {
        let early = model()
        #expect(early.availableUpgrades.map(\.id) == ["handle.worn"])

        let later = model(helpers: ["apprentice": 24, "nailgun": 1])
        let ids = later.availableUpgrades.map(\.id)
        #expect(ids.contains("apprentice.1") && ids.contains("apprentice.2") && ids.contains("nailgun.1"))
        #expect(!ids.contains("apprentice.3"))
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
        #expect(abs(multiplier(marks: 10) - 1.10) < 1e-9)
        #expect(abs(multiplier(marks: 20) - 1.20) < 1e-9)
    }

    // MARK: - Batches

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

    // MARK: - Rows ahead of the player

    @Test func silhouettesFollowTheVisibleHelpers() {
        let state = GameState.fresh()
        let shown = ProgressionReveal.visibleHelperCount(state: state)
        let hidden = ProgressionReveal.silhouetteHelpers(state: state)
        #expect(hidden.map(\.id) == GameCatalog.helpers.dropFirst(shown).prefix(2).map(\.id))
    }

    @Test func rowsStayAfterSpendingAndNeverSkipAhead() {
        var state = GameState.fresh()
        state.runNailsHammered = 1_100
        #expect(ProgressionReveal.visibleHelperCount(state: state) == 4)
        state.builderBucks = 0
        #expect(ProgressionReveal.visibleHelperCount(state: state) == 4)
        // Players on a later house climb the same ladder.
        state.runNailsHammered = 0
        state.housesBuilt = 4
        #expect(ProgressionReveal.visibleHelperCount(state: state) == 1)
    }
}
