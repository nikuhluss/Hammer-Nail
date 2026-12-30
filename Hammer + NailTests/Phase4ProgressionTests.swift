import Foundation
import UIKit
import Testing
@testable import HammerAndNail

struct Phase4ProgressionTests {

    // MARK: - Achievements

    @Test func achievementIDsUseLeaderboardPrefix() {
        for id in AchievementID.allCases {
            #expect(id.gameCenterID.hasPrefix("com.app.Hammer_Nail.achievement."))
            #expect(!id.title.isEmpty)
            // Only the twelve registered in App Store Connect carry points and get reported.
            #expect((id.points > 0) == id.isOnGameCenter)
        }
        #expect(AchievementID.gameCenterIDs.count == 12)
    }

    @Test func achievementThresholdsTrackMilestones() {
        var state = GameState.fresh()
        #expect(!AchievementEvaluator.evaluate(.firstJob, state: state).isComplete)
        #expect(!AchievementEvaluator.evaluate(.nailsTenThousand, state: state).isComplete)

        state.lifetimeCompletedJobIDs = ["picture"]
        #expect(AchievementEvaluator.evaluate(.firstJob, state: state).isComplete)

        state.totalNailsHammered = 9_999
        #expect(!AchievementEvaluator.evaluate(.nailsTenThousand, state: state).isComplete)
        state.totalNailsHammered = 10_000
        #expect(AchievementEvaluator.evaluate(.nailsTenThousand, state: state).isComplete)

        state.lifetimeGoldenNailsCaught = 5
        #expect(AchievementEvaluator.evaluate(.goldenFive, state: state).isComplete)
        #expect(!AchievementEvaluator.evaluate(.goldenTwentyFive, state: state).isComplete)

        state.helperCounts["apprentice"] = 10
        #expect(AchievementEvaluator.evaluate(.crewTen, state: state).isComplete)

        state.renovationCount = 1
        #expect(AchievementEvaluator.evaluate(.renovation, state: state).isComplete)
    }

    @Test func grantPendingSealsAchievementsOnce() {
        let model = GameModel(state: .fresh())
        _ = model.applyNails(GameCatalog.jobs[0].nailsRequired)
        let first = model.grantPendingCosmeticsAndAchievements()
        #expect(first.achievements.contains(.firstJob))
        #expect(model.state.unlockedAchievementIDs.contains(AchievementID.firstJob.rawValue))
        let second = model.grantPendingCosmeticsAndAchievements()
        #expect(second.achievements.isEmpty)
    }

    // MARK: - Trophy Shelf

    @Test func trophyShelfPersistsAcrossBlueprintRenovation() throws {
        var state = GameState.fresh()
        state.currentJobIndex = GameCatalog.jobs.count
        state.runNailsHammered = 500_000
        state.lifetimeCompletedJobIDs = GameCatalog.jobs.map(\.id)
        state.lifetimeWorkOrdersCompleted = 2
        let model = GameModel(state: state)

        for job in GameCatalog.jobs {
            let trophy = try #require(WorkshopTrophyCatalog.plaques.first { $0.id == job.id })
            #expect(WorkshopTrophyCatalog.isUnlocked(trophy, state: model.state))
        }

        #expect(model.performBlueprintRenovation().success)
        #expect(model.state.currentJobIndex == 0)
        #expect(model.state.lifetimeCompletedJobIDs.count == GameCatalog.jobs.count)
        #expect(model.state.lifetimeWorkOrdersCompleted == 2)
        for job in GameCatalog.jobs {
            let trophy = try #require(WorkshopTrophyCatalog.plaques.first { $0.id == job.id })
            #expect(WorkshopTrophyCatalog.isUnlocked(trophy, state: model.state))
        }
        let plaque = try #require(WorkshopTrophyCatalog.plaques.first { $0.id == "workorders-renovations" })
        #expect(WorkshopTrophyCatalog.isUnlocked(plaque, state: model.state))
    }

    @Test func completingJobsRecordsLifetimeTrophyIDs() {
        let model = GameModel(state: .fresh())
        let first = GameCatalog.jobs[0]
        _ = model.applyNails(first.nailsRequired)
        #expect(model.state.lifetimeCompletedJobIDs.contains(first.id))
        #expect(model.state.currentJobIndex == 1)
    }

    // MARK: - Earnable Cosmetics

    @Test func nailFinishUnlocksFromGameplayMilestones() {
        var state = GameState.fresh()
        let brass = EarnableCosmeticCatalog.nailFinishes.first { $0.id == "nail.brass" }!
        #expect(!EarnableCosmeticCatalog.isUnlocked(brass, state: state))
        state.lifetimeCompletedJobIDs = ["picture"]
        #expect(EarnableCosmeticCatalog.isUnlocked(brass, state: state))

        let copper = EarnableCosmeticCatalog.nailFinishes.first { $0.id == "nail.copper" }!
        #expect(EarnableCosmeticCatalog.unlockProgressText(for: copper, state: state)
            .contains("0/5"))
        state.lifetimeGoldenNailsCaught = 2
        #expect(EarnableCosmeticCatalog.unlockProgressText(for: copper, state: state)
            .contains("2/5"))
        state.lifetimeGoldenNailsCaught = 5
        #expect(EarnableCosmeticCatalog.isUnlocked(copper, state: state))
    }

    @Test func boardStainNaturalKeepsChapterWoodUntilCustomEquipped() {
        var state = GameState.fresh()
        state.currentJobIndex = 4 // closet → oak pair
        let model = GameModel(state: state)
        #expect(model.displayWoodSpecies == model.currentWoodSpecies)

        state.lifetimeCompletedJobIDs = ["birdhouse"]
        state.unlockedCosmeticIDs.append("stain.honeyOak")
        state.equippedBoardStainID = "stain.honeyOak"
        let stained = GameModel(state: state)
        #expect(stained.displayWoodSpecies == .oak)
    }

    @Test func cosmeticsAndGoldenCountSurviveRenovation() {
        var state = GameState.fresh()
        state.runNailsHammered = GameCatalog.runNails(forBlueprints: 1)
        state.lifetimeGoldenNailsCaught = 7
        state.unlockedCosmeticIDs = [
            EarnableCosmeticCatalog.defaultNailFinishID,
            EarnableCosmeticCatalog.defaultBoardStainID,
            "nail.copper"
        ]
        state.equippedNailFinishID = "nail.copper"
        let model = GameModel(state: state)
        #expect(model.performBlueprintRenovation().success)
        #expect(model.state.lifetimeGoldenNailsCaught == 7)
        #expect(model.state.equippedNailFinishID == "nail.copper")
        #expect(model.state.unlockedCosmeticIDs.contains("nail.copper"))
    }

    // MARK: - iCloud merge

    @Test func iCloudMergePreservesLifetimeProgressAndPurchasedBucks() {
        var local = GameState.fresh()
        local.totalNailsHammered = 50_000
        local.purchasedBuilderBucks = 500
        local.builderBucks = 600
        local.lifetimeCompletedJobIDs = ["picture", "fence"]
        local.unlockedCosmeticIDs = [
            EarnableCosmeticCatalog.defaultNailFinishID,
            EarnableCosmeticCatalog.defaultBoardStainID,
            "nail.brass"
        ]
        local.totalBlueprintsEarned = 2
        local.blueprints = 1

        var remote = GameState.fresh()
        remote.totalNailsHammered = 40_000
        remote.purchasedBuilderBucks = 1_500
        remote.builderBucks = 1_500
        remote.lifetimeCompletedJobIDs = ["birdhouse"]
        remote.unlockedCosmeticIDs = [
            EarnableCosmeticCatalog.defaultNailFinishID,
            EarnableCosmeticCatalog.defaultBoardStainID,
            "stain.honeyOak"
        ]
        remote.totalBlueprintsEarned = 5
        remote.blueprints = 3
        remote.lifetimeGoldenNailsCaught = 9

        let merged = GamePersistence.mergeSaves(local: local, remote: remote)
        #expect(merged.totalNailsHammered == 50_000)
        #expect(merged.purchasedBuilderBucks == 1_500)
        #expect(merged.builderBucks >= 1_500)
        #expect(merged.totalBlueprintsEarned == 5)
        #expect(merged.blueprints == 3)
        #expect(Set(merged.lifetimeCompletedJobIDs) == Set(["picture", "fence", "birdhouse"]))
        #expect(merged.unlockedCosmeticIDs.contains("nail.brass"))
        #expect(merged.unlockedCosmeticIDs.contains("stain.honeyOak"))
        #expect(merged.lifetimeGoldenNailsCaught == 9)
    }

    @Test func iCloudSyncRoundTripsThroughMockStore() throws {
        let mock = MockiCloudKeyValueStore()
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("HammerNailiCloud-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }

        try GamePersistence.withIsolatedTestStores(directory: dir, iCloudStore: mock) {
            var state = GameState.fresh()
            state.totalNailsHammered = 1234
            state.lifetimeCompletedJobIDs = ["picture"]
            GamePersistence.save(state)

            #expect(mock.data(forKey: "hammer_nail_save_v1") != nil)

            var other = GameState.fresh()
            other.totalNailsHammered = 9999
            other.purchasedBuilderBucks = 500
            other.builderBucks = 500
            let outcome = GamePersistence.syncWithiCloud(local: other)
            guard case .merged(let merged) = outcome else {
                // If mock already held the weaker save and other is stronger, may download/merge.
                if case .downloaded(let downloaded) = outcome {
                    #expect(downloaded.totalNailsHammered >= 1234)
                    return
                }
                Issue.record("Expected merge, got \(outcome)")
                return
            }
            #expect(merged.totalNailsHammered == 9999)
            #expect(merged.lifetimeCompletedJobIDs.contains("picture"))
            #expect(merged.purchasedBuilderBucks == 500)
        }
    }

    // MARK: - Build Card

    @Test func buildCardRendersNonEmptyImage() {
        var state = GameState.fresh()
        state.totalNailsHammered = 2_500
        state.lifetimeCompletedJobIDs = ["picture"]
        state.totalBlueprintsEarned = 3
        let snapshot = BuildCardRenderer.snapshot(
            state: state,
            headColor: .darkGray,
            handleColor: .brown
        )
        let image = BuildCardRenderer.render(snapshot)
        #expect(image.size.width == BuildCardRenderer.cardSize.width)
        #expect(image.size.height == BuildCardRenderer.cardSize.height)
        #expect(image.cgImage != nil)
        #expect((image.cgImage?.width ?? 0) > 0)

        let item = BuildCardShareItem(image: image, caption: "Build Card test")
        let placeholder = item.activityViewControllerPlaceholderItem(UIActivityViewController(activityItems: [], applicationActivities: nil))
        #expect(placeholder is UIImage)
        #expect(item.activityViewController(
            UIActivityViewController(activityItems: [], applicationActivities: nil),
            subjectForActivityType: nil
        ) == "Build Card test")

        if #available(iOS 13.0, *) {
            let metadata = item.activityViewControllerLinkMetadata(
                UIActivityViewController(activityItems: [], applicationActivities: nil)
            )
            #expect(metadata?.title == "Hammer! Build Card")
        }
    }
}
