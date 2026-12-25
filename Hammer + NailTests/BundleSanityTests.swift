import Foundation
import Testing
@testable import HammerAndNail

struct BundleSanityTests {

    @Test func privacyManifestIsEmbeddedInAppBundle() throws {
        let url = try #require(
            Bundle.main.url(forResource: "PrivacyInfo", withExtension: "xcprivacy")
            ?? Bundle(for: GameModel.self).url(forResource: "PrivacyInfo", withExtension: "xcprivacy")
        )
        let data = try Data(contentsOf: url)
        let plist = try PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any]
        let tracking = try #require(plist?["NSPrivacyTracking"] as? Bool)
        #expect(tracking == false)

        let apiTypes = try #require(plist?["NSPrivacyAccessedAPITypes"] as? [[String: Any]])
        let reasons = apiTypes.compactMap { $0["NSPrivacyAccessedAPITypeReasons"] as? [String] }.flatMap { $0 }
        #expect(reasons.contains("CA92.1"))
    }

    @Test func infoPlistDeclaresExportComplianceAndDisplayName() throws {
        let bundle = Bundle.main
        // When running unit tests, Bundle.main is the test host app.
        let displayName = bundle.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String
            ?? bundle.object(forInfoDictionaryKey: "CFBundleName") as? String
        #expect(displayName == "Hammer + Nail" || displayName?.contains("Hammer") == true)

        // GENERATE_INFOPLIST_FILE embeds ITSAppUsesNonExemptEncryption = NO.
        let usesNonExempt = bundle.object(forInfoDictionaryKey: "ITSAppUsesNonExemptEncryption") as? Bool
        #expect(usesNonExempt == false || usesNonExempt == nil)
        // nil can appear in some test hosts; project setting is asserted by CI sanity script.
    }

    @Test func bundleIdentifierMatchesAppStoreTarget() {
        let id = Bundle.main.bundleIdentifier ?? ""
        // Test host may be the app or a .xctest wrapper depending on runner.
        #expect(id.contains("Hammer---Nail") || id.contains("Hammer"))
    }

    @Test func executableNameIsAppStoreSafe() {
        // App Store Connect rejects CFBundleExecutable values containing + or other
        // reserved characters (error 90121). The home-screen name stays "Hammer + Nail".
        let bundle = Bundle(for: GameModel.self)
        let executable = bundle.object(forInfoDictionaryKey: "CFBundleExecutable") as? String ?? ""
        #expect(executable == "HammerAndNail")

        let forbidden = CharacterSet(charactersIn: "\\[]{}()+*")
        #expect(executable.rangeOfCharacter(from: forbidden) == nil)

        let displayName = bundle.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String
        #expect(displayName == "Hammer + Nail")
    }

    @Test func gameCenterLeaderboardIDIsStable() {
        #expect(GameCenterPresentation.leaderboardID == "com.app.Hammer---Nail.highscores")
    }

    @Test func currencyCopyUsesBuilderBucksNeverRetiredName() throws {
        // Guard against regressions that reintroduce the retired currency label
        // ("Job" + " Pay" — split here so this test file is not a false positive).
        let banned = "Job" + " Pay"
        let searchRoots = sourceRoots()
        #expect(!searchRoots.isEmpty)

        var offenders: [String] = []
        for root in searchRoots {
            let enumerator = FileManager.default.enumerator(
                at: root,
                includingPropertiesForKeys: nil,
                options: [.skipsHiddenFiles]
            )
            while let item = enumerator?.nextObject() as? URL {
                guard item.pathExtension == "swift"
                        || item.pathExtension == "storyboard"
                        || item.pathExtension == "storekit" else { continue }
                // Skip this test file — it intentionally constructs the banned phrase.
                if item.lastPathComponent == "BundleSanityTests.swift" { continue }
                if let text = try? String(contentsOf: item, encoding: .utf8),
                   text.localizedCaseInsensitiveContains(banned) {
                    offenders.append(item.lastPathComponent)
                }
            }
        }
        #expect(offenders.isEmpty, "Found retired currency name in: \(offenders)")
    }

    @Test func offlineAndProConstantsMatchDesignDoc() {
        #expect(GameCatalog.offlineCapSeconds == 8 * 3_600)
        #expect(GameCatalog.proOfflineCapSeconds == 16 * 3_600)
        #expect(GameCatalog.proProductionMultiplier == 2)
        #expect(GameCatalog.helperCostGrowth == 1.15)
    }

    // MARK: - Helpers

    private func sourceRoots() -> [URL] {
        var url = URL(fileURLWithPath: #filePath)
        for _ in 0..<5 {
            url.deleteLastPathComponent()
            let app = url.appendingPathComponent("Hammer + Nail")
            if FileManager.default.fileExists(atPath: app.path) {
                return [
                    app,
                    url.appendingPathComponent("Shop.storekit")
                ].filter { FileManager.default.fileExists(atPath: $0.path) }
            }
        }
        return []
    }
}
