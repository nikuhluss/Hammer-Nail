import Foundation
import Testing
@testable import HammerAndNail

/// Serialized + isolated temp directories so parallel suite runners cannot clobber saves.
@Suite(.serialized)
struct PersistenceTests {

    private func withIsolatedStore(_ body: () throws -> Void) rethrows {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("HammerNailTests-\(UUID().uuidString)", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        try GamePersistence.withIsolatedTestStores(directory: dir, body)
    }

    @Test func mockiCloudStoreSurvivesConcurrentWrites() {
        let mock = MockiCloudKeyValueStore()
        DispatchQueue.concurrentPerform(iterations: 200) { i in
            mock.set(Data([UInt8(i % 255)]), forKey: "k\(i % 8)")
            _ = mock.data(forKey: "k\(i % 8)")
            mock.set("v\(i)", forKey: "s\(i % 4)")
            _ = mock.object(forKey: "s\(i % 4)")
            mock.removeObject(forKey: "gone-\(i % 3)")
        }
        #expect(mock.data(forKey: "k0") != nil || mock.data(forKey: "k1") != nil)
    }

    @Test func gameStateRoundTripsThroughPersistence() throws {
        try withIsolatedStore {
            var state = GameState.fresh()
            state.builderBucks = 321
            state.totalNailsHammered = 999
            state.handleTier = 2
            state.helperCounts["framing"] = 3
            state.currentJobIndex = 2
            state.currentJobProgress = 40
            state.hasProHammer = true
            state.creditedTransactionIDs = ["tx-a", "tx-b"]

            GamePersistence.save(state)
            let loaded = try #require(GamePersistence.load())
            #expect(loaded.builderBucks == state.builderBucks)
            #expect(loaded.totalNailsHammered == state.totalNailsHammered)
            #expect(loaded.handleTier == state.handleTier)
            #expect(loaded.helperCounts["framing"] == 3)
            #expect(loaded.currentJobIndex == 2)
            #expect(loaded.currentJobProgress == 40)
            #expect(loaded.hasProHammer)
            #expect(loaded.creditedTransactionIDs == ["tx-a", "tx-b"])
            #expect(loaded.schemaVersion == GameState.currentSchemaVersion)
        }
    }

    @Test func loadDetailedReportsMissingWhenNoSaveExists() throws {
        try withIsolatedStore {
            #expect(GamePersistence.loadDetailed() == .missing)
            #expect(GamePersistence.load() == nil)
        }
    }

    @Test func saveAlsoWritesLastGoodBackup() throws {
        try withIsolatedStore {
            var state = GameState.fresh()
            state.builderBucks = 42
            GamePersistence.save(state)

            #expect(FileManager.default.fileExists(atPath: GamePersistence.saveURL.path))
            #expect(FileManager.default.fileExists(atPath: GamePersistence.backupURL.path))

            try FileManager.default.removeItem(at: GamePersistence.saveURL)
            let outcome = GamePersistence.loadDetailed()
            guard case .recoveredFromBackup(let recovered) = outcome else {
                Issue.record("Expected backup recovery, got \(outcome)")
                return
            }
            #expect(recovered.builderBucks == 42)
        }
    }

    @Test func corruptPrimaryFallsBackToBackupWithoutWipingProgress() throws {
        try withIsolatedStore {
            var state = GameState.fresh()
            state.totalNailsHammered = 7_777
            state.builderBucks = 888
            GamePersistence.save(state)

            try Data("not-json{{{".utf8).write(to: GamePersistence.saveURL, options: [.atomic])

            let outcome = GamePersistence.loadDetailed()
            guard case .recoveredFromBackup(let recovered) = outcome else {
                Issue.record("Expected backup recovery after corrupt primary, got \(outcome)")
                return
            }
            #expect(recovered.totalNailsHammered == 7_777)
            #expect(recovered.builderBucks == 888)
        }
    }

    @Test func completelyCorruptSavesDoNotCrashAndReportFailure() throws {
        try withIsolatedStore {
            try Data("%%%corrupt%%%".utf8).write(to: GamePersistence.saveURL, options: [.atomic])
            try Data("%%%also-corrupt%%%".utf8).write(to: GamePersistence.backupURL, options: [.atomic])

            // Capture both results before any other writer can recreate a valid save
            // after quarantine moves the corrupt files aside.
            let outcome = GamePersistence.loadDetailed()
            let loaded = GamePersistence.load()
            #expect(outcome == .failedCorrupt)
            #expect(loaded == nil)
        }
    }

    @Test func legacyPayloadWithoutSchemaVersionStillLoads() throws {
        try withIsolatedStore {
            // Mimics saves written before schemaVersion existed.
            let legacyJSON = """
            {
              "totalNailsHammered": 120,
              "builderBucks": 45,
              "currentJobIndex": 1,
              "currentJobProgress": 10,
              "handleTier": 1,
              "helperCounts": {"apprentice": 2},
              "lastSaveDate": 0,
              "hasProHammer": false,
              "creditedTransactionIDs": []
            }
            """
            try Data(legacyJSON.utf8).write(to: GamePersistence.saveURL, options: [.atomic])

            let loaded = try #require(GamePersistence.load())
            #expect(loaded.totalNailsHammered == 120)
            #expect(loaded.builderBucks == 45)
            #expect(loaded.currentJobIndex == 1)
            #expect(loaded.handleTier == 1)
            #expect(loaded.helperCounts["apprentice"] == 2)
            #expect(loaded.schemaVersion == GameState.currentSchemaVersion)
            for helper in GameCatalog.helpers {
                #expect(loaded.helperCounts[helper.id] != nil)
            }
        }
    }

    @Test func migrationClampsNegativeAndOutOfRangeValues() {
        var raw = GameState.fresh()
        raw.totalNailsHammered = -5
        raw.builderBucks = -20
        raw.handleTier = 99
        raw.helperCounts = ["apprentice": -3, "mystery": 9]
        raw.currentJobProgress = -1

        let migrated = GameState.migrated(from: raw)
        #expect(migrated.totalNailsHammered == 0)
        #expect(migrated.builderBucks == 0)
        #expect(migrated.handleTier == GameCatalog.handles.count - 1)
        #expect(migrated.helperCounts["apprentice"] == 0)
        #expect(migrated.helperCounts["mystery"] == nil)
        #expect(migrated.currentJobProgress == 0)
        #expect(migrated.schemaVersion == GameState.currentSchemaVersion)
    }

    @Test func futureUnknownKeysDoNotBreakDecode() throws {
        let json = """
        {
          "schemaVersion": 1,
          "totalNailsHammered": 50,
          "builderBucks": 10,
          "currentJobIndex": 0,
          "currentJobProgress": 5,
          "handleTier": 0,
          "helperCounts": {},
          "lastSaveDate": 100,
          "hasProHammer": false,
          "creditedTransactionIDs": [],
          "futureCosmeticSlot": "neon",
          "futureSeasonPass": true
        }
        """
        let data = Data(json.utf8)
        let decoded = try JSONDecoder().decode(GameState.self, from: data)
        let migrated = GameState.migrated(from: decoded)
        #expect(migrated.totalNailsHammered == 50)
        #expect(migrated.builderBucks == 10)
        #expect(migrated.schemaVersion == GameState.currentSchemaVersion)
        #expect(migrated.runNailsHammered == 1_000)
        #expect(migrated.blueprints == 0)
    }

    @Test func blueprintRenovationPersistsThroughSaveLoad() throws {
        try withIsolatedStore {
            var state = GameState.fresh()
            state.currentJobIndex = GameCatalog.jobs.count
            state.runNailsHammered = 1_000_000
            state.handleTier = 3
            state.hasProHammer = true
            state.builderBucks = 9_000
            state.lifetimeCompletedJobIDs = GameCatalog.jobs.map(\.id)
            let model = GameModel(state: state)
            #expect(model.creditBuilderBucks(500, transactionID: "crate"))
            #expect(model.performBlueprintRenovation().success)
            GamePersistence.save(model.state)

            let loaded = try #require(GamePersistence.load())
            #expect(loaded.blueprints == model.state.blueprints)
            #expect(loaded.renovationCount == 1)
            #expect(loaded.builderBucks == 500)
            #expect(loaded.purchasedBuilderBucks == 500)
            #expect(loaded.handleTier == 3)
            #expect(loaded.hasProHammer)
            #expect(loaded.currentJobIndex == 0)
            #expect(loaded.schemaVersion == GameState.currentSchemaVersion)
            #expect(loaded.totalBlueprintsEarned == model.state.totalBlueprintsEarned)
            #expect(loaded.blueprintPerkRanks.values.allSatisfy { $0 == 0 })
            #expect(loaded.unlockedSynergies.isEmpty)
            #expect(loaded.lifetimeCompletedJobIDs.contains("cabin"))
            #expect(loaded.lifetimeCompletedJobIDs.count == GameCatalog.jobs.count)
        }
    }

    @Test func v1SaveMigratesToV4WithoutLosingProgress() throws {
        try withIsolatedStore {
            let v1JSON = """
            {
              "schemaVersion": 1,
              "totalNailsHammered": 55000,
              "builderBucks": 12345,
              "currentJobIndex": 9,
              "currentJobProgress": 500,
              "handleTier": 4,
              "helperCounts": {"apprentice": 7, "nailgun": 2},
              "lastSaveDate": 100,
              "hasProHammer": true,
              "creditedTransactionIDs": ["tx-legacy"]
            }
            """
            try Data(v1JSON.utf8).write(to: GamePersistence.saveURL, options: [.atomic])

            let loaded = try #require(GamePersistence.load())
            #expect(loaded.schemaVersion == GameState.currentSchemaVersion)
            #expect(loaded.totalNailsHammered == 55000)
            #expect(loaded.runNailsHammered == 1_100_000)
            #expect(loaded.builderBucks == 12345)
            #expect(loaded.currentJobIndex == 9)
            #expect(loaded.currentJobProgress == 5_000)
            #expect(loaded.handleTier == 4)
            #expect(loaded.helperCounts["apprentice"] == 7)
            #expect(loaded.helperCounts["nailgun"] == 2)
            #expect(loaded.hasProHammer)
            #expect(loaded.creditedTransactionIDs == ["tx-legacy"])
            let largestCrate = try #require(GameCatalog.crateBuilderBucks.values.max())
            #expect(loaded.purchasedBuilderBucks == min(12345, largestCrate))
            #expect(loaded.blueprints == 0)
            #expect(loaded.totalBlueprintsEarned == 0)
            #expect(loaded.renovationCount == 0)
            #expect((loaded.blueprintPerkRanks[BlueprintPerkID.perfectStrike.rawValue] ?? 0) == 0)
            #expect(loaded.unlockedSynergies.isEmpty)
            #expect(loaded.dailyCheckInStreak == 0)
            #expect(loaded.lifetimeCompletedJobIDs.contains("picture"))
            #expect(loaded.lifetimeCompletedJobIDs.contains("shed"))
            #expect(loaded.equippedNailFinishID == EarnableCosmeticCatalog.defaultNailFinishID)
            for helper in GameCatalog.helpers {
                #expect(loaded.helperCounts[helper.id] != nil)
            }
        }
    }

    @Test func v2SaveMigratesToV4PreservingBlueprintsAndPurchasedBucks() throws {
        try withIsolatedStore {
            let v2JSON = """
            {
              "schemaVersion": 2,
              "totalNailsHammered": 900000,
              "runNailsHammered": 400000,
              "builderBucks": 800,
              "purchasedBuilderBucks": 350,
              "currentJobIndex": 13,
              "currentJobProgress": 10,
              "handleTier": 5,
              "helperCounts": {"apprentice": 12, "crane": 1},
              "lastSaveDate": 200,
              "hasProHammer": true,
              "creditedTransactionIDs": ["crate-a"],
              "blueprints": 7,
              "renovationCount": 2
            }
            """
            try Data(v2JSON.utf8).write(to: GamePersistence.saveURL, options: [.atomic])

            let loaded = try #require(GamePersistence.load())
            #expect(loaded.schemaVersion == GameState.currentSchemaVersion)
            #expect(loaded.blueprints == 7)
            #expect(loaded.totalBlueprintsEarned == 7)
            #expect(loaded.purchasedBuilderBucks == 350)
            #expect(loaded.builderBucks == 800)
            #expect(loaded.renovationCount == 2)
            #expect(loaded.handleTier == 5)
            #expect(loaded.hasProHammer)
            #expect(loaded.helperCounts["apprentice"] == 12)
            #expect(loaded.unlockedSynergies.isEmpty)
            #expect(loaded.dailyCheckInDayKey == nil)
            // Renovation history implies all main chapters on the Trophy Shelf.
            #expect(loaded.lifetimeCompletedJobIDs.count == GameCatalog.jobs.count)
            #expect(loaded.unlockedCosmeticIDs.contains("stain.ebonyChar"))
        }
    }

    @Test func v3SaveMigratesToV4PreservingPhase3Fields() throws {
        try withIsolatedStore {
            let v3JSON = """
            {
              "schemaVersion": 3,
              "totalNailsHammered": 120000,
              "runNailsHammered": 120000,
              "builderBucks": 900,
              "purchasedBuilderBucks": 100,
              "currentJobIndex": 4,
              "currentJobProgress": 20,
              "handleTier": 2,
              "helperCounts": {"apprentice": 3},
              "lastSaveDate": 300,
              "hasProHammer": false,
              "creditedTransactionIDs": [],
              "blueprints": 2,
              "totalBlueprintsEarned": 2,
              "renovationCount": 0,
              "blueprintPerkRanks": {"perfectStrike": 1},
              "unlockedSynergies": [],
              "dailyCheckInStreak": 2
            }
            """
            try Data(v3JSON.utf8).write(to: GamePersistence.saveURL, options: [.atomic])

            let loaded = try #require(GamePersistence.load())
            #expect(loaded.schemaVersion == GameState.currentSchemaVersion)
            #expect(loaded.blueprints == 2)
            #expect(loaded.totalBlueprintsEarned == 2)
            #expect((loaded.blueprintPerkRanks[BlueprintPerkID.perfectStrike.rawValue] ?? 0) == 1)
            #expect(loaded.dailyCheckInStreak == 2)
            #expect(loaded.lifetimeCompletedJobIDs.contains("picture"))
            #expect(loaded.lifetimeCompletedJobIDs.contains("closet") == false)
            #expect(loaded.lifetimeGoldenNailsCaught == 0)
        }
    }
}
