//
//  DemoScreenshotSeed.swift
//  Hammer + Nail
//
//  Seeds a flashy demo save when launched with -ASCScreenshots.
//  Uses an isolated Application Support directory so real player saves are untouched.
//

import Foundation

enum DemoScreenshotSeed {
    static let launchArgument = "-ASCScreenshots"
    /// Debug builds only: `-CelebrationBannerPreview=<kind>` pins one celebration on screen.
    static let celebrationBannerPreviewArgument = "-CelebrationBannerPreview"
    static let outputDirectoryEnv = "ASC_SCREENSHOT_OUTPUT"
    static let isolatedDirectoryName = "HammerNailASCScreenshots"

    static var isEnabled: Bool {
        ProcessInfo.processInfo.arguments.contains(launchArgument)
            || celebrationBannerPreviewKind != nil
    }

    /// When set, the game uses the isolated demo save and pins one celebration.
    static let celebrationBannerPreviewKind: String? = {
        #if DEBUG
        let prefix = "\(celebrationBannerPreviewArgument)="
        guard let arg = ProcessInfo.processInfo.arguments.first(where: { $0.hasPrefix(prefix) }) else { return nil }
        let kind = String(arg.dropFirst(prefix.count)).lowercased()
        return kind.isEmpty ? nil : kind
        #else
        return nil
        #endif
    }()

    /// Debug builds only: plays the demo save for real, with timers, saving, and a moving 3D board.
    /// Screenshots freeze all of that, so `LiveBoardUITests` uses this to catch crashes and hangs.
    static let liveBoardArgument = "-LiveBoard"
    static let isLiveBoard: Bool = {
        #if DEBUG
        return ProcessInfo.processInfo.arguments.contains(liveBoardArgument)
        #else
        return false
        #endif
    }()

    /// Debug builds only: holds the first 3D frame back, the way a phone does right after an update.
    static let slowFirstFrameArgument = "-SlowFirstFrame"
    static let hasSlowFirstFrame: Bool = {
        #if DEBUG
        return ProcessInfo.processInfo.arguments.contains(slowFirstFrameArgument)
        #else
        return false
        #endif
    }()

    /// The player's own save is out of reach.
    static var usesDemoSave: Bool { isEnabled || isLiveBoard }

    /// The demo save with every helper hired, left alone for two minutes.
    static func makeLiveState(now: Date = Date()) -> GameState {
        var state = makeState(now: now)
        for helper in GameCatalog.helpers { state.helperCounts[helper.id] = 30 }
        state.lastSaveDate = now.addingTimeInterval(-120)
        return state
    }

    /// Isolated save directory under Application Support — never the production folder.
    static var isolatedDirectory: URL {
        let folder = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        let dir = folder.appendingPathComponent(isolatedDirectoryName, isDirectory: true)
        if !FileManager.default.fileExists(atPath: dir.path) {
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        return dir
    }

    /// A mid/late-game looking save for App Store screenshots. Does not change live economy constants.
    static func makeState(now: Date = Date()) -> GameState {
        var helpers = Dictionary(uniqueKeysWithValues: GameCatalog.helpers.map { ($0.id, 0) })
        helpers["apprentice"] = 42
        helpers["nailgun"] = 35
        helpers["framing"] = 26
        helpers["pneumatic"] = 18
        helpers["crane"] = 11
        helpers["sawmill"] = 4

        let jobIDs = GameCatalog.jobs.map(\.id)
        let achievements = AchievementID.allCases.map(\.rawValue)

        var state = GameState(
            schemaVersion: GameState.currentSchemaVersion,
            totalNailsHammered: 412_000_000,
            runNailsHammered: 262_000_000,
            builderBucks: 1_850_000,
            purchasedBuilderBucks: 10_000,
            currentJobIndex: GameCatalog.jobs.count, // past Mountain Cabin → Work Orders, second house done
            currentJobProgress: 63_000_000,
            handleTier: 5,
            helperCounts: helpers,
            lastSaveDate: now,
            hasProHammer: true,
            creditedTransactionIDs: [],
            housesBuilt: 1,
            lifetimeCompletedJobIDs: jobIDs,
            lifetimeWorkOrdersCompleted: 4,
            lifetimeGoldenNailsCaught: 18,
            unlockedCosmeticIDs: EarnableCosmeticCatalog.all.map(\.id),
            equippedNailFinishID: EarnableCosmeticCatalog.defaultNailFinishID,
            equippedBoardStainID: EarnableCosmeticCatalog.defaultBoardStainID,
            unlockedAchievementIDs: achievements
        )
        state.ownedUpgradeIDs = [
            "apprentice.1", "apprentice.2", "nailgun.1", "nailgun.2", "framing.1", "framing.2", "pneumatic.1",
            "pneumatic.2", "crane.1", "sawmill.1", "swing.1", "swing.2", "all.1", "all.2", "pride.1", "golden.1",
        ]
        state.lifetimeTaps = 8_400
        state.lifetimeHandNails = 19_600_000
        state.gameStartedAt = now.addingTimeInterval(-12 * 86_400)
        state.runStartedAt = now.addingTimeInterval(-3_100)
        return state
    }
}
