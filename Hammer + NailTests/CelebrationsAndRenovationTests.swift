import Foundation
import Testing
import UIKit
@testable import HammerAndNail

struct CelebrationsAndRenovationTests {

    // MARK: - Celebration copy

    @Test func jobCompleteCelebrationUsesStampedLettering() throws {
        let job = try #require(GameCatalog.jobs.first { $0.id == "picnic" })
        let item = try #require(JobCompletionBannerItem.from(jobs: [job], bucks: job.builderBucksReward))
        let content = CelebrationContent.jobComplete(item)
        #expect(content.stamp == "JOB DONE!")
        #expect(content.intensity == .medium)
        #expect(content.theme == .kraft)
        #expect(content.title == job.name)
        #expect(content.message.contains("Builder Bucks"))
        #expect(!content.message.contains(job.blurb))
        #expect(content.artKind == .job(jobID: "picnic"))
        // VoiceOver still hears the full announcement.
        #expect(content.accessibilityAnnouncement.contains("Job Complete"))
        #expect(content.accessibilityAnnouncement.contains(job.blurb))
    }

    @Test func batchAndWorkOrderBannersPickTheRightArt() throws {
        let cabin = try #require(GameCatalog.jobs.last)
        let order = GameCatalog.workOrder(number: 1)
        let mixed = CelebrationContent.jobComplete(try #require(JobCompletionBannerItem.from(jobs: [cabin, order], bucks: 100)))
        #expect(mixed.stamp == "BOARD CLEAR!")
        #expect(mixed.artKind == .job(jobID: cabin.id))
        let only = CelebrationContent.jobComplete(try #require(JobCompletionBannerItem.from(jobs: [order], bucks: 100)))
        #expect(only.artKind.assetName == "celebration-job-workorder")
    }

    @Test func renovationFlourishIsMajorBlueprintTheme() {
        let full = "Blueprint Renovation complete! +11 Blueprints."
        let content = CelebrationContent.renovationComplete(blueprintsEarned: 11, message: full, starterToolboxBucks: 200)
        #expect(content.intensity == .major)
        #expect(content.theme == .blueprint)
        #expect(content.stamp == "RENOVATED!")
        #expect(content.artKind == .renovated)
        #expect(content.message.contains("+11 Blueprints"))
        #expect(content.message.contains("+200 Builder Bucks"))
        #expect(content.accessibilityAnnouncement.contains("RENOVATED!"))
        #expect(content.accessibilityAnnouncement.contains(full))
    }

    @Test func yardPurchaseSuccessAndFailureStampsDiffer() {
        let ok = CelebrationContent.yardPurchase(message: "Equipped Worn Grip!", success: true)
        let no = CelebrationContent.yardPurchase(message: "Need 5 Builder Bucks.", success: false)
        #expect(ok.stamp == "EQUIPPED")
        #expect(ok.intensity == .minor)
        #expect(ok.artKind == .yardPurchase(.handle))
        #expect(no.stamp == "HOLD UP")
        #expect(no.theme == .brass)
        #expect(no.artKind == .yardHoldUp)
        let perk = CelebrationContent.yardPurchase(message: "Unlocked!", success: true, kind: .perk)
        #expect(perk.artKind.assetName == "celebration-yard-perk")
    }

    @Test func supplyCrateCelebrationKeepsBuilderBucksWording() {
        let content = CelebrationContent.supplyCrateOpened(bucks: 1_500)
        #expect(content.title == "Supply Crate Opened")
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

    // MARK: - Banner art and chrome

    private static var allCelebrations: [CelebrationContent] {
        var all: [CelebrationContent] = GameCatalog.jobs.compactMap {
            JobCompletionBannerItem.from(jobs: [$0], bucks: $0.builderBucksReward).map(CelebrationContent.jobComplete)
        }
        let kinds: [YardPurchaseKind] = [.handle, .perk, .synergy] + GameCatalog.helpers.map { .helper(id: $0.id) }
        all += kinds.map { .yardPurchase(message: "Hired Crane Crew. Crew size: 2.", success: true, kind: $0) }
        all += [
            .yardPurchase(message: "Need 5 Builder Bucks.", success: false),
            .craftsmanshipMark(title: "Timberline Finish"),
            .foremanRush(duration: 30, multiplier: 5),
            .brassBurst(amount: 2_500),
            .toolboxStamped(streakDay: 3, bucks: 400, jobSharePercent: 20),
            .supplyCrateOpened(bucks: 1_500),
            .renovationComplete(blueprintsEarned: 10, message: "", starterToolboxBucks: 200),
            .workshopToast(title: "Heads Up", message: "Check the Yard."),
            .subtleInfo(title: "iCloud Sync", body: "Saved to iCloud."),
        ]
        return all
    }

    @Test @MainActor func everyCelebrationHasItsOwnArtworkInTheCatalog() throws {
        var kinds = Self.allCelebrations.map(\.artKind)
        kinds += [.job(jobID: nil), .welcomeBack]
        #expect(Set(kinds.map(\.assetName)).count == kinds.count)
        for kind in kinds {
            let image = try #require(UIImage(named: kind.assetName), "Missing \(kind.assetName)")
            let ratio = Double(image.size.width / image.size.height)
            #expect(abs(ratio - kind.aspectRatio) < 0.01, "\(kind.assetName)")
        }
    }

    @Test(arguments: [(CGFloat(375), UIUserInterfaceSizeClass.compact), (CGFloat(1024), UIUserInterfaceSizeClass.regular)])
    @MainActor func everyBannerSharesOnePathForFillAndBorder(width: CGFloat, sizeClass: UIUserInterfaceSizeClass) throws {
        let host = UIView(frame: CGRect(x: 0, y: 0, width: width, height: 900))
        host.traitOverrides.horizontalSizeClass = sizeClass
        host.updateTraitsIfNeeded()
        for content in Self.allCelebrations {
            let banner = try #require(
                CelebrationPresenter.presentBanner(content, in: host, below: nil) as? CelebrationBannerView
            )
            host.layoutIfNeeded()
            banner.layoutIfNeeded()
            #expect(banner.bounds.width > 300 && banner.bounds.width <= width)
            #expect(banner.bounds.height > 60 && banner.bounds.height < 700)
            #expect(banner.art.hasArtwork)

            let shape = banner.bodyShape
            #expect(shape.fillColor != nil && shape.strokeColor != nil && shape.lineWidth > 0)
            #expect(banner.layer.borderWidth == 0)
            let path = try #require(shape.path)
            let outer = path.boundingBoxOfPath.insetBy(dx: -shape.lineWidth / 2, dy: -shape.lineWidth / 2)
            #expect(abs(outer.minX - banner.bodyRect.minX) < 0.5)
            #expect(abs(outer.minY - banner.bodyRect.minY) < 0.5)
            #expect(abs(outer.width - banner.bodyRect.width) < 0.5)
            banner.removeFromSuperview()
        }
    }

    @Test @MainActor func reduceMotionKeepsArtworkStill() {
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 800))
        for reduce in [true, false] {
            let art = CelebrationIllustrationView(artKind: .achievement, reduceMotion: reduce)
            window.addSubview(art)
            NSLayoutConstraint.activate([
                art.widthAnchor.constraint(equalToConstant: 120),
                art.heightAnchor.constraint(equalToConstant: 90),
            ])
            window.layoutIfNeeded()
            art.layoutIfNeeded()
            #expect(art.isAnimating == !reduce)
            art.removeFromSuperview()
        }
    }

    // MARK: - Renovation summary model

    @Test func renovationSummaryPitchAndBeforeAfterNumbers() throws {
        var state = GameState.fresh()
        state.currentJobIndex = GameCatalog.jobs.count
        state.runNailsHammered = 60_000_000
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
