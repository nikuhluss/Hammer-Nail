import Foundation
import Testing
@testable import HammerAndNail

/// Months into the game the numbers outgrow `Int`. The app has to keep running anyway.
struct GameNumberTests {
    private func enormousGame() -> GameState {
        var state = GameState.fresh(now: Date(timeIntervalSince1970: 0))
        state.housesBuilt = HouseCatalog.maximumHouses - 1
        state.hasProHammer = true
        state.handleTier = GameCatalog.handles.count - 1
        state.currentJobIndex = 400
        for helper in GameCatalog.helpers { state.helperCounts[helper.id] = 400 }
        state.ownedUpgradeIDs = UpgradeCatalog.all.map(\.id)
        return state
    }

    @Test func countsStopAtTheCeiling() {
        let top = GameNumber.ceiling
        #expect(GameNumber.int(1e30) == top && GameNumber.int(.infinity) == top)
        #expect(GameNumber.int(-5) == 0 && GameNumber.int(12.9) == 12)
        #expect(GameNumber.add(top, top) == top && GameNumber.add(Int.max, 1) == top)
        #expect(GameNumber.multiply(top, 12) == top && GameNumber.multiply(6, 7) == 42)
    }

    @Test func aHugeGameSurvivesALongTimeAway() {
        let model = GameModel(state: enormousGame())
        #expect(model.nailsPerSecond > 1e15)
        let first = model.applyOfflineProgress(now: Date(timeIntervalSince1970: 86_400))
        let second = model.applyOfflineProgress(now: Date(timeIntervalSince1970: 172_800))
        #expect(model.state.builderBucks == GameNumber.ceiling)
        #expect(model.state.totalNailsHammered == GameNumber.ceiling)
        if let first, let second { #expect(first.merged(with: second).nailsEarned == GameNumber.ceiling) }
    }

    @Test func everythingElseKeepsWorkingInAHugeGame() {
        let model = GameModel(state: enormousGame())
        model.applyOfflineProgress(now: Date(timeIntervalSince1970: 86_400))
        model.hammer(times: 50)
        #expect(model.creditBuilderBucks(10_000, transactionID: "huge"))
        #expect(model.goldenNailBurst > 0)
        #expect(NailProgressDepth.cycleNails(nailsPerHit: model.nailsPerHit, nailsPerSecond: model.nailsPerSecond) > 0)
        _ = model.buyHelper(id: "robots", quantity: .max)
        #expect(model.startNextHouse() != nil)
        #expect(model.state.housesBuilt == HouseCatalog.maximumHouses)
        // The last house never asks to be finished again.
        model.applyNails(GameNumber.ceiling)
        #expect(!model.houseProgress.isDone && model.startNextHouse() == nil)
    }

    @Test func aBrokenSaveIsPulledBackIntoRange() {
        var state = GameState.fresh()
        state.totalNailsHammered = .max
        state.runNailsHammered = .max
        state.builderBucks = .max
        state.currentJobIndex = .max
        state.currentJobProgress = .max
        state.saveEpoch = .max
        state.helperCounts["apprentice"] = .max
        let model = GameModel(state: state)
        model.hammer()
        model.tick(delta: 60)
        #expect(model.state.builderBucks == GameNumber.ceiling)
        #expect(model.state.wiped().saveEpoch > 0)
    }

    @Test func laterHousesKeepTakingLonger() {
        let last = HouseCatalog.houses.count - 1
        for index in last..<(last + 6) {
            #expect(HouseCatalog.nailsRequired(at: index + 1) > 2 * HouseCatalog.nailsRequired(at: index))
        }
    }
}
