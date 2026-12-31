import Foundation
import Testing
@testable import HammerAndNail

/// The iCloud copy may be the only one left, so nothing may write over it with less.
struct iCloudSafetyTests {
    private func withStores(_ body: (MockiCloudKeyValueStore) -> Void) {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let cloud = MockiCloudKeyValueStore()
        GamePersistence.withIsolatedTestStores(directory: folder, iCloudStore: cloud) { body(cloud) }
    }

    private var bigGame: GameState {
        var state = GameState.fresh(now: Date(timeIntervalSince1970: 0))
        state.housesBuilt = 3
        state.totalNailsHammered = 9_000_000_000
        return state
    }

    @Test func aReinstalledGameNeverWipesTheCloudSave() {
        withStores { _ in
            GamePersistence.pushToiCloud(bigGame)
            // First launch on a new phone: an empty game saves before it syncs.
            GamePersistence.save(.fresh())
            #expect(GamePersistence.iCloudIsAhead(of: .fresh()))
            _ = GamePersistence.syncWithiCloud(local: .fresh())
            #expect(GamePersistence.load()?.housesBuilt == 3)
            #expect(GamePersistence.load()?.totalNailsHammered == 9_000_000_000)
        }
    }

    @Test func ordinaryPlayAndAWipeStillReachTheCloud() {
        withStores { _ in
            var state = bigGame
            #expect(GamePersistence.pushToiCloud(state))
            state.totalNailsHammered += 1
            state.builderBucks = 0
            #expect(GamePersistence.pushToiCloud(state))
            #expect(!GamePersistence.iCloudIsAhead(of: state))
            let wiped = state.wiped()
            #expect(GamePersistence.pushToiCloud(wiped))
            #expect(GamePersistence.iCloudIsAhead(of: state))
        }
    }
}
