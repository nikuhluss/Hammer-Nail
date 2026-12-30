import Foundation
import Testing
@testable import HammerAndNail

struct WorkshopSystemsTests {
    private func model(nodes: [SkillNodeID], configure: (inout GameState) -> Void = { _ in }) -> GameModel {
        var state = GameState.fresh()
        state.renovationCount = 1
        state.unlockedSkillNodeIDs = nodes.map(\.rawValue)
        configure(&state)
        return GameModel(state: state)
    }

    // MARK: - Power Swings

    @Test func chargesBankWithoutHelpersAndStopAtTheCap() {
        let model = model(nodes: [.powerSwings])
        #expect(model.nailsPerSecond == 0)
        model.tick(delta: 90)
        #expect(abs(model.state.powerCharges - 3) < 1e-9)
        model.tick(delta: 1_000_000)
        #expect(model.state.powerCharges == Double(PowerSwings.baseCap))

        let deep = self.model(nodes: [.powerSwings, .deepPockets])
        deep.tick(delta: 1_000_000)
        #expect(deep.state.powerCharges == Double(PowerSwings.deepPocketsCap))
    }

    @Test func chargesBankWhileAway() {
        let start = Date(timeIntervalSinceReferenceDate: 1_000)
        let model = model(nodes: [.powerSwings]) { $0.lastSaveDate = start }
        model.applyOfflineProgress(now: start.addingTimeInterval(600))
        #expect(abs(model.state.powerCharges - 20) < 1e-9)
    }

    @Test func eachPoweredSwingUsesOneChargeThenSwitchesOff() {
        let model = model(nodes: [.powerSwings]) { $0.powerCharges = 2 }
        let normal = model.hammer().nailsAdded
        #expect(model.togglePowerSwings())
        let powered = model.hammer()
        #expect(powered.usedPowerSwing)
        #expect(powered.nailsAdded == normal * PowerSwings.baseMultiplier)
        #expect(model.state.powerCharges == 1)
        #expect(model.hammer().usedPowerSwing)
        #expect(!model.state.powerSwingsOn)
        #expect(!model.hammer().usedPowerSwing)
        #expect(!model.togglePowerSwings()) // nothing to spend
    }

    @Test func swingsWithoutTheNodeAreOrdinary() {
        let model = GameModel()
        model.tick(delta: 10_000)
        #expect(model.state.powerCharges == 0)
        #expect(!model.togglePowerSwings())
    }

    @Test func tapsAndHandNailsAreCounted() {
        let model = GameModel()
        model.hammer()
        model.hammer(times: 2, extraNails: 3)
        #expect(model.state.lifetimeTaps == 3)
        #expect(model.state.lifetimeHandNails == 6)
    }

    // MARK: - Shop Dog

    @Test func trainingTheDogCostsHelpersAndTeachesTricks() {
        let model = model(nodes: [.shopDog]) { $0.helperCounts["apprentice"] = 12 }
        #expect(!GameModel().trainDog().success)
        #expect(model.trainDog().success)
        #expect(model.state.helperCounts["apprentice"] == 2)
        #expect(model.state.dogTrick == .heel)
        #expect(!model.trainDog().success) // needs Nail Guns next
        #expect(!model.setDogTrick(.sniff))
        #expect(model.state.dogLevel == 1)
    }

    @Test func tricksChangeWhatTheyClaimTo() {
        func modifiers(_ trick: DogTrick?) -> GameModifiers {
            model(nodes: [.shopDog, .powerSwings]) { $0.dogLevel = 5; $0.dogTrick = trick }.modifiers
        }
        let plain = modifiers(nil)
        #expect(abs(plain.production - 1.10) < 1e-9)
        #expect(abs(modifiers(.heel).crew - 1.1) < 1e-9)
        #expect(abs(modifiers(.sniff).goldenInterval - 0.85) < 1e-9)
        #expect(abs(modifiers(.guardDuty).offlineEfficiency - 1.25) < 1e-9)
        #expect(abs(modifiers(.dig).jobPay - 1.1) < 1e-9)
        #expect(modifiers(.zoomies).powerChargeRate == 2)
    }

    @Test func fetchBringsOneGoldenNailAnHour() throws {
        let now = Date(timeIntervalSinceReferenceDate: 50_000)
        let model = model(nodes: [.shopDog, .fetch])
        let nail = try #require(model.petDog(now: now, rewardRoll: 1))
        #expect(nail.burstBuilderBucks > 0)
        #expect(model.claimGoldenNail(now: now) != nil)
        #expect(model.petDog(now: now.addingTimeInterval(60)) == nil)
        #expect(model.petDog(now: now.addingTimeInterval(3_600)) != nil)
        #expect(self.model(nodes: [.shopDog]).petDog(now: now) == nil)
    }

    @Test func cyclingTricksOnlyVisitsKnownOnes() {
        let model = model(nodes: [.shopDog]) { $0.dogLevel = 2; $0.dogTrick = .heel }
        #expect(model.cycleDogTrick() == .sniff)
        #expect(model.cycleDogTrick() == .heel)
    }

    // MARK: - Seasons

    @Test func seasonsNeedTheCalendarAndCostToChange() {
        #expect(!GameModel().setSeason(.summer).success)
        let model = model(nodes: [.seasonCalendar]) { $0.builderBucks = 3 }
        #expect(model.setSeason(.summer).success) // first pick is free
        #expect(model.state.builderBucks == 3)
        #expect(model.setSeason(.winter).success)
        #expect(model.state.builderBucks == 0) // 10% of the first job's 30
        #expect(!model.setSeason(.spring).success)
        #expect(model.setSeason(nil).success)
        #expect(model.state.activeSeason == nil)
    }

    @Test func peakSeasonDoublesTheBonus() {
        let summer = model(nodes: [.seasonCalendar]) { $0.activeSeason = .summer }.modifiers.crew
        let peak = model(nodes: [.seasonCalendar, .peakSeason]) { $0.activeSeason = .summer }.modifiers.crew
        #expect(abs(summer - 1.1) < 1e-9)
        #expect(abs(peak - 1.2) < 1e-9)
    }

    @Test func harvestRushRaisesJobPay() {
        let model = model(nodes: [.seasonCalendar]) { $0.activeSeason = .autumn }
        let job = GameCatalog.jobs[0]
        let result = model.applyNails(job.nailsRequired)
        #expect(result.builderBucksEarned == Int((Double(job.builderBucksReward) * 1.1).rounded()))
    }

    // MARK: - Sawdust and news

    @Test func sawdustRisesWithMarks() {
        #expect(Sawdust.level(marks: 0) == 0)
        #expect(Sawdust.level(marks: AchievementID.allCases.count) == 1)
        let titles = (0...AchievementID.allCases.count).map(Sawdust.rankTitle)
        #expect(Set(titles).count == 7)
        #expect(titles.last == "Mount Sawdust")
    }

    @Test func tickerVisitsEveryHeadlineBeforeRepeating() {
        for state in [GameState.fresh(), DemoScreenshotSeed.makeState()] {
            let lines = NewsTicker.headlines(for: state)
            let shown = (0..<lines.count).map { NewsTicker.headline(at: $0, for: state) }
            #expect(Set(shown) == Set(lines))
            #expect(Set(lines).count == lines.count)
        }
    }
}
