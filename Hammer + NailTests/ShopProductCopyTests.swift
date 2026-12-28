import Foundation
import Testing
@testable import HammerAndNail

struct ShopProductCopyTests {

    @Test func crateShopDescriptionsIncludeExactGrantAmounts() {
        let expected: [(String, Int, String)] = [
            (ProductIDs.crateSmall, 500, "+500 Builder Bucks added to your wallet"),
            (ProductIDs.crateMedium, 1_500, "+1,500 Builder Bucks added to your wallet"),
            (ProductIDs.crateLarge, 4_000, "+4,000 Builder Bucks added to your wallet"),
            (ProductIDs.crateMega, 10_000, "+10,000 Builder Bucks added to your wallet"),
        ]

        for (productID, amount, description) in expected {
            #expect(ShopProductCopy.builderBucksGrant(forProductID: productID) == amount)
            #expect(GameCatalog.crateBuilderBucks[productID] == amount)
            #expect(
                ShopProductCopy.shopDescription(forProductID: productID, storeKitFallback: "vague size")
                    == description
            )
            // Displayed payout must match the amount StoreManager would credit.
            #expect(description.contains(ShopProductCopy.formatExactCount(amount)))
            // Must not fall back to vague size-only StoreKit wording.
            #expect(!description.localizedCaseInsensitiveContains("small crate"))
            #expect(!description.localizedCaseInsensitiveContains("solid haul"))
            #expect(!description.localizedCaseInsensitiveContains("biggest"))
        }
    }

    @Test func everyConsumableHasNumericShopAndStoreKitCopy() throws {
        for productID in ProductIDs.consumableIDs {
            let grant = try #require(ShopProductCopy.builderBucksGrant(forProductID: productID))
            let shop = ShopProductCopy.shopDescription(forProductID: productID, storeKitFallback: "fallback")
            let storeKit = try #require(ShopProductCopy.storeKitLocalizationDescription(forProductID: productID))
            let exact = ShopProductCopy.formatExactCount(grant)

            #expect(shop == "+\(exact) Builder Bucks added to your wallet")
            #expect(storeKit.contains("+\(exact)"))
            #expect(storeKit.contains("Builder Bucks"))
            #expect(storeKit.count <= 55)
            #expect(shop != "fallback")
        }
    }

    @Test func proHammerShopDescriptionUsesExactMultiplierAndOfflineHours() throws {
        let mult = ShopProductCopy.formatMultiplier(GameCatalog.proProductionMultiplier)
        let proHours = ShopProductCopy.offlineCapHours(pro: true)
        let baseHours = ShopProductCopy.offlineCapHours(pro: false)

        #expect(mult == "2×")
        #expect(proHours == 16)
        #expect(baseHours == 8)

        let shop = ShopProductCopy.shopDescription(
            forProductID: ProductIDs.proHammer,
            storeKitFallback: "Doubles nails somehow"
        )
        #expect(shop.contains(mult))
        #expect(shop.contains("\(proHours) hr"))
        #expect(shop.contains("\(baseHours) hr"))
        #expect(shop == ShopProductCopy.proHammerShopDescription())
        #expect(!shop.contains("Doubles nails somehow"))

        let footer = ShopProductCopy.proHammerSectionFooter()
        #expect(footer.contains(mult))
        #expect(footer.contains("\(proHours) hours"))

        let storeKit = try #require(
            ShopProductCopy.storeKitLocalizationDescription(forProductID: ProductIDs.proHammer)
        )
        #expect(storeKit.contains(mult))
        #expect(storeKit.contains("\(proHours) hr"))
        #expect(storeKit.count <= 55)
    }

    @Test func colorPacksDescribeCustomizeUnlockWithoutInventedNumbers() {
        let fallback = "Aqua vibes"
        let text = ShopProductCopy.shopDescription(
            forProductID: ProductIDs.teal,
            storeKitFallback: fallback
        )
        #expect(text.contains("Teal"))
        #expect(text.contains("Customize Workshop"))
        #expect(!text.contains(fallback))
        #expect(ShopProductCopy.builderBucksGrant(forProductID: ProductIDs.teal) == nil)
        #expect(ShopProductCopy.storeKitLocalizationDescription(forProductID: ProductIDs.teal) == nil)
    }

    @Test func crateAlertFormatsExactGrantedAmount() {
        let mega = ShopProductCopy.crateCreditedAlertMessage(bucks: 10_000)
        #expect(mega.contains("+10,000 Builder Bucks added to your wallet"))
        #expect(mega.contains("consumable"))
        let small = ShopProductCopy.crateCreditedAlertMessage(bucks: 500)
        #expect(small.contains("+500 Builder Bucks added to your wallet"))
    }

    @Test func storeKitConfigurationDescriptionsMatchSharedNumericCopy() throws {
        let url = try #require(storeKitConfigurationURL())
        let data = try Data(contentsOf: url)
        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        let products = try #require(json?["products"] as? [[String: Any]])

        for product in products {
            let id = try #require(product["productID"] as? String)
            guard let expected = ShopProductCopy.storeKitLocalizationDescription(forProductID: id) else {
                continue
            }
            let localizations = try #require(product["localizations"] as? [[String: Any]])
            let en = try #require(localizations.first { ($0["locale"] as? String) == "en_US" })
            let description = try #require(en["description"] as? String)
            #expect(description == expected, "StoreKit description mismatch for \(id)")
            #expect(description.count <= 55, "ASC description too long for \(id)")
        }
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
