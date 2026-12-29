import Foundation
import Testing
@testable import HammerAndNail

struct CelebrationsAndRenovationTests {

    // MARK: - Celebration copy

    @Test func jobCompleteCelebrationUsesStampedLettering() {
        let job = GameCatalog.jobs.first { $0.id == "picnic" } ?? GameCatalog.jobs[0]
        let item = JobCompletionBannerItem(
            jobName: job.name,
            blurb: job.blurb,
            builderBucksEarned: job.builderBucksReward,
            completedJobCount: 1,
            jobID: job.id,
            isWorkOrdersOnly: false
        )
        let content = CelebrationContent.jobComplete(item)
        #expect(content.stamp == "JOB DONE!")
        #expect(content.intensity == .medium)
        #expect(content.theme == .kraft)
        #expect(content.title.contains("Job Complete"))
        #expect(content.message.contains("Builder Bucks"))
        #expect(content.artKind == .job(jobID: "picnic") || content.artKind == .job(jobID: job.id))
        #expect(!content.message.contains(job.blurb), "Banner copy stays short — art carries the blurb")
    }

    @Test func renovationFlourishIsMajorBlueprintTheme() {
        let content = CelebrationContent.renovationComplete(
            blueprintsEarned: 11,
            message: "Blueprint Renovation complete! +11 Blueprints."
        )
        #expect(content.intensity == .major)
        #expect(content.theme == .blueprint)
        #expect(content.stamp == "RENOVATED!")
        #expect(content.artKind == .renovated)
        #expect(content.accessibilityAnnouncement.contains("RENOVATED!"))
    }

    @Test func yardPurchaseSuccessAndFailureStampsDiffer() {
        let ok = CelebrationContent.yardPurchase(message: "Equipped Worn Grip!", success: true)
        let no = CelebrationContent.yardPurchase(message: "Need 5 Builder Bucks.", success: false)
        #expect(ok.stamp == "EQUIPPED")
        #expect(ok.intensity == .minor)
        #expect(ok.artKind == .yardPurchase(success: true))
        #expect(no.stamp == "HOLD UP")
        #expect(no.theme == .brass)
        #expect(no.artKind == .yardPurchase(success: false))
    }

    @Test func supplyCrateCelebrationKeepsBuilderBucksWording() {
        let content = CelebrationContent.supplyCrateOpened(bucks: 1_500)
        #expect(content.title == "Supply Crate")
        #expect(content.message.contains("1,500") || content.message.contains("1500"))
        #expect(content.message.contains("Builder Bucks"))
        #expect(content.artKind == .supplyCrate)
        #expect(!content.message.lowercased().contains("job pay"))
    }

    @Test func goldenNailAndAchievementUseDistinctArt() {
        let brass = CelebrationContent.brassBurst(amount: 2_500)
        #expect(brass.artKind == .goldenNail)
        #expect(brass.message.contains("Builder Bucks"))
        let mark = CelebrationContent.craftsmanshipMark(title: "Raised the Timber Barn")
        #expect(mark.artKind == .achievement)
        #expect(mark.stamp == "MARKED!")
    }

    // MARK: - Renovation summary model

    @Test func renovationSummaryPitchAndBeforeAfterNumbers() throws {
        var state = GameState.fresh()
        state.currentJobIndex = GameCatalog.jobs.count
        state.runNailsHammered = 3_000_000
        state.blueprints = 2
        state.totalBlueprintsEarned = 2
        // Purchased bucks are clamped to wallet on migrate — keep them consistent.
        state.builderBucks = 350
        state.purchasedBuilderBucks = 350
        state.blueprintPerkRanks[BlueprintPerkID.starterToolbox.rawValue] = 1
        let model = GameModel(state: state)
        let summary = try #require(RenovationSummary.make(from: model))

        #expect(summary.pitch == RenovationSummary.pitchLine)
        #expect(summary.blueprintsToEarn == 11)
        #expect(summary.currentUnspentBlueprints == 2)
        #expect(summary.resultingUnspentBlueprints == 13)
        #expect(summary.currentMultiplierPercent == 120)
        #expect(summary.resultingMultiplierPercent == 230)
        #expect(summary.beforeAfterHeadline == "120% → 230% production")
        #expect(summary.blueprintsGainLine.contains("+11 Blueprints"))
        #expect(summary.productionFasterDescription.lowercased().contains("faster"))
        #expect(summary.purchasedBuilderBucksKept == 350)
        #expect(summary.starterToolboxBucks == Phase3Catalog.starterToolboxBuilderBucks(rank: 1))
        #expect(summary.confirmButtonTitle == "Renovate & build faster")
        #expect(summary.secondConfirmTitle.contains("Confirm"))
        #expect(summary.secondConfirmMessage.contains("Builder Bucks"))
        #expect(!summary.secondConfirmMessage.lowercased().contains("job pay"))
    }

    @Test func renovationKeepAndResetListsAreAccurate() throws {
        var state = GameState.fresh()
        state.currentJobIndex = GameCatalog.jobs.count
        state.runNailsHammered = 100_000
        state.builderBucks = 200
        state.purchasedBuilderBucks = 200
        let model = GameModel(state: state)
        let summary = try #require(RenovationSummary.make(from: model))

        let resetTitles = summary.resets.map(\.title).joined(separator: " ")
        #expect(resetTitles.contains("Job progress"))
        #expect(resetTitles.contains("helpers") || resetTitles.contains("crew"))
        #expect(resetTitles.contains("Earned Builder Bucks"))

        let keepTitles = summary.keeps.map(\.title).joined(separator: " ")
        #expect(keepTitles.contains("200") || keepTitles.contains("purchased"))
        #expect(keepTitles.contains("Handle"))
        #expect(keepTitles.contains("Blueprint Perks"))
        #expect(keepTitles.contains("Pro Hammer"))
        #expect(keepTitles.contains("trophies") || keepTitles.contains("Craftsmanship"))
        #expect(keepTitles.contains("Nail Finishes") || keepTitles.contains("Board Stains") || keepTitles.contains("colors"))

        // No purchased bucks → that keep row is omitted.
        let none = RenovationSummary.make(
            preview: try #require(model.renovationPreview),
            purchasedBuilderBucks: 0,
            lifetimeBlueprintsEarned: 0,
            starterToolboxRank: 0,
            renovationCount: 0
        )
        #expect(!none.keeps.map(\.title).joined(separator: " ").contains("purchased"))
    }

    @Test func renovationTimingHintScalesWithBonus() {
        let first = RenovationSummary.timingHint(
            blueprintsToEarn: 6,
            currentMultiplier: 1.0,
            resultingMultiplier: 1.6,
            renovationCount: 0
        )
        #expect(first.kind == .strong)

        let strong = RenovationSummary.timingHint(
            blueprintsToEarn: 10,
            currentMultiplier: 2.0,
            resultingMultiplier: 3.0,
            renovationCount: 2
        )
        #expect(strong.kind == .strong)

        let fair = RenovationSummary.timingHint(
            blueprintsToEarn: 5,
            currentMultiplier: 2.0,
            resultingMultiplier: 2.5,
            renovationCount: 1
        )
        #expect(fair.kind == .fair)

        let early = RenovationSummary.timingHint(
            blueprintsToEarn: 2,
            currentMultiplier: 3.0,
            resultingMultiplier: 3.2,
            renovationCount: 4
        )
        #expect(early.kind == .early)
    }

    @Test func yardRowDetailUsesPitchNotDenseParagraph() throws {
        var state = GameState.fresh()
        state.currentJobIndex = GameCatalog.jobs.count
        state.runNailsHammered = 500_000
        let model = GameModel(state: state)
        let summary = try #require(RenovationSummary.make(from: model))
        let yard = YardRowCopy.renovationYardDetail(summary)
        #expect(yard.contains(RenovationSummary.pitchLine))
        #expect(yard.contains(summary.beforeAfterHeadline))
        #expect(yard.contains(summary.timingHint.text))
        // Dense YOU GAIN block remains available for tests / VoiceOver fallbacks.
        let dense = YardRowCopy.renovationPreviewDetail(
            try #require(model.renovationPreview),
            purchasedBuilderBucks: 0
        )
        #expect(dense.contains("YOU GAIN:"))
        #expect(dense.contains("RESETS:"))
        #expect(dense.contains("KEEPS:"))
    }

    @Test func celebrationIntensityHoldTimesScale() {
        #expect(CelebrationIntensity.minor.holdSeconds < CelebrationIntensity.medium.holdSeconds)
        #expect(CelebrationIntensity.medium.holdSeconds < CelebrationIntensity.major.holdSeconds)
        #expect(CelebrationIntensity.minor.confettiBirthRate == 0)
        #expect(CelebrationIntensity.major.confettiBirthRate > CelebrationIntensity.medium.confettiBirthRate)
    }
}
