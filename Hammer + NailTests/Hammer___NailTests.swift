import Testing
@testable import Hammer___Nail

struct Hammer___NailTests {
    @Test func catalogHasExpectedContent() {
        #expect(GameCatalog.jobs.count == 9)
        #expect(GameCatalog.handles.count == 7) // basic + 6 journeyman
        #expect(GameCatalog.helpers.count == 5)
        #expect(GameCatalog.crateBuilderBucks[ProductIDs.crateSmall] == 500)
        #expect(GameCatalog.jobs.first?.builderBucksReward == 25)
        #expect(GameCatalog.jobs.last?.id == "shed")
    }
}
