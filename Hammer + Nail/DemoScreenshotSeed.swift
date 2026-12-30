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
        helpers["apprentice"] = 12
        helpers["nailgun"] = 8
        helpers["framing"] = 5
        helpers["pneumatic"] = 2
        helpers["crane"] = 1

        var perkRanks: [String: Int] = [:]
        for perk in Phase3Catalog.blueprintPerks {
            perkRanks[perk.id.rawValue] = min(2, perk.maxRank)
        }

        let jobIDs = GameCatalog.jobs.map(\.id)
        let achievements = AchievementID.allCases.map(\.rawValue)

        var state = GameState(
            schemaVersion: GameState.currentSchemaVersion,
            totalNailsHammered: 62_000_000,
            runNailsHammered: 60_800_000,
            builderBucks: 185_000,
            purchasedBuilderBucks: 10_000,
            currentJobIndex: GameCatalog.jobs.count, // past Mountain Cabin → Work Orders / Renovation ready
            currentJobProgress: 6_300_000,
            handleTier: 5,
            helperCounts: helpers,
            lastSaveDate: now,
            hasProHammer: true,
            creditedTransactionIDs: [],
            blueprints: 8,
            totalBlueprintsEarned: 14,
            renovationCount: 1,
            blueprintPerkRanks: perkRanks,
            unlockedSynergies: Phase3Catalog.crewSynergies.map(\.id.rawValue),
            dailyCheckInDayKey: nil,
            dailyCheckInStreak: 3,
            dailyCheckInLastClaimDate: nil,
            lifetimeCompletedJobIDs: jobIDs,
            lifetimeWorkOrdersCompleted: 4,
            lifetimeGoldenNailsCaught: 18,
            unlockedCosmeticIDs: EarnableCosmeticCatalog.all.map(\.id),
            equippedNailFinishID: EarnableCosmeticCatalog.defaultNailFinishID,
            equippedBoardStainID: EarnableCosmeticCatalog.defaultBoardStainID,
            unlockedAchievementIDs: achievements
        )
        state.ownedUpgradeIDs = [
            "apprentice.1", "nailgun.1", "framing.1", "swing.1", "swing.2", "all.1", "pride.1", "golden.1",
        ]
        state.unlockedSkillNodeIDs = [
            SkillNodeID.powerSwings, .shopDog, .fetch, .freshPaint, .bulkSupplier, .keptTool, .seasonCalendar,
        ].map(\.rawValue)
        state.keptUpgradeIDs = ["swing.2"]
        state.powerCharges = 42
        state.dogLevel = 2
        state.dogTrick = .sniff
        state.activeSeason = .summer
        state.lifetimeTaps = 8_400
        state.lifetimeHandNails = 9_600_000
        state.gameStartedAt = now.addingTimeInterval(-12 * 86_400)
        state.runStartedAt = now.addingTimeInterval(-3_100)
        return state
    }
}
