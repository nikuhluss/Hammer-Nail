import Testing
@testable import Hammer___Nail

struct Hammer___NailTests {
    @Test func catalogHasExpectedContent() {
        #expect(GameCatalog.jobs.count >= 8)
        #expect(GameCatalog.handles.count == 7) // basic + 6 journeyman
        #expect(GameCatalog.helpers.count >= 4)
        #expect(GameCatalog.crateBuilderBucks[ProductIDs.crateSmall] == 500)
    }
}
