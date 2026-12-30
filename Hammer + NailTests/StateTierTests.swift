import Foundation
import Testing
@testable import HammerAndNail

struct StateTierTests {
    /// A save where every field differs from a fresh one.
    private func busyState() -> GameState {
        let old = Date(timeIntervalSinceReferenceDate: 500_000)
        var state = DemoScreenshotSeed.makeState(now: old)
        state.creditedTransactionIDs = ["tx-1"]
        state.dailyCheckInDayKey = "2016-11-06"
        state.dailyCheckInLastClaimDate = old
        state.equippedNailFinishID = "nail.brass"
        state.equippedBoardStainID = "stain.honeyOak"
        state.lastFetchDate = old
        state.nightShiftOn = true
        state.powerSwingsOn = true
        state.saveEpoch = 3
        return GameState.migrated(from: state)
    }

    private func fields(_ state: GameState) throws -> [String: NSObject] {
        let data = try JSONEncoder().encode(state)
        return try #require(JSONSerialization.jsonObject(with: data) as? [String: NSObject])
    }

    @Test func busyFixtureTouchesEveryField() throws {
        let busy = try fields(busyState())
        let fresh = try fields(.fresh(now: Date(timeIntervalSinceReferenceDate: 0)))
        for key in GameState.CodingKeys.allCases where key != .schemaVersion {
            #expect(busy[key.rawValue] != fresh[key.rawValue], "\(key.rawValue) is still at its default")
        }
    }

    @Test func softResetClearsTheRunAndNothingElse() throws {
        let now = Date(timeIntervalSinceReferenceDate: 900_000)
        let before = busyState()
        var after = before
        after.beginNewRun(now: now)
        let old = try fields(before)
        let new = try fields(after)
        let fresh = try fields(.fresh(now: now))

        for key in GameState.CodingKeys.allCases {
            let name = key.rawValue
            switch (GameState.tier(of: key), key) {
            case (.run, .builderBucks):
                #expect(after.builderBucks == before.purchasedBuilderBucks)
            case (.run, .ownedUpgradeIDs):
                #expect(after.ownedUpgradeIDs == before.keptUpgradeIDs)
            case (.run, _):
                #expect(new[name] == fresh[name], "\(name) should reset")
            default:
                #expect(new[name] == old[name], "\(name) should be kept")
            }
        }
    }

    @Test func renovationOnlyAddsBlueprintsToPermanentState() throws {
        let model = GameModel(state: busyState())
        let old = try fields(model.state)
        #expect(model.performBlueprintRenovation().success)
        let new = try fields(model.state)
        let expectedToChange: Set<GameState.CodingKeys> = [.blueprints, .totalBlueprintsEarned, .renovationCount]
        for key in GameState.CodingKeys.allCases where GameState.tier(of: key) != .run {
            #expect((new[key.rawValue] != old[key.rawValue]) == expectedToChange.contains(key), "\(key.rawValue)")
        }
    }

    @Test func renovationNeverTouchesScreenPreferences() throws {
        let defaults = try #require(UserDefaults(suiteName: "tier-\(UUID().uuidString)"))
        PlayerFeedbackPreferences.withIsolatedTestStores(defaults: defaults) {
            PlayerFeedbackPreferences.quickButtons = [.dog]
            PlayerFeedbackPreferences.wallColor = .meadow
            PlayerFeedbackPreferences.storeQuantity = .hundred
            PlayerFeedbackPreferences.isSellingInStore = true
            GameModel(state: busyState()).performBlueprintRenovation()
            #expect(PlayerFeedbackPreferences.quickButtons == [.dog])
            #expect(PlayerFeedbackPreferences.wallColor == .meadow)
            #expect(PlayerFeedbackPreferences.storeQuantity == .hundred)
            #expect(PlayerFeedbackPreferences.isSellingInStore)
        }
    }

    @Test func wipeKeepsOnlyRealPurchases() {
        let now = Date(timeIntervalSinceReferenceDate: 900_000)
        let before = busyState()
        let after = before.wiped(now: now)
        var expected = GameState.fresh(now: now)
        expected.hasProHammer = true
        expected.purchasedBuilderBucks = before.purchasedBuilderBucks
        expected.builderBucks = before.purchasedBuilderBucks
        expected.creditedTransactionIDs = ["tx-1"]
        expected.saveEpoch = after.saveEpoch
        #expect(after == expected)
        #expect(after.saveEpoch > before.saveEpoch)
    }

    @Test func v5SavesLoadWithSafeDefaults() throws {
        var old = try fields(DemoScreenshotSeed.makeState())
        for key in GameState.CodingKeys.allCases {
            switch key {
            case .ownedUpgradeIDs, .activeSeason, .dogLevel, .dogTrick, .nightShiftOn, .powerSwingsOn, .powerCharges,
                 .runStartedAt, .unlockedSkillNodeIDs, .keptUpgradeIDs, .gameStartedAt, .lifetimeTaps,
                 .lifetimeHandNails, .lastFetchDate, .saveEpoch:
                old[key.rawValue] = nil
            default: break
            }
        }
        old["schemaVersion"] = 5 as NSNumber
        let data = try JSONSerialization.data(withJSONObject: old)
        let state = GameState.migrated(from: try JSONDecoder().decode(GameState.self, from: data))
        #expect(state.schemaVersion == GameState.currentSchemaVersion)
        #expect(state.totalNailsHammered == 62_000_000)
        #expect(state.ownedUpgradeIDs.isEmpty)
        #expect(state.gameStartedAt == state.lastSaveDate)
        // Players who already renovated find the tree open, with the perks they bought.
        #expect(SkillTreeCatalog.isOwned(.legacy, in: state))
        #expect(SkillTreeCatalog.isOwned(.crewDiscount, in: state))
    }

    // MARK: - Export / import

    @Test func exportedCodeRoundTrips() throws {
        let state = busyState()
        let code = try GamePersistence.exportCode(for: state)
        #expect(try GamePersistence.importState(from: code) == state)
        // Mail and chat apps wrap long lines.
        let wrapped = code.enumerated().map { $0.offset % 60 == 59 ? "\($0.element)\n" : "\($0.element)" }.joined()
        #expect(try GamePersistence.importState(from: "  \(wrapped)\n") == state)
    }

    @Test func badCodesAreRejectedWithAReason() throws {
        let code = try GamePersistence.exportCode(for: busyState())
        #expect(throws: GamePersistence.ImportError.notASave) { try GamePersistence.importState(from: "hello") }
        #expect(throws: GamePersistence.ImportError.notASave) { try GamePersistence.importState(from: "") }
        #expect(throws: GamePersistence.ImportError.damaged) {
            try GamePersistence.importState(from: String(code.dropLast(40)))
        }

        let payload = try #require(Data(base64Encoded: String(code.dropFirst(8))))
        var envelope = try #require(JSONSerialization.jsonObject(with: payload) as? [String: Any])
        envelope["checksum"] = "0"
        let tampered = "HAMMER1." + (try JSONSerialization.data(withJSONObject: envelope)).base64EncodedString()
        #expect(throws: GamePersistence.ImportError.damaged) { try GamePersistence.importState(from: tampered) }
        envelope["schemaVersion"] = GameState.currentSchemaVersion + 1
        let newer = "HAMMER1." + (try JSONSerialization.data(withJSONObject: envelope)).base64EncodedString()
        #expect(throws: GamePersistence.ImportError.tooNew) { try GamePersistence.importState(from: newer) }
    }

    @Test func importingCannotGrantOrLosePurchases() {
        var current = GameState.fresh()
        current.builderBucks = 500
        current.purchasedBuilderBucks = 500
        current.creditedTransactionIDs = ["mine"]
        var incoming = busyState() // has Pro and tx-1
        incoming.purchasedBuilderBucks = 0
        let result = incoming.imported(over: current)
        #expect(!result.hasProHammer)
        #expect(result.purchasedBuilderBucks == 500)
        #expect(Set(result.creditedTransactionIDs) == ["mine", "tx-1"])
        #expect(result.totalNailsHammered == incoming.totalNailsHammered)
        #expect(result.saveEpoch > max(current.saveEpoch, incoming.saveEpoch))
    }

    // MARK: - Save slots

    private func isolated(_ body: (MockiCloudKeyValueStore) throws -> Void) rethrows {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("slots-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: directory) }
        let cloud = MockiCloudKeyValueStore()
        try GamePersistence.withIsolatedTestStores(directory: directory, iCloudStore: cloud) { try body(cloud) }
    }

    @Test func liveAndTestSlotsStayApart() {
        isolated { cloud in
            var live = GameState.fresh()
            live.totalNailsHammered = 100
            GamePersistence.save(live)
            let pushed = cloud.data(forKey: "hammer_nail_save_v1")
            #expect(pushed != nil)

            GamePersistence.channel = .test
            #expect(GamePersistence.load() == nil)
            var test = GameState.fresh()
            test.totalNailsHammered = 999_999
            GamePersistence.save(test)
            #expect(GamePersistence.syncWithiCloud(local: test) == .localOnly)
            #expect(cloud.data(forKey: "hammer_nail_save_v1") == pushed)

            GamePersistence.channel = .live
            #expect(GamePersistence.load()?.totalNailsHammered == 100)
        }
        #expect(true)
    }

    @Test func cratesBoughtInTheTestSlotReachTheLiveSave() {
        isolated { _ in
            GamePersistence.save(.fresh())
            GamePersistence.channel = .test
            #expect(GamePersistence.creditLiveSave(builderBucks: 500, transactionID: "crate"))
            #expect(!GamePersistence.creditLiveSave(builderBucks: 500, transactionID: "crate"))
            #expect(GamePersistence.load(channel: .live)?.purchasedBuilderBucks == 500)
            #expect(GamePersistence.load() == nil)
        }
    }

    @Test func anOldCloudCopyCannotUndoAWipe() {
        let old = busyState()
        let wiped = old.wiped()
        for merged in [
            GamePersistence.mergeSaves(local: wiped, remote: old),
            GamePersistence.mergeSaves(local: old, remote: wiped),
        ] {
            #expect(merged.totalNailsHammered == 0)
            #expect(merged.totalBlueprintsEarned == 0)
            #expect(merged.hasProHammer)
            #expect(merged.purchasedBuilderBucks == old.purchasedBuilderBucks)
        }
    }

    @Test func mergeKeepsTreeNodesFromBothDevices() {
        var phone = busyState()
        var pad = busyState()
        phone.unlockedSkillNodeIDs = [SkillNodeID.shopDog.rawValue]
        pad.unlockedSkillNodeIDs = [SkillNodeID.powerSwings.rawValue]
        let merged = GamePersistence.mergeSaves(local: phone, remote: pad)
        #expect(Set(merged.unlockedSkillNodeIDs) == [SkillNodeID.shopDog.rawValue, SkillNodeID.powerSwings.rawValue])
    }
}
