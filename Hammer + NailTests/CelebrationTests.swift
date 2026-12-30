import Foundation
import Testing
import UIKit
@testable import HammerAndNail

struct CelebrationTests {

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

    @Test func aFinishedHouseIsTheBiggestCelebration() {
        let content = CelebrationContent.houseFinished(built: 1)
        #expect(content.intensity == .major)
        #expect(content.stamp == "HOUSE DONE!")
        #expect(content.title == "Cottage")
        #expect(content.artKind == .house(0))
        #expect(content.message == "Every nail is now ×2\n+5 free Apprentice")
        // Once every kind of helper has joined, only the nails are left to brag about.
        #expect(CelebrationContent.houseFinished(built: 9).message == "Every nail is now ×512")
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
        let kinds: [YardPurchaseKind] = [.handle] + GameCatalog.helpers.map { .helper(id: $0.id) }
        all += kinds.map { .yardPurchase(message: "Hired Crane Crew. Crew size: 2.", success: true, kind: $0) }
        all += [
            .yardPurchase(message: "Need 5 Builder Bucks.", success: false),
            .craftsmanshipMark(title: "Timberline Finish"),
            .foremanRush(duration: 30, multiplier: 5),
            .brassBurst(amount: 2_500),
            .supplyCrateOpened(bucks: 1_500),
            .houseFinished(built: 1),
            .workshopToast(title: "Heads Up", message: "Check the Store."),
            .subtleInfo(title: "iCloud Sync", body: "Saved to iCloud."),
        ]
        return all
    }

    @Test @MainActor func everyCelebrationHasItsOwnArtworkInTheCatalog() throws {
        var kinds = Self.allCelebrations.map(\.artKind)
        kinds += [.job(jobID: nil), .welcomeBack, .toolboxStamp]
        kinds += HouseCatalog.houses.indices.dropFirst().map { .house($0) }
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

    @Test func celebrationIntensityHoldTimesScale() {
        #expect(CelebrationIntensity.minor.holdSeconds < CelebrationIntensity.medium.holdSeconds)
        #expect(CelebrationIntensity.medium.holdSeconds < CelebrationIntensity.major.holdSeconds)
        #expect(CelebrationIntensity.minor.confettiBirthRate == 0)
        #expect(CelebrationIntensity.major.confettiBirthRate > CelebrationIntensity.medium.confettiBirthRate)
    }
}
