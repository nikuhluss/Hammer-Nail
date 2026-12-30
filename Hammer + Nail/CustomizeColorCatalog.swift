//
//  CustomizeColorCatalog.swift
//  Hammer + Nail
//
//  Named hammer colors + preview/ownership state for the Customize screen.
//

import UIKit

/// A single selectable hammer paint swatch shown on Customize.
struct HammerColorSwatch: Equatable {
    let id: String
    let name: String
    let color: UIColor
    /// Non-nil for Shop color packs; nil for free starter paints.
    let productID: String?

    static func == (lhs: HammerColorSwatch, rhs: HammerColorSwatch) -> Bool {
        lhs.id == rhs.id && lhs.name == rhs.name && lhs.productID == rhs.productID
    }
}

/// Ownership / equip status shown in the Customize preview chrome.
enum CustomizeColorAvailability: Equatable {
    case equipped
    case owned
    case availableInShop
}

/// Pure Customize copy + palette helpers (unit-tested without SceneKit / UIKit cells).
enum CustomizeColorCatalog {

    // MARK: - Palette

    /// Free starter paints always available in Customize.
    static let baseSwatches: [HammerColorSwatch] = [
        HammerColorSwatch(id: "base.darkGray", name: "Slate", color: UIColor(red: 0.33, green: 0.33, blue: 0.35, alpha: 1), productID: nil),
        HammerColorSwatch(id: "base.brown", name: "Walnut", color: UIColor(red: 0.55, green: 0.35, blue: 0.18, alpha: 1), productID: nil),
        HammerColorSwatch(id: "base.red", name: "Barn Red", color: UIColor(red: 0.82, green: 0.18, blue: 0.18, alpha: 1), productID: nil),
        HammerColorSwatch(id: "base.blue", name: "Blueprint", color: UIColor(red: 0.18, green: 0.38, blue: 0.78, alpha: 1), productID: nil),
        HammerColorSwatch(id: "base.green", name: "Jobsite Green", color: UIColor(red: 0.20, green: 0.62, blue: 0.30, alpha: 1), productID: nil),
        HammerColorSwatch(id: "base.yellow", name: "Hard Hat", color: UIColor(red: 0.96, green: 0.78, blue: 0.12, alpha: 1), productID: nil),
        HammerColorSwatch(id: "base.purple", name: "Plum", color: UIColor(red: 0.55, green: 0.28, blue: 0.72, alpha: 1), productID: nil),
        HammerColorSwatch(id: "base.orange", name: "Safety Orange", color: UIColor(red: 0.93, green: 0.45, blue: 0.12, alpha: 1), productID: nil),
        HammerColorSwatch(id: "base.black", name: "Midnight", color: UIColor(red: 0.08, green: 0.08, blue: 0.10, alpha: 1), productID: nil),
        HammerColorSwatch(id: "base.white", name: "Fresh Paint", color: UIColor(red: 0.96, green: 0.96, blue: 0.94, alpha: 1), productID: nil),
        HammerColorSwatch(id: "base.teal", name: "Copper Patina", color: UIColor(red: 0.18, green: 0.62, blue: 0.62, alpha: 1), productID: nil),
        HammerColorSwatch(id: "base.magenta", name: "Neon Magenta", color: UIColor(red: 0.88, green: 0.20, blue: 0.62, alpha: 1), productID: nil)
    ]

    /// Shop color-pack paints (display names match StoreKit Configuration).
    static let shopSwatches: [HammerColorSwatch] = [
        HammerColorSwatch(id: "shop.teal", name: "Teal", color: shopColorMap[ProductIDs.teal]!, productID: ProductIDs.teal),
        HammerColorSwatch(id: "shop.orange", name: "Orange", color: shopColorMap[ProductIDs.orange]!, productID: ProductIDs.orange),
        HammerColorSwatch(id: "shop.purple", name: "Purple", color: shopColorMap[ProductIDs.purple]!, productID: ProductIDs.purple),
        HammerColorSwatch(id: "shop.yellow", name: "Yellow", color: shopColorMap[ProductIDs.yellow]!, productID: ProductIDs.yellow),
        HammerColorSwatch(id: "shop.indigo", name: "Indigo", color: shopColorMap[ProductIDs.darkBlue]!, productID: ProductIDs.darkBlue),
        HammerColorSwatch(id: "shop.watermelon", name: "Watermelon", color: shopColorMap[ProductIDs.watermelon]!, productID: ProductIDs.watermelon),
        HammerColorSwatch(id: "shop.brightSky", name: "Bright Sky", color: shopColorMap[ProductIDs.brightSky]!, productID: ProductIDs.brightSky),
        HammerColorSwatch(id: "shop.softGray", name: "Soft Gray", color: shopColorMap[ProductIDs.softGray]!, productID: ProductIDs.softGray)
    ]

    /// Full Customize palette: free paints first, then Shop packs.
    static var allSwatches: [HammerColorSwatch] {
        baseSwatches + shopSwatches
    }

    static func swatch(at index: Int, in palette: [HammerColorSwatch] = allSwatches) -> HammerColorSwatch? {
        guard index >= 0, index < palette.count else { return nil }
        return palette[index]
    }

    static func isOwned(_ swatch: HammerColorSwatch, purchasedProductIDs: Set<String>) -> Bool {
        guard let productID = swatch.productID else { return true }
        return purchasedProductIDs.contains(productID)
    }

    /// Colors the player may equip (free + purchased Shop packs).
    static func equippableColors(purchasedProductIDs: Set<String>) -> [UIColor] {
        allSwatches
            .filter { isOwned($0, purchasedProductIDs: purchasedProductIDs) }
            .map(\.color)
    }

    // MARK: - Preview state copy

    static func availability(
        for swatch: HammerColorSwatch,
        purchasedProductIDs: Set<String>,
        isEquipped: Bool
    ) -> CustomizeColorAvailability {
        if isEquipped { return .equipped }
        if isOwned(swatch, purchasedProductIDs: purchasedProductIDs) { return .owned }
        return .availableInShop
    }

    static func statusTitle(for availability: CustomizeColorAvailability) -> String {
        switch availability {
        case .equipped: return "Equipped"
        case .owned: return "Owned"
        case .availableInShop: return "Available in the Store"
        }
    }

    /// Compact preview headline shown over the hammer SceneKit preview.
    static func previewHeadline(part: String, colorName: String) -> String {
        "\(part): \(colorName)"
    }

    /// Combined head + handle label for the preview chrome.
    static func previewCombinedLabel(headName: String, handleName: String) -> String {
        "Head · \(headName)   Handle · \(handleName)"
    }

    static func statusBadgeBackground(for availability: CustomizeColorAvailability) -> UIColor {
        switch availability {
        case .equipped: return ConstructionTheme.blueprint
        case .owned: return ConstructionTheme.ownedBadgeFill
        case .availableInShop: return ConstructionTheme.shopBuyFill
        }
    }

    static func statusBadgeForeground(for availability: CustomizeColorAvailability) -> UIColor {
        switch availability {
        case .equipped, .owned, .availableInShop:
            return UIColor(white: 1, alpha: 1)
        }
    }

    /// Clamps a saved index into a valid range for the given palette size.
    static func clampedIndex(_ index: Int?, count: Int, fallback: Int) -> Int {
        guard count > 0 else { return 0 }
        let preferred = index ?? fallback
        if preferred >= 0 && preferred < count { return preferred }
        return min(max(fallback, 0), count - 1)
    }

    /// Whether Save may equip the currently previewed swatch.
    static func canEquip(_ swatch: HammerColorSwatch, purchasedProductIDs: Set<String>) -> Bool {
        isOwned(swatch, purchasedProductIDs: purchasedProductIDs)
    }
}
