import Foundation
import Testing
@testable import HammerAndNail

struct Phase1FeelTests {

    // MARK: - Every hit counted

    @Test func rapidManualHitsAllScoreEvenBackToBack() {
        let model = GameModel(state: .fresh())
        var timing = PerfectStrikeTiming()
        let before = model.state.totalNailsHammered

        // Simulate a flurry of taps faster than the swing animation (~0.11s).
        for i in 0..<12 {
            let now = Date(timeIntervalSinceReferenceDate: Double(i) * 0.02)
            _ = GameplayHitScoring.resolveManualHit(model: model, timing: &timing, now: now)
        }

        #expect(model.state.totalNailsHammered - before >= 12)
    }

    @Test func holdTicksAlwaysScoreWithoutNeedingPerfectTiming() {
        let model = GameModel(state: .fresh())
        let before = model.state.totalNailsHammered
        for _ in 0..<8 {
            let hit = GameplayHitScoring.resolveHoldTick(model: model)
            #expect(!hit.wasPerfectStrike)
            #expect(hit.displayNails == 1)
        }
        #expect(model.state.totalNailsHammered - before == 8)
    }

    @Test func hammerExtraNailsAddsPerfectBonusOnTopOfNailsPerHit() {
        var state = GameState.fresh()
        state.handleTier = 2 // Taped Grip = 4
        let model = GameModel(state: state)
        let result = model.hammer(extraNails: 2)
        #expect(result.nailsAdded == 6)
        #expect(model.state.totalNailsHammered == 6)
    }

    // MARK: - Nail progress depth

    @Test func nailDepthStartsRaisedAndSinksWithJobProgress() {
        let raised = NailProgressDepth.worldY(progress: 0)
        let seated = NailProgressDepth.worldY(progress: 1)
        #expect(abs(raised - NailProgressDepth.fullyRaisedY) < 0.0001)
        #expect(abs(seated - NailProgressDepth.fullySeatedY) < 0.0001)
        #expect(seated < raised)

        let mid = NailProgressDepth.progress(
            currentJobProgress: 12,
            nailsRequired: 25,
            isAllJobsComplete: false,
            totalNailsHammered: 12,
            cycleNails: NailProgressDepth.minimumCycleNails
        )
        #expect(abs(mid - 0.48) < 0.001)
        let midY = NailProgressDepth.worldY(progress: mid)
        #expect(midY < raised && midY > seated)
    }

    @Test func nailPresentsFreshAfterJobComplete() {
        #expect(NailProgressDepth.shouldPresentFreshNail(
            jobsJustCompleted: 1, isAllJobsComplete: false,
            previousTotal: 24, totalNailsHammered: 25, cycleNails: 100
        ))
        #expect(!NailProgressDepth.shouldPresentFreshNail(
            jobsJustCompleted: 0, isAllJobsComplete: false,
            previousTotal: 99, totalNailsHammered: 100, cycleNails: 100
        ))
    }

    /// 75 and 150 are Titanium Core without and with Pro Hammer.
    @Test(arguments: [1, 16, 75, 150])
    func postCampaignNailOnlyRisesWhenAFreshNailIsPresented(nailsPerHit: Int) {
        let cycle = NailProgressDepth.cycleNails(nailsPerHit: nailsPerHit, nailsPerSecond: 0)
        var total = 73_455
        var freshNails = 0
        func depth(_ total: Int) -> Float {
            NailProgressDepth.progress(
                currentJobProgress: 0, nailsRequired: nil,
                isAllJobsComplete: true, totalNailsHammered: total, cycleNails: cycle
            )
        }

        for _ in 0..<300 {
            let next = total + nailsPerHit
            let fresh = NailProgressDepth.shouldPresentFreshNail(
                jobsJustCompleted: 0, isAllJobsComplete: true,
                previousTotal: total, totalNailsHammered: next, cycleNails: cycle
            )
            if fresh { freshNails += 1 } else { #expect(depth(next) > depth(total)) }
            total = next
        }
        #expect(freshNails >= 2)
    }

    // MARK: - Sound / haptics preferences

    @Test func soundAndHapticsDefaultOnAndPersist() throws {
        let suite = "Phase1FeelTests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer {
            PlayerFeedbackPreferences.defaultsOverride = nil
            defaults.removePersistentDomain(forName: suite)
        }
        PlayerFeedbackPreferences.defaultsOverride = defaults
        PlayerFeedbackPreferences.resetToDefaults()

        #expect(PlayerFeedbackPreferences.isSoundEnabled)
        #expect(PlayerFeedbackPreferences.isHapticsEnabled)

        PlayerFeedbackPreferences.isSoundEnabled = false
        PlayerFeedbackPreferences.isHapticsEnabled = false
        #expect(!PlayerFeedbackPreferences.isSoundEnabled)
        #expect(!PlayerFeedbackPreferences.isHapticsEnabled)

        PlayerFeedbackPreferences.isSoundEnabled = true
        #expect(PlayerFeedbackPreferences.isSoundEnabled)
        #expect(!PlayerFeedbackPreferences.isHapticsEnabled)
    }

    @Test func proceduralStrikeWAVLooksLikeValidPCM() {
        let data = HammerFeedbackPlayer.synthesizeStrikeWAV()
        #expect(data.count > 44)
        #expect(String(data: data.prefix(4), encoding: .ascii) == "RIFF")
        #expect(String(data: data.subdata(in: 8..<12), encoding: .ascii) == "WAVE")
    }

    // MARK: - Non-blocking completion queue

    @Test func jobCompletionQueueEnqueuesAndSerializesDisplay() {
        let queue = JobCompletionBannerQueue()
        let job = GameCatalog.jobs[0]
        queue.enqueue(jobs: [job], bucks: job.builderBucksReward)
        queue.enqueue(jobs: [GameCatalog.jobs[1]], bucks: GameCatalog.jobs[1].builderBucksReward)

        #expect(queue.hasPending)
        let first = queue.dequeueIfIdle()
        #expect(first?.jobName == job.name)
        #expect(first?.builderBucksEarned == job.builderBucksReward)
        #expect(first?.title == "Job Complete!")
        #expect(first?.body.contains("Builder Bucks") == true)

        // Busy until markDisplayFinished — second item stays queued.
        #expect(queue.dequeueIfIdle() == nil)
        #expect(queue.hasPending)

        queue.markDisplayFinished()
        let second = queue.dequeueIfIdle()
        #expect(second?.completedJobCount == 1)
        #expect(second?.jobName == GameCatalog.jobs[1].name)
    }

    @Test func coveredBannerIsShownAgainBeforeLaterOnes() {
        let queue = JobCompletionBannerQueue()
        queue.enqueue(jobs: [GameCatalog.jobs[0]], bucks: 25)
        queue.enqueue(jobs: [GameCatalog.jobs[1]], bucks: 45)

        let covered = queue.dequeueIfIdle()!
        queue.requeueFirst(covered)
        queue.markDisplayFinished()

        #expect(queue.dequeueIfIdle() == covered)
        queue.markDisplayFinished()
        #expect(queue.dequeueIfIdle()?.jobName == GameCatalog.jobs[1].name)
    }

    @Test func multiJobBannerUsesPluralCopy() {
        let item = JobCompletionBannerItem.from(
            jobs: [GameCatalog.jobs[0], GameCatalog.jobs[1]],
            bucks: 70
        )
        #expect(item?.title == "Jobs Complete!")
        #expect(item?.completedJobCount == 2)
        #expect(item?.body.contains("Builder Bucks") == true)
    }

    // MARK: - Perfect strike timing

    @Test func perfectStrikeOnlyInsideReturnWindowAndAddsModestBonus() {
        var timing = PerfectStrikeTiming()
        let t0 = Date(timeIntervalSinceReferenceDate: 1_000)
        timing.markManualHit(at: t0)

        #expect(!timing.isInSweetSpot(at: t0.addingTimeInterval(0.05)))
        #expect(timing.isInSweetSpot(at: t0.addingTimeInterval(0.12)))
        #expect(timing.isInSweetSpot(at: t0.addingTimeInterval(0.20)))
        #expect(!timing.isInSweetSpot(at: t0.addingTimeInterval(0.40)))

        #expect(PerfectStrikeTiming.bonusNails(for: 1) == 1)
        #expect(PerfectStrikeTiming.bonusNails(for: 4) == 2)
        #expect(PerfectStrikeTiming.bonusNails(for: 8) == 4)
    }

    @Test func resolveManualHitAwardsPerfectBonusOnlyInWindow() {
        let model = GameModel(state: .fresh())
        var timing = PerfectStrikeTiming()
        let t0 = Date(timeIntervalSinceReferenceDate: 5_000)

        let first = GameplayHitScoring.resolveManualHit(model: model, timing: &timing, now: t0)
        #expect(!first.wasPerfectStrike)
        #expect(first.displayNails == 1)

        let perfect = GameplayHitScoring.resolveManualHit(
            model: model,
            timing: &timing,
            now: t0.addingTimeInterval(0.13)
        )
        #expect(perfect.wasPerfectStrike)
        #expect(perfect.displayNails == 1 + PerfectStrikeTiming.bonusNails(for: 1))
        #expect(model.state.totalNailsHammered == first.nailsAdded + perfect.nailsAdded)
    }
}
