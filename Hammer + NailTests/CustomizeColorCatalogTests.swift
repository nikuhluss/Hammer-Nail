import Foundation
import Testing
import UIKit
@testable import HammerAndNail

struct CustomizeColorCatalogTests {

    @Test func paletteIncludesBaseAndEveryShopColorPack() {
        #expect(CustomizeColorCatalog.baseSwatches.count == 12)
        #expect(CustomizeColorCatalog.shopSwatches.count == ProductIDs.colorIDs.count)
        #expect(CustomizeColorCatalog.allSwatches.count == 12 + ProductIDs.colorIDs.count)

        let shopProductIDs = Set(CustomizeColorCatalog.shopSwatches.compactMap(\.productID))
        #expect(shopProductIDs == Set(ProductIDs.colorIDs))

        for swatch in CustomizeColorCatalog.baseSwatches {
            #expect(swatch.productID == nil)
            #expect(!swatch.name.isEmpty)
        }
        for swatch in CustomizeColorCatalog.shopSwatches {
            #expect(swatch.productID != nil)
            #expect(!swatch.name.isEmpty)
        }
    }

    @Test func shopDisplayNamesMatchStoreKitFriendlyLabels() {
        let names = Dictionary(uniqueKeysWithValues: CustomizeColorCatalog.shopSwatches.map { ($0.productID!, $0.name) })
        #expect(names[ProductIDs.teal] == "Teal")
        #expect(names[ProductIDs.orange] == "Orange")
        #expect(names[ProductIDs.purple] == "Purple")
        #expect(names[ProductIDs.yellow] == "Yellow")
        #expect(names[ProductIDs.darkBlue] == "Indigo")
        #expect(names[ProductIDs.watermelon] == "Watermelon")
        #expect(names[ProductIDs.brightSky] == "Bright Sky")
        #expect(names[ProductIDs.softGray] == "Soft Gray")
    }

    @Test func ownershipAndAvailabilityStates() {
        let free = CustomizeColorCatalog.baseSwatches[0]
        let shop = CustomizeColorCatalog.shopSwatches[0]
        let empty: Set<String> = []
        let owned: Set<String> = [shop.productID!]

        #expect(CustomizeColorCatalog.isOwned(free, purchasedProductIDs: empty))
        #expect(!CustomizeColorCatalog.isOwned(shop, purchasedProductIDs: empty))
        #expect(CustomizeColorCatalog.isOwned(shop, purchasedProductIDs: owned))

        #expect(CustomizeColorCatalog.availability(for: free, purchasedProductIDs: empty, isEquipped: true) == .equipped)
        #expect(CustomizeColorCatalog.availability(for: free, purchasedProductIDs: empty, isEquipped: false) == .owned)
        #expect(CustomizeColorCatalog.availability(for: shop, purchasedProductIDs: empty, isEquipped: false) == .availableInShop)
        #expect(CustomizeColorCatalog.availability(for: shop, purchasedProductIDs: owned, isEquipped: false) == .owned)
        #expect(CustomizeColorCatalog.availability(for: shop, purchasedProductIDs: owned, isEquipped: true) == .equipped)

        #expect(CustomizeColorCatalog.statusTitle(for: .equipped) == "Equipped")
        #expect(CustomizeColorCatalog.statusTitle(for: .owned) == "Owned")
        #expect(CustomizeColorCatalog.statusTitle(for: .availableInShop) == "Available in the Store")
    }

    @Test func previewLabelsIncludeColorNames() {
        let combined = CustomizeColorCatalog.previewCombinedLabel(headName: "Slate", handleName: "Walnut")
        #expect(combined.contains("Slate"))
        #expect(combined.contains("Walnut"))
        #expect(combined.contains("Head"))
        #expect(combined.contains("Handle"))

        let headline = CustomizeColorCatalog.previewHeadline(part: "Head", colorName: "Teal")
        #expect(headline == "Head: Teal")
    }

    @Test func statusBadgesAreHighContrast() {
        for state in [CustomizeColorAvailability.equipped, .owned, .availableInShop] {
            let fg = CustomizeColorCatalog.statusBadgeForeground(for: state)
            let bg = CustomizeColorCatalog.statusBadgeBackground(for: state)
            let ratio = ShopRowCopy.contrastRatio(foreground: fg, background: bg)
            #expect(ratio >= 3.0)
        }
    }

    @Test func equippableColorsExcludeLockedShopPacks() {
        let none = CustomizeColorCatalog.equippableColors(purchasedProductIDs: [])
        #expect(none.count == CustomizeColorCatalog.baseSwatches.count)

        let one = CustomizeColorCatalog.equippableColors(purchasedProductIDs: [ProductIDs.teal])
        #expect(one.count == CustomizeColorCatalog.baseSwatches.count + 1)
    }

    @Test func clampedIndexHandlesOutOfRangeAndEmpty() {
        #expect(CustomizeColorCatalog.clampedIndex(nil, count: 0, fallback: 3) == 0)
        #expect(CustomizeColorCatalog.clampedIndex(5, count: 3, fallback: 1) == 1)
        #expect(CustomizeColorCatalog.clampedIndex(2, count: 5, fallback: 0) == 2)
        #expect(CustomizeColorCatalog.clampedIndex(-1, count: 4, fallback: 0) == 0)
    }

    @Test func canEquipMatchesOwnership() {
        let shop = CustomizeColorCatalog.shopSwatches[0]
        #expect(!CustomizeColorCatalog.canEquip(shop, purchasedProductIDs: []))
        #expect(CustomizeColorCatalog.canEquip(shop, purchasedProductIDs: [shop.productID!]))
        #expect(CustomizeColorCatalog.canEquip(CustomizeColorCatalog.baseSwatches[0], purchasedProductIDs: []))
    }
}
