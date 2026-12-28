import Foundation
import SceneKit
import Testing
@testable import HammerAndNail

/// Serialized so `PlayerFeedbackPreferences` static overrides never race Phase1FeelTests.
@Suite(.serialized)
struct HammerSideTests {

    // MARK: - Defaults & persistence

    @Test func hammerSideDefaultsToRightAndPersists() throws {
        let suite = "HammerSideTests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        let mockCloud = MockiCloudKeyValueStore()
        defer {
            PlayerFeedbackPreferences.defaultsOverride = nil
            PlayerFeedbackPreferences.iCloudStoreOverride = nil
            defaults.removePersistentDomain(forName: suite)
        }
        PlayerFeedbackPreferences.defaultsOverride = defaults
        PlayerFeedbackPreferences.iCloudStoreOverride = mockCloud
        PlayerFeedbackPreferences.resetToDefaults()

        #expect(PlayerFeedbackPreferences.hammerSide == .right)
        #expect(HammerSide.default == .right)

        PlayerFeedbackPreferences.hammerSide = .left
        #expect(PlayerFeedbackPreferences.hammerSide == .left)
        #expect(defaults.string(forKey: "jobsite.hammerSide") == "left")
        #expect(mockCloud.object(forKey: "jobsite.hammerSide") as? String == "left")

        PlayerFeedbackPreferences.hammerSide = .right
        #expect(PlayerFeedbackPreferences.hammerSide == .right)
        #expect(defaults.string(forKey: "jobsite.hammerSide") == "right")
    }

    @Test func hammerSideSeedsFromiCloudWhenLocalUnset() throws {
        let suite = "HammerSideiCloudSeed-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        let mockCloud = MockiCloudKeyValueStore()
        mockCloud.set("left", forKey: "jobsite.hammerSide")
        defer {
            PlayerFeedbackPreferences.defaultsOverride = nil
            PlayerFeedbackPreferences.iCloudStoreOverride = nil
            defaults.removePersistentDomain(forName: suite)
        }
        PlayerFeedbackPreferences.defaultsOverride = defaults
        PlayerFeedbackPreferences.iCloudStoreOverride = mockCloud
        // Local key intentionally absent — iCloud should seed Left.
        defaults.removeObject(forKey: "jobsite.hammerSide")

        #expect(PlayerFeedbackPreferences.hammerSide == .left)
        // Cached locally after seed.
        #expect(defaults.string(forKey: "jobsite.hammerSide") == "left")
    }

    @Test func hammerSideDidChangePostsNotification() throws {
        let suite = "HammerSideNotify-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer {
            PlayerFeedbackPreferences.defaultsOverride = nil
            PlayerFeedbackPreferences.iCloudStoreOverride = nil
            defaults.removePersistentDomain(forName: suite)
        }
        PlayerFeedbackPreferences.defaultsOverride = defaults
        PlayerFeedbackPreferences.iCloudStoreOverride = MockiCloudKeyValueStore()
        PlayerFeedbackPreferences.resetToDefaults()
        PlayerFeedbackPreferences.hammerSide = .right

        var received: HammerSide?
        let token = NotificationCenter.default.addObserver(
            forName: .hammerSideDidChange,
            object: nil,
            queue: nil
        ) { note in
            received = note.object as? HammerSide
        }
        defer { NotificationCenter.default.removeObserver(token) }

        PlayerFeedbackPreferences.hammerSide = .left
        #expect(received == .left)

        received = nil
        PlayerFeedbackPreferences.hammerSide = .left
        #expect(received == nil) // no-op when unchanged
    }

    // MARK: - Pure layout helpers

    @Test func rightHandedLayoutMatchesHistoricalConstants() {
        let side = HammerSide.right
        let root = HammerSideLayout.rootPosition(side: side)
        let pivot = HammerSideLayout.pivotLocalPosition(side: side)
        let rest = HammerSideLayout.restEuler(side: side)

        #expect(root.x == 0.1)
        #expect(root.y == 0.2)
        #expect(root.z == 0)
        #expect(pivot.x == 1.5)
        #expect(pivot.y == 0)
        #expect(abs(HammerSideLayout.restEulerZ(side: side) - Float.pi / 12) < 0.0001)
        #expect(abs(HammerSideLayout.swingEulerZ(side: side) - Float.pi / 2.5) < 0.0001)
        #expect(abs(rest.z - Float.pi / 12) < 0.0001)
    }

    @Test func leftHandedLayoutMirrorsXAndTilt() {
        let rightRoot = HammerSideLayout.rootPosition(side: .right)
        let leftRoot = HammerSideLayout.rootPosition(side: .left)
        #expect(leftRoot.x == -rightRoot.x)
        #expect(leftRoot.y == rightRoot.y)

        let rightPivot = HammerSideLayout.pivotLocalPosition(side: .right)
        let leftPivot = HammerSideLayout.pivotLocalPosition(side: .left)
        #expect(leftPivot.x == -rightPivot.x)

        #expect(HammerSideLayout.restEulerZ(side: .left) == -HammerSideLayout.restEulerZ(side: .right))
        #expect(HammerSideLayout.swingEulerZ(side: .left) == -HammerSideLayout.swingEulerZ(side: .right))
        // Swing stays farther from zero than rest on both sides (arc toward the nail).
        #expect(abs(HammerSideLayout.swingEulerZ(side: .left)) > abs(HammerSideLayout.restEulerZ(side: .left)))
        #expect(abs(HammerSideLayout.swingEulerZ(side: .right)) > abs(HammerSideLayout.restEulerZ(side: .right)))
    }

    @Test func lateralSignIsPlusOneRightMinusOneLeft() {
        #expect(HammerSide.right.lateralSign == 1)
        #expect(HammerSide.left.lateralSign == -1)
    }

    @Test func displayNamesAreStableForSettingsUI() {
        #expect(HammerSide.right.displayName == "Right")
        #expect(HammerSide.left.displayName == "Left")
        #expect(HammerSide.right.accessibilityName == "Right-Handed")
        #expect(HammerSide.left.accessibilityName == "Left-Handed")
        #expect(HammerSide.allCases.count == 2)
    }
}
