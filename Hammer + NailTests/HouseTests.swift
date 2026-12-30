import Foundation
import Testing
@testable import HammerAndNail

struct HouseTests {
    private func finishedHouse(built: Int = 0) -> GameState {
        var state = GameState.fresh()
        state.housesBuilt = built
        state.runNailsHammered = HouseCatalog.nailsRequired(at: built)
        return state
    }

    @Test func everyHouseHasItsOwnNameAndHelper() {
        #expect(Set(HouseCatalog.houses.map(\.name)).count == HouseCatalog.houses.count)
        #expect(HouseCatalog.houses.map(\.giftHelperID) == GameCatalog.helpers.map(\.id))
        #expect(HouseCatalog.houses.allSatisfy { $0.giftCount > 0 })
    }

    @Test func housesNeedMoreAndMoreNails() {
        let needed = (0..<16).map(HouseCatalog.nailsRequired(at:))
        #expect(needed == needed.sorted() && needed[0] == HouseCatalog.houses[0].nails)
        #expect(HouseCatalog.nailsRequired(at: 10_000) == Int(HouseCatalog.nailCap))
        #expect(HouseCatalog.house(at: 8) == HouseCatalog.houses[0])
    }

    @Test func aHouseOpensExactlyWhenItsNailsAreIn() {
        var state = finishedHouse()
        state.runNailsHammered -= 1
        let early = GameModel(state: state)
        #expect(!early.houseProgress.isDone && early.houseProgress.nailsLeft == 1)
        #expect(early.startNextHouse() == nil)
        #expect(early.state == GameState.migrated(from: state))
        early.applyNails(1)
        #expect(early.houseProgress.isDone)
        #expect(early.startNextHouse()?.id == "cottage")
    }

    @Test func everyHouseDoublesEveryNail() {
        for built in 0..<6 {
            var state = GameState.fresh()
            state.housesBuilt = built
            state.helperCounts["framing"] = 1
            let model = GameModel(state: state)
            #expect(model.nailsPerHit == HouseCatalog.nailsCount(built: built))
            #expect(abs(model.nailsPerSecond - 8 * Double(1 << built)) < 0.0001)
            #expect(model.houseProgress.nailsCountNext == 2 * model.houseProgress.nailsCountNow)
        }
    }

    /// What the screen promises is exactly what happens.
    @Test func theTilesMatchWhatStartingOverDoes() {
        var state = finishedHouse(built: 1)
        state.currentJobIndex = 9
        state.currentJobProgress = 999
        state.totalNailsHammered = 900_000_000
        state.builderBucks = 5_000
        state.purchasedBuilderBucks = 40
        state.handleTier = 4
        state.helperCounts["crane"] = 7
        state.ownedUpgradeIDs = ["apprentice.1", "nailgun.1"]
        state.hasProHammer = true
        let model = GameModel(state: state)
        let promise = model.houseProgress
        #expect(promise.bucks == .init(now: 5_000, after: 40))
        #expect(promise.crew == .init(now: 7, after: 10))
        #expect(promise.upgrades == .init(now: 6, after: 0))
        #expect(promise.gift?.giftHelperID == "nailgun")

        #expect(model.startNextHouse()?.name == promise.house.name)
        #expect(model.state.builderBucks == promise.bucks.after)
        #expect(model.state.totalCrewOwned == promise.crew.after)
        #expect(model.state.helperCounts["apprentice"] == 5 && model.state.helperCounts["nailgun"] == 5)
        #expect(model.state.ownedUpgradeIDs.isEmpty && model.state.handleTier == 0)
        #expect(model.state.currentJobIndex == 0 && model.state.currentJobProgress == 0)
        #expect(model.state.housesBuilt == 2 && model.state.runNailsHammered == 0)
        #expect(model.state.hasProHammer && model.state.totalNailsHammered == 900_000_000)
        #expect(HouseCatalog.nailsCount(built: model.state.housesBuilt) == promise.nailsCountNext)
    }

    @Test func helpersStopArrivingOnceEveryKindHasJoined() {
        #expect(HouseCatalog.gift(at: 7)?.giftHelperID == "robots")
        #expect(HouseCatalog.gift(at: 8) == nil)
        #expect(HouseCatalog.starterHelpers(built: 8) == HouseCatalog.starterHelpers(built: 30))
        #expect(HouseCatalog.starterHelpers(built: 0).isEmpty)
    }

    @Test func aFinishedHouseIsTheNextGoal() {
        let model = GameModel(state: finishedHouse())
        let cue = NextGoalAdvisor.cue(for: model)
        #expect(cue.kind == .house)
        #expect(ProgressionReveal.destination(for: cue.kind) == .houses)
        model.startNextHouse()
        #expect(NextGoalAdvisor.cue(for: model).kind != .house)
    }

    @Test func purchasedBuilderBucksMoveToTheNextHouse() {
        var state = finishedHouse()
        state.builderBucks = 90
        let model = GameModel(state: state)
        #expect(model.creditBuilderBucks(500, transactionID: "crate"))
        #expect(!model.creditBuilderBucks(500, transactionID: "crate"))
        // 15 comes from the 90 earned. 100 uses the last 75 earned, then 25 purchased.
        #expect(model.buyHelper(id: "apprentice").success)
        #expect(model.state.purchasedBuilderBucks == 500)
        #expect(model.buyHelper(id: "nailgun").success)
        #expect(model.state.purchasedBuilderBucks == 475)
        #expect(model.startNextHouse() != nil)
        #expect(model.state.builderBucks == 475 && model.state.purchasedBuilderBucks == 475)
    }

    // MARK: - Saves from before houses

    @Test func oldBlueprintsBecomeHousesWithoutLosingPower() {
        #expect(HouseCatalog.houses(forRetiredBlueprints: 0, renovations: 0, hadPerks: false) == 0)
        #expect(HouseCatalog.houses(forRetiredBlueprints: 0, renovations: 1, hadPerks: false) == 1)
        for blueprints in 1...2_000 {
            let houses = HouseCatalog.houses(forRetiredBlueprints: blueprints, renovations: 1, hadPerks: false)
            #expect(Double(HouseCatalog.nailsCount(built: houses)) >= 1 + 0.1 * Double(blueprints) - 1e-9)
        }
        #expect(HouseCatalog.houses(forRetiredBlueprints: 10, renovations: 1, hadPerks: true) == 2)
    }

    @Test func v7SaveMovesInOnce() throws {
        let json = """
        {
          "schemaVersion": 7, "totalNailsHammered": 70000000, "runNailsHammered": 600,
          "builderBucks": 100, "currentJobIndex": 2, "currentJobProgress": 75, "handleTier": 1,
          "helperCounts": {"apprentice": 25}, "lastSaveDate": 100, "blueprints": 4, "totalBlueprintsEarned": 14,
          "renovationCount": 1, "blueprintPerkRanks": {"perfectStrike": 3}, "unlockedSkillNodeIDs": ["lastingShine"]
        }
        """
        let state = GameState.migrated(from: try JSONDecoder().decode(GameState.self, from: Data(json.utf8)))
        #expect(state.schemaVersion == GameState.currentSchemaVersion)
        #expect(state.housesBuilt == 3) // ×2.4 needs two doublings, plus one for the perks.
        #expect(state.builderBucks == 100 && state.currentJobProgress == 75)
        let reloaded = try JSONDecoder().decode(GameState.self, from: JSONEncoder().encode(state))
        #expect(GameState.migrated(from: reloaded) == state)
    }
}
