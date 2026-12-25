import Foundation
import Testing
@testable import HammerAndNail

struct ProductCatalogTests {

    @Test func productIDCatalogMatchesAppStoreRequirements() {
        let expected: Set<String> = [
            "pro1",
            "bb1", "bb2", "bb3", "bb4",
            "ht1", "ho1", "hp1", "hy1", "hdb1", "hw1", "hbs1", "hsg1"
        ]
        #expect(ProductIDs.expectedCatalogIDs == expected)
        #expect(Set(ProductIDs.allProductIDs) == expected)
        #expect(ProductIDs.allProductIDs.count == expected.count)
    }

    @Test func colorAndConsumablePartitionsAreDisjoint() {
        let colors = Set(ProductIDs.colorIDs)
        #expect(colors.isDisjoint(with: ProductIDs.consumableIDs))
        #expect(!ProductIDs.consumableIDs.contains(ProductIDs.proHammer))
        #expect(!colors.contains(ProductIDs.proHammer))
        #expect(colors.union(ProductIDs.consumableIDs).union([ProductIDs.proHammer]) == ProductIDs.expectedCatalogIDs)
    }

    @Test func storeKitConfigurationListsEveryProductID() throws {
        let url = try #require(storeKitConfigurationURL())
        let data = try Data(contentsOf: url)
        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        let products = try #require(json?["products"] as? [[String: Any]])
        let ids = Set(products.compactMap { $0["productID"] as? String })
        #expect(ids == ProductIDs.expectedCatalogIDs)
    }

    @Test func crateBuilderBucksCoverEveryConsumable() {
        #expect(Set(GameCatalog.crateBuilderBucks.keys) == ProductIDs.consumableIDs)
        #expect(GameCatalog.crateBuilderBucks[ProductIDs.crateSmall] == 500)
        #expect(GameCatalog.crateBuilderBucks[ProductIDs.crateMedium] == 1_500)
        #expect(GameCatalog.crateBuilderBucks[ProductIDs.crateLarge] == 4_000)
        #expect(GameCatalog.crateBuilderBucks[ProductIDs.crateMega] == 10_000)
    }

    @Test func shopColorMapCoversEveryColorProduct() {
        #expect(Set(shopColorMap.keys) == Set(ProductIDs.colorIDs))
        for id in ProductIDs.colorIDs {
            #expect(ProductIDs.isKnownProductID(id))
            #expect(shopColorMap[id] != nil)
        }
    }

    @Test func proAndConsumableUnlockStateTransitionsStayIsolated() {
        // Pro entitlement flips without touching Builder Bucks / crate credits.
        var state = GameState.fresh()
        state.builderBucks = 2_000
        state.creditedTransactionIDs = ["bb1-tx"]
        let model = GameModel(state: state)

        model.setProHammer(true)
        #expect(model.state.hasProHammer)
        #expect(model.state.builderBucks == 2_000)

        model.setProHammer(false)
        #expect(!model.state.hasProHammer)
        #expect(model.state.builderBucks == 2_000)
        #expect(model.hasCredited(transactionID: "bb1-tx"))

        // Re-credit of the same crate TX is rejected (StoreKit finish / dual notify path).
        #expect(!model.creditBuilderBucks(500, transactionID: "bb1-tx"))
        #expect(model.creditBuilderBucks(500, transactionID: "bb1-tx-2"))
        #expect(model.state.builderBucks == 2_500)
    }

    // MARK: - Helpers

    private func storeKitConfigurationURL() -> URL? {
        let fm = FileManager.default
        var url = URL(fileURLWithPath: #filePath)
        for _ in 0..<5 {
            url.deleteLastPathComponent()
            let candidate = url.appendingPathComponent("Shop.storekit/Configuration.storekit")
            if fm.fileExists(atPath: candidate.path) {
                return candidate
            }
        }
        return nil
    }
}
