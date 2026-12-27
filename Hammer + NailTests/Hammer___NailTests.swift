import Testing
@testable import HammerAndNail

struct Hammer___NailTests {
    @Test func catalogHasExpectedContent() {
        #expect(GameCatalog.jobs.count == 13) // 9 v1 chapters + 4 Phase 2 chapters
        #expect(GameCatalog.handles.count == 7) // basic + 6 journeyman
        #expect(GameCatalog.helpers.count == 5)
        #expect(GameCatalog.crateBuilderBucks[ProductIDs.crateSmall] == 500)
        #expect(GameCatalog.jobs.first?.builderBucksReward == 25)
        #expect(GameCatalog.jobs[8].id == "shed")
        #expect(GameCatalog.jobs.last?.id == "cabin")
    }
}
