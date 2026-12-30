import Foundation
import Testing
@testable import HammerAndNail

struct Phase3ProgressionTests {

    // MARK: - Golden Nail & Foreman Rush

    @Test func goldenNailSpawnAndExpiryArePureUpside() {
        var engine = ActiveEventEngine.fresh(now: Date(timeIntervalSinceReferenceDate: 0), luckyRank: 0, roll: 0)
        #expect(engine.activeNail == nil)

        let spawn = engine.considerSpawn(
            now: Date(timeIntervalSinceReferenceDate: 200),
            luckyRank: 0,
            jobReward: 1_000,
            intervalRoll: 0.5,
            rewardRoll: 0.9 // burst
        )
        #expect(spawn != nil)
        #expect(spawn?.rewardKind == .builderBucksBurst)
        #expect(spawn?.burstBuilderBucks == Phase3Catalog.goldenNailBurstAmount(jobReward: 1_000))

        // Missing the nail — prune after catch window, no penalty state.
        engine.pruneExpired(now: spawn!.expiresAt.addingTimeInterval(0.1))
        #expect(engine.activeNail == nil)
        #expect(engine.claim(now: Date(timeIntervalSinceReferenceDate: 999), luckyRank: 0) == nil)
    }

    @Test func claimingGoldenNailStartsForemanRushMultiplier() {
        let now = Date()
        var state = GameState.fresh(now: now)
        state.helperCounts["apprentice"] = 1 // 1.0 nps base
        let model = GameModel(state: state, now: now)
        #expect(abs(model.nailsPerSecond - 1.0) < 0.0001)

        var events = ActiveEventEngine.fresh(now: now, luckyRank: 0, roll: 0)
        events.activeNail = GoldenNailSpawn(
            spawnedAt: now,
            expiresAt: now.addingTimeInterval(Phase3Catalog.goldenNailCatchWindow),
            rewardKind: .foremanRush,
            burstBuilderBucks: 0
        )
        model.setActiveEventsForTesting(events)

        let claim = model.claimGoldenNail(now: now)
        guard case .foremanRush(let duration, let multiplier) = claim else {
            Issue.record("Expected foreman rush claim, got \(String(describing: claim))")
            return
        }
        #expect(multiplier == Phase3Catalog.foremanRushMultiplier)
        #expect(abs(duration - Phase3Catalog.foremanRushDuration(luckyRank: 0)) < 0.001)
        #expect(abs(model.nailsPerSecond - 5.0) < 0.0001)
        #expect(model.nailsPerHit == 5) // 1 * 5× rush
    }

    @Test func goldenNailBurstScalesWithJobReward() {
        #expect(Phase3Catalog.goldenNailBurstAmount(jobReward: 100) == 15)
        #expect(Phase3Catalog.goldenNailBurstAmount(jobReward: 0) == Phase3Catalog.dailyMinimumBuilderBucks)

        var state = GameState.fresh()
        state.currentJobIndex = 3 // porch, when Golden Nails start
        let model = GameModel(state: state)
        let jobReward = model.currentJob!.builderBucksReward
        let expected = Phase3Catalog.goldenNailBurstAmount(jobReward: jobReward)

        // Inject a burst nail via engine by forcing spawn rolls.
        var t = Date()
        var spawned: GoldenNailSpawn?
        for _ in 0..<50 {
            t = t.addingTimeInterval(40)
            spawned = model.updateActiveEvents(now: t, intervalRoll: 0.2, rewardRoll: 0.99)
            if spawned?.rewardKind == .builderBucksBurst { break }
        }
        #expect(spawned?.rewardKind == .builderBucksBurst)
        #expect(spawned?.burstBuilderBucks == expected)

        let before = model.state.builderBucks
        let claim = model.claimGoldenNail(now: t)
        guard case .builderBucksBurst(let amount) = claim else {
            Issue.record("Expected burst")
            return
        }
        #expect(amount == expected)
        #expect(model.state.builderBucks == before + expected)
    }

    @Test func luckyJobsiteLengthensRushAndSpeedsSpawns() {
        let base = Phase3Catalog.goldenNailInterval(luckyRank: 0, roll: 0.5)
        let lucky = Phase3Catalog.goldenNailInterval(luckyRank: 5, roll: 0.5)
        #expect(lucky < base)
        #expect(Phase3Catalog.foremanRushDuration(luckyRank: 5)
            == Phase3Catalog.foremanRushBaseDuration + 20)
    }

    // MARK: - Blueprint Perk Tree

    @Test func buyingPerkSpendsUnspentBlueprintsButKeepsLifetimeMultiplier() {
        var state = GameState.fresh()
        state.blueprints = 5
        state.totalBlueprintsEarned = 5
        let model = GameModel(state: state)
        let beforeMult = model.blueprintMultiplier
        #expect(abs(beforeMult - 1.5) < 0.0001)

        let result = model.buyBlueprintPerkRank(.perfectStrike)
        #expect(result.success)
        #expect(model.state.blueprints == 4)
        #expect(model.state.totalBlueprintsEarned == 5)
        #expect(model.blueprintPerkRank(.perfectStrike) == 1)
        #expect(abs(model.blueprintMultiplier - beforeMult) < 0.0001)
    }

    @Test func perkEffectsMatchCatalogMath() {
        #expect(Phase3Catalog.perfectStrikeBonusFraction(rank: 0) == 0.5)
        #expect(Phase3Catalog.perfectStrikeBonusFraction(rank: 2) == 1.0)
        #expect(Phase3Catalog.offlineCapBonusSeconds(rank: 3) == 6 * 3600)
        #expect(Phase3Catalog.offlineEfficiency(rank: 2) == 1.2)
        #expect(Phase3Catalog.starterToolboxBuilderBucks(rank: 3) == 4_000)
        #expect(Phase3Catalog.crewDiscountMultiplier(rank: 5) == 0.75)
    }

    @Test func renovationKeepsPerksAndAppliesStarterToolbox() throws {
        var state = GameState.fresh()
        state.currentJobIndex = GameCatalog.jobs.count
        state.runNailsHammered = 1_000_000
        state.blueprints = 3
        state.totalBlueprintsEarned = 3
        state.builderBucks = 100
        state.purchasedBuilderBucks = 40
        state.blueprintPerkRanks[BlueprintPerkID.starterToolbox.rawValue] = 2
        state.blueprintPerkRanks[BlueprintPerkID.crewDiscount.rawValue] = 1
        state.unlockedSynergies = [CrewSynergyID.nailgunTapAssist.rawValue]

        let model = GameModel(state: state)
        let preview = try #require(model.renovationPreview)
        #expect(model.performBlueprintRenovation().success)

        #expect(model.blueprintPerkRank(.starterToolbox) == 2)
        #expect(model.blueprintPerkRank(.crewDiscount) == 1)
        #expect(model.hasSynergy(.nailgunTapAssist))
        let starter = Phase3Catalog.starterToolboxBuilderBucks(rank: 2)
        #expect(model.state.builderBucks == 40 + starter)
        #expect(model.state.purchasedBuilderBucks == 40)
        #expect(model.state.blueprints == 3 + preview.blueprintsToEarn)
        #expect(model.state.totalBlueprintsEarned == 3 + preview.blueprintsToEarn)
        #expect(model.state.helperCounts.values.allSatisfy { $0 == 0 })
    }

    @Test func crewDiscountLowersHelperHireCost() {
        var state = GameState.fresh()
        state.blueprintPerkRanks[BlueprintPerkID.crewDiscount.rawValue] = 5 // 25% off
        state.builderBucks = 10_000
        let model = GameModel(state: state)
        let base = GameCatalog.helperCost(id: "apprentice", owned: 0)
        let discounted = model.helperCost(id: "apprentice")
        #expect(discounted == max(1, Int((Double(base) * 0.75).rounded())))
        #expect(model.buyHelper(id: "apprentice").success)
        #expect(model.state.builderBucks == 10_000 - discounted)
    }

    @Test func perfectStrikePerkWidensWindowAndRaisesBonus() {
        var state = GameState.fresh()
        state.handleTier = 0
        state.blueprintPerkRanks[BlueprintPerkID.perfectStrike.rawValue] = 4
        let model = GameModel(state: state)
        #expect(model.perfectStrikeBonusFraction == Phase3Catalog.perfectStrikeBonusFraction(rank: 4))
        #expect(model.perfectStrikeWindowDuration
            == PerfectStrikeTiming.windowDuration + Phase3Catalog.perfectStrikeWindowBonus(rank: 4))

        var timing = PerfectStrikeTiming()
        let t0 = Date(timeIntervalSinceReferenceDate: 10)
        _ = GameplayHitScoring.resolveManualHit(model: model, timing: &timing, now: t0)
        let sweet = t0.addingTimeInterval(PerfectStrikeTiming.returnCompleteDelay + 0.01)
        let hit = GameplayHitScoring.resolveManualHit(model: model, timing: &timing, now: sweet)
        #expect(hit.wasPerfectStrike)
        let expectedBonus = PerfectStrikeTiming.bonusNails(
            for: model.nailsPerHit,
            bonusFraction: model.perfectStrikeBonusFraction
        )
        #expect(hit.displayNails == model.nailsPerHit + expectedBonus)
    }

    // MARK: - Crew Synergies

    @Test func synergyRequiresPrerequisitesAndSpendsBuilderBucks() {
        var state = GameState.fresh()
        state.builderBucks = 10_000
        state.helperCounts["apprentice"] = 4 // need 5
        state.helperCounts["framing"] = 1
        let model = GameModel(state: state)
        #expect(!model.buyCrewSynergy(.apprenticeFraming).success)

        state.helperCounts["apprentice"] = 5
        model.replaceState(state)
        #expect(model.buyCrewSynergy(.apprenticeFraming).success)
        #expect(model.hasSynergy(.apprenticeFraming))
        #expect(model.state.builderBucks == 10_000 - Phase3Catalog.crewSynergy(id: .apprenticeFraming).cost)
        #expect(!model.buyCrewSynergy(.apprenticeFraming).success)
    }

    @Test func apprenticeFramingBoostsFramingOutput() {
        var state = GameState.fresh()
        state.helperCounts["apprentice"] = 10
        state.helperCounts["framing"] = 1 // 15 nps base
        state.unlockedSynergies = [CrewSynergyID.apprenticeFraming.rawValue]
        let model = GameModel(state: state)
        // Framing: 15 * (1 + 10*0.04) = 21; apprentices: 10 * 1.0 * 2× milestone = 20
        #expect(abs(model.helperNailsPerSecond(id: "framing") - 21.0) < 0.0001)
        #expect(abs(model.helperNailsPerSecond(id: "apprentice") - 20.0) < 0.0001)
    }

    @Test func nailgunTapAssistAddsIdleFractionToTaps() {
        var state = GameState.fresh()
        state.helperCounts["nailgun"] = 5 // 10 nps, no milestone
        state.unlockedSynergies = [CrewSynergyID.nailgunTapAssist.rawValue]
        let model = GameModel(state: state)
        let expected = max(0, Int((model.nailsPerSecond * Phase3Catalog.nailgunTapIdleFraction).rounded()))
        #expect(model.tapAssistBonusNails == expected)
        #expect(expected > 0)

        let hit = GameplayHitScoring.resolveHoldTick(model: model)
        #expect(hit.displayNails == model.nailsPerHit + expected)
    }

    @Test func pneumaticCraneBoostsCraneOutput() {
        var state = GameState.fresh()
        state.helperCounts["pneumatic"] = 2
        state.helperCounts["crane"] = 1 // 300 nps
        state.unlockedSynergies = [CrewSynergyID.pneumaticCrane.rawValue]
        let model = GameModel(state: state)
        let expected = 300.0 * (1.0 + 2.0 * Phase3Catalog.pneumaticCraneBonusPerRig)
        #expect(abs(model.helperNailsPerSecond(id: "crane") - expected) < 0.0001)
    }

    // MARK: - Daily Jobsite Bonus

    @Test func dailyBonusScalesWithJobAndStreak() {
        let jobReward = 1_000
        #expect(Phase3Catalog.dailyBuilderBucksReward(streakDay: 1, jobReward: jobReward) == 100)
        #expect(Phase3Catalog.dailyBuilderBucksReward(streakDay: 7, jobReward: jobReward) == 550)
        #expect(Phase3Catalog.dailyBuilderBucksReward(streakDay: 1, jobReward: 10)
            == Phase3Catalog.dailyMinimumBuilderBucks)
    }

    @Test func dailyStreakAdvancesOnConsecutiveCalendarDays() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!

        var state = GameState.fresh()
        state.currentJobIndex = 0 // picture — 30 BB
        let model = GameModel(state: state)

        let day1 = calendar.date(from: DateComponents(year: 2026, month: 3, day: 1, hour: 9))!
        let claim1 = model.claimDailyBonus(now: day1, calendar: calendar)
        #expect(claim1?.streakDay == 1)
        let expected1 = Phase3Catalog.dailyBuilderBucksReward(
            streakDay: 1,
            jobReward: model.currentJob!.builderBucksReward
        )
        #expect(claim1?.builderBucksAwarded == expected1)
        #expect(!model.canClaimDailyBonus(now: day1, calendar: calendar))

        let day2 = calendar.date(from: DateComponents(year: 2026, month: 3, day: 2, hour: 8))!
        let claim2 = model.claimDailyBonus(now: day2, calendar: calendar)
        #expect(claim2?.streakDay == 2)

        // Skip a day → streak resets to 1.
        let day4 = calendar.date(from: DateComponents(year: 2026, month: 3, day: 4, hour: 10))!
        let claim4 = model.claimDailyBonus(now: day4, calendar: calendar)
        #expect(claim4?.streakDay == 1)
    }

    @Test func dailyBonusRejectsClockJumpIntoPast() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let model = GameModel(state: .fresh())
        let claimTime = calendar.date(from: DateComponents(year: 2026, month: 5, day: 10, hour: 12))!
        #expect(model.claimDailyBonus(now: claimTime, calendar: calendar) != nil)

        let past = claimTime.addingTimeInterval(-3600)
        #expect(!model.canClaimDailyBonus(now: past, calendar: calendar))
        #expect(model.claimDailyBonus(now: past, calendar: calendar) == nil)
    }

    @Test func dailyBonusRejectsSecondClaimAfterTravellingWest() {
        var tokyo = Calendar(identifier: .gregorian)
        tokyo.timeZone = TimeZone(identifier: "Asia/Tokyo")!
        var losAngeles = Calendar(identifier: .gregorian)
        losAngeles.timeZone = TimeZone(identifier: "America/Los_Angeles")!
        let model = GameModel(state: .fresh())
        let claimTime = tokyo.date(from: DateComponents(year: 2026, month: 5, day: 10, hour: 9))!
        #expect(model.claimDailyBonus(now: claimTime, calendar: tokyo)?.streakDay == 1)

        // Still May 9, then May 10, in Los Angeles.
        #expect(!model.canClaimDailyBonus(now: claimTime.addingTimeInterval(3600), calendar: losAngeles))
        let sameLocalDay = losAngeles.date(from: DateComponents(year: 2026, month: 5, day: 10, hour: 12))!
        #expect(!model.canClaimDailyBonus(now: sameLocalDay, calendar: losAngeles))

        let nextLocalDay = losAngeles.date(from: DateComponents(year: 2026, month: 5, day: 11, hour: 8))!
        #expect(model.claimDailyBonus(now: nextLocalDay, calendar: losAngeles)?.streakDay == 2)
    }

    @Test func dailyDayKeyIgnoresDeviceCalendarSystem() {
        let utc = TimeZone(secondsFromGMT: 0)!
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = utc
        var buddhist = Calendar(identifier: .buddhist)
        buddhist.timeZone = utc
        let date = gregorian.date(from: DateComponents(year: 2026, month: 5, day: 10, hour: 12))!
        #expect(Phase3Catalog.calendarDayKey(for: date, calendar: buddhist) == "2026-05-10")
        #expect(Phase3Catalog.calendarDaysBetween(fromKey: "2026-05-10", toKey: "2026-05-11", calendar: buddhist) == 1)
    }

    // MARK: - Offline Welcome Back

    @Test func unseenOfflineSummariesMerge() {
        let first = OfflineProgressSummary(secondsAway: 100, cappedSeconds: 80, nailsEarned: 5, builderBucksEarned: 10, jobsCompleted: 1, completedJobNames: ["A"])
        let second = OfflineProgressSummary(secondsAway: 50, cappedSeconds: 50, nailsEarned: 3, builderBucksEarned: 20, jobsCompleted: 1, completedJobNames: ["B"])
        let merged = first.merged(with: second)
        #expect(merged == OfflineProgressSummary(secondsAway: 150, cappedSeconds: 130, nailsEarned: 8, builderBucksEarned: 30, jobsCompleted: 2, completedJobNames: ["A", "B"]))
        let notes = WelcomeBackViewController.notes(for: merged)
        #expect(notes.count == 2)
        #expect(notes[0].contains("Offline cap applied"))
        #expect(notes[0].contains(ConstructionTheme.formatDuration(130)))
        #expect(notes[0].contains(ConstructionTheme.formatDuration(150)))
        #expect(notes[1] == "Finished: A, B")
    }

    @Test func offlineSummaryIncludesCompletedJobNames() throws {
        var state = GameState.fresh()
        state.handleTier = GameCatalog.handles.count - 1
        state.helperCounts["crane"] = 10
        state.currentJobIndex = 0
        state.lastSaveDate = Date().addingTimeInterval(-3_600)
        let model = GameModel(state: state)
        let summary = try #require(model.applyOfflineProgress())
        #expect(summary.nailsEarned > 0)
        #expect(summary.jobsCompleted >= 1)
        #expect(!summary.completedJobNames.isEmpty)
        #expect(WelcomeBackViewController.notes(for: summary).contains { $0.hasPrefix("Finished: ") })
    }

    @Test func offlineCrewPerkExtendsCapAndEfficiency() {
        var state = GameState.fresh()
        state.blueprintPerkRanks[BlueprintPerkID.offlineCrew.rawValue] = 2
        state.helperCounts["apprentice"] = 1 // 1 nps
        state.lastSaveDate = Date().addingTimeInterval(-100_000)
        let model = GameModel(state: state)
        #expect(model.offlineCapSeconds == GameCatalog.offlineCapSeconds + 4 * 3600)
        #expect(abs(model.offlineEfficiency - 1.2) < 0.0001)

        let summary = model.applyOfflineProgress()!
        let expected = Int(model.offlineCapSeconds * model.offlineEfficiency * 1.0)
        #expect(summary.nailsEarned == expected)
    }

    // MARK: - Next Goal & pacing

    @Test func nextGoalPrefersAffordableHandle() {
        var state = GameState.fresh()
        state.builderBucks = 15
        let model = GameModel(state: state)
        let cue = NextGoalAdvisor.cue(for: model)
        guard case .handle(let name, let cost) = cue.kind else {
            Issue.record("Expected handle goal, got \(cue.kind)")
            return
        }
        #expect(name == "Worn Grip")
        #expect(cost == 15)
        #expect(cue.detail.contains("In the Store"))
    }

    @Test func nextGoalReportsProgressTowardUnaffordablePurchase() {
        var state = GameState.fresh()
        state.builderBucks = 12
        let cue = NextGoalAdvisor.cue(for: GameModel(state: state))
        guard case .handle = cue.kind else {
            Issue.record("Expected handle goal, got \(cue.kind)")
            return
        }
        #expect(cue.progress == 0.8)
    }

    @Test func earlyJobPacingStillIncreases() {
        for index in 1..<GameCatalog.jobs.count {
            #expect(GameCatalog.jobs[index].nailsRequired > GameCatalog.jobs[index - 1].nailsRequired)
            #expect(GameCatalog.jobs[index].builderBucksReward > GameCatalog.jobs[index - 1].builderBucksReward)
        }
        // First three jobs should fund Worn Grip (15) and reach toward Apprentice (50).
        let earlyBB = GameCatalog.jobs.prefix(3).map(\.builderBucksReward).reduce(0, +)
        #expect(earlyBB >= 50)
        #expect(GameCatalog.jobs[0].builderBucksReward >= 25)
    }
}
