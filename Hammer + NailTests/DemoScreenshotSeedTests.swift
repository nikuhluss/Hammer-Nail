import Foundation
import Testing
@testable import HammerAndNail

struct DemoScreenshotSeedTests {
    @Test func launchArgumentConstantIsStable() {
        #expect(DemoScreenshotSeed.launchArgument == "-ASCScreenshots")
    }

    @Test func demoStateLooksMidGameAndKeepsCurrencySemantics() {
        let state = GameState.migrated(from: DemoScreenshotSeed.makeState())
        #expect(state.totalNailsHammered > 1_000_000)
        #expect(state.builderBucks > 0)
        #expect(state.hasProHammer)
        #expect(state.currentJobIndex >= GameCatalog.jobs.count)
        #expect(state.blueprints > 0)
        #expect(state.totalCrewOwned >= 10)
        // Renovation confirm + RENOVATED! screenshot scenes require a renovable demo board.
        let model = GameModel(state: state)
        #expect(model.canRenovate)
        #expect(model.renovationPreview != nil)
        // Isolated directory name must not collide with production saves.
        #expect(DemoScreenshotSeed.isolatedDirectoryName == "HammerNailASCScreenshots")
        #expect(DemoScreenshotSeed.isolatedDirectoryName != "HammerNail")
    }
}
