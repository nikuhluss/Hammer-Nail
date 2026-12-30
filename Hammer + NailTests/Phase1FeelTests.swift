import Foundation
import Testing
@testable import HammerAndNail

struct Phase1FeelTests {

    // MARK: - Every hit counted

    @Test func everyHitScoresAndPaysTheSame() {
        let model = GameModel(state: .fresh())
        for _ in 0..<12 {
            let hit = model.hammer()
            #expect(hit.nailsAdded == 1)
            #expect(hit.builderBucksEarned == 1)
        }
        #expect(model.state.totalNailsHammered == 12)
        #expect(model.state.builderBucks == 12)
        #expect(model.state.lifetimeTaps == 12)
        #expect(model.state.lifetimeHandNails == 12)
    }

    @Test func aBatchOfSwingsMatchesSingleOnes() {
        var state = GameState.fresh()
        state.handleTier = 2
        let batch = GameModel(state: state), singles = GameModel(state: state)
        batch.hammer(times: 5)
        for _ in 0..<5 { singles.hammer() }
        #expect(batch.state.totalNailsHammered == singles.state.totalNailsHammered)
        #expect(batch.state.lifetimeTaps == 5)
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
        defer { defaults.removePersistentDomain(forName: suite) }

        try PlayerFeedbackPreferences.withIsolatedTestStores(defaults: defaults) {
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
}
