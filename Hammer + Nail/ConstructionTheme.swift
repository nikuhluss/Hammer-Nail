//
//  ConstructionTheme.swift
//  Hammer + Nail
//
//  Shared construction-site colors and formatting helpers.
//

import UIKit

enum ConstructionTheme {
    // Aliases kept for existing call sites. Values live in `DesignPalette`.
    static let wood = DesignPalette.wood
    static let darkWood = DesignPalette.outline
    static let ink = DesignPalette.walnut
    static let inkSecondary = DesignPalette.walnutSoft
    static let hardHat = DesignPalette.honey
    /// Decorative orange. Use `DesignPalette.warmOrange` behind white text.
    static let safetyOrange = DesignPalette.tangerine
    static let blueprint = DesignPalette.blueprint
    static let sawdust = DesignPalette.cream
    static let steel = DesignPalette.mist
    static let cardFill = DesignPalette.card
    static let ownedBadgeFill = DesignPalette.ownedFill
    static let ownedBadgeLabel = DesignPalette.ownedLabel
    static let shopBuyFill = DesignPalette.warmOrange

    // MARK: - Dynamic Type (SF Pro Rounded — matches illustrated banners)

    static func yardTitleFont() -> UIFont {
        DesignTypography.headline()
    }

    static func yardBodyFont() -> UIFont {
        DesignTypography.subheadline()
    }

    static func yardMetaFont() -> UIFont {
        DesignTypography.footnote()
    }

    static func yardHeaderFont() -> UIFont {
        DesignTypography.title3()
    }

    static func yardSectionFont() -> UIFont {
        DesignTypography.footnoteSemibold()
    }

    static func yardBuyFont() -> UIFont {
        DesignTypography.subheadlineBold()
    }

    /// Bold modal / overlay titles (Menu, Customize) — rounded display weight.
    static func menuTitleFont() -> UIFont {
        DesignTypography.title()
    }

    static func menuOptionFont() -> UIFont {
        DesignTypography.bodySemibold()
    }

    static func navigationTitleFont() -> UIFont {
        DesignTypography.headline()
    }

    static func shopPriceFont() -> UIFont {
        DesignTypography.headline()
    }

    /// Opaque high-contrast bar chrome shared by Shop / Yard / Settings modals.
    static func makeReadableNavigationBarAppearance() -> UINavigationBarAppearance {
        DesignChrome.makeReadableNavigationBarAppearance()
    }

    /// Applies opaque high-contrast navigation bar styling for modal sheets.
    static func applyReadableNavigationBar(to navigationController: UINavigationController) {
        DesignChrome.applyReadableNavigationBar(to: navigationController)
    }

    /// On-screen short form — always goes through `ShortNumberFormatter`.
    static func formatBucks(_ value: Int) -> String {
        ShortNumberFormatter.string(value)
    }

    static func formatNailsPerSecond(_ value: Double) -> String {
        ShortNumberFormatter.string(value)
    }

    static func formatDuration(_ seconds: TimeInterval) -> String {
        let total = Int(seconds.rounded())
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        if hours > 0 {
            return "\(hours)h \(minutes)m"
        }
        if minutes > 0 {
            return "\(minutes)m"
        }
        return "\(max(total, 1))s"
    }
}

/// Pure Shop row / section copy — unit-tested without StoreKit Product cells.
enum ShopRowCopy {
    enum PurchaseControlStyle: Equatable {
        case buy
        case owned
        case processing
    }

    static func sectionHeader(for section: Int, hasProducts: Bool) -> String? {
        guard hasProducts else { return nil }
        switch section {
        case 0: return "PRO TOOLS"
        case 1: return "SUPPLY CRATES — BUILDER BUCKS"
        case 2: return "HAMMER COLOR PACKS"
        default: return nil
        }
    }

    static func sectionSubtitle(for section: Int, hasProducts: Bool) -> String? {
        guard hasProducts else { return nil }
        switch section {
        case 0: return "Permanent boosts for the whole jobsite"
        case 1: return "One-time Builder Bucks added to your wallet"
        case 2: return "Unlocks colors in Customize Workshop"
        default: return nil
        }
    }

    static func restoreCompleteMessage() -> String {
        "Non-consumable purchases such as color packs and Pro Hammer have been refreshed. Supply crates are consumable and are not re-granted."
    }

    static func purchaseControlStyle(isPurchased: Bool, isConsumable: Bool, processing: Bool) -> PurchaseControlStyle {
        if processing { return .processing }
        if isPurchased && !isConsumable { return .owned }
        return .buy
    }

    static func buyButtonTitle(isPurchased: Bool, isConsumable: Bool, processing: Bool) -> String {
        switch purchaseControlStyle(isPurchased: isPurchased, isConsumable: isConsumable, processing: processing) {
        case .processing: return "Buying…"
        case .owned: return ownedBadgeTitle()
        case .buy: return "Buy"
        }
    }

    /// Crisp Owned pill copy — checkmark makes ownership obvious at a glance.
    static func ownedBadgeTitle() -> String { "✓ Owned" }

    /// Soften / hide price once owned so the badge is the primary status signal.
    static func showsPrice(for style: PurchaseControlStyle) -> Bool {
        style != .owned
    }

    static func ownedBadgeBackgroundColor() -> UIColor { ConstructionTheme.ownedBadgeFill }
    static func ownedBadgeForegroundColor() -> UIColor { ConstructionTheme.ownedBadgeLabel }
    static func buyButtonBackgroundColor() -> UIColor { ConstructionTheme.shopBuyFill }
    /// Explicit opaque white (not dynamic `.white`) so contrast math stays deterministic in tests.
    static func buyButtonForegroundColor() -> UIColor { UIColor(white: 1, alpha: 1) }

    static func backgroundColor(for style: PurchaseControlStyle) -> UIColor {
        switch style {
        case .buy, .processing: return buyButtonBackgroundColor()
        case .owned: return ownedBadgeBackgroundColor()
        }
    }

    static func foregroundColor(for style: PurchaseControlStyle) -> UIColor {
        switch style {
        case .buy, .processing: return buyButtonForegroundColor()
        case .owned: return ownedBadgeForegroundColor()
        }
    }

    /// WCAG relative-luminance contrast ratio between two opaque sRGB colors.
    static func contrastRatio(foreground: UIColor, background: UIColor) -> CGFloat {
        let fg = relativeLuminance(of: foreground)
        let bg = relativeLuminance(of: background)
        let lighter = max(fg, bg)
        let darker = min(fg, bg)
        return (lighter + 0.05) / (darker + 0.05)
    }

    private static func relativeLuminance(of color: UIColor) -> CGFloat {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        guard color.getRed(&r, green: &g, blue: &b, alpha: &a) else {
            // Fallback for grayscale / pattern colors.
            var white: CGFloat = 0
            if color.getWhite(&white, alpha: &a) {
                let c = linearize(white)
                return c
            }
            return 0
        }
        let rl = linearize(r)
        let gl = linearize(g)
        let bl = linearize(b)
        return 0.2126 * rl + 0.7152 * gl + 0.0722 * bl
    }

    private static func linearize(_ channel: CGFloat) -> CGFloat {
        if channel <= 0.04045 {
            return channel / 12.92
        }
        return pow((channel + 0.055) / 1.055, 2.4)
    }
}

/// Single source of truth for numeric Shop copy.
/// Crate payouts come from `GameCatalog.crateBuilderBucks` (same map StoreManager credits).
/// Pro Hammer numbers come from `GameCatalog` production / offline constants.
enum ShopProductCopy {
    /// Exact Builder Bucks credited for a consumable crate — matches purchase grant logic.
    static func builderBucksGrant(forProductID id: String) -> Int? {
        GameCatalog.crateBuilderBucks[id]
    }

    /// Always shows the full integer with grouping separators (e.g. `10,000`), never K/M shorthand.
    static func formatExactCount(_ value: Int) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        // en_US (not POSIX) so Shop copy always uses `,` grouping regardless of device locale.
        formatter.locale = Locale(identifier: "en_US")
        formatter.usesGroupingSeparator = true
        formatter.groupingSeparator = ","
        return formatter.string(from: NSNumber(value: value)) ?? "\(value)"
    }

    static func formatMultiplier(_ value: Double) -> String {
        if value.rounded() == value {
            return "\(Int(value))×"
        }
        return String(format: "%.1f×", value)
    }

    static func offlineCapHours(pro: Bool) -> Int {
        let seconds = pro ? GameCatalog.proOfflineCapSeconds : GameCatalog.offlineCapSeconds
        return Int(seconds / 3600)
    }

    /// In-app Shop row description. Prefer this over StoreKit `Product.description`,
    /// which may still carry vague App Store Connect / StoreKit Configuration copy.
    static func shopDescription(forProductID id: String, storeKitFallback: String) -> String {
        if let amount = builderBucksGrant(forProductID: id) {
            return "+\(formatExactCount(amount)) Builder Bucks added to your wallet"
        }
        if id == ProductIDs.proHammer {
            return proHammerShopDescription()
        }
        if let colorCopy = colorPackShopDescription(forProductID: id) {
            return colorCopy
        }
        return storeKitFallback
    }

    /// Plain-language color pack benefit — never invents numbers.
    static func colorPackShopDescription(forProductID id: String) -> String? {
        let names: [String: String] = [
            ProductIDs.teal: "Teal",
            ProductIDs.orange: "Orange",
            ProductIDs.purple: "Purple",
            ProductIDs.yellow: "Yellow",
            ProductIDs.darkBlue: "Dark Blue",
            ProductIDs.watermelon: "Watermelon",
            ProductIDs.brightSky: "Bright Sky",
            ProductIDs.softGray: "Soft Gray"
        ]
        guard let name = names[id] else { return nil }
        return "Unlocks \(name) head & handle colors in Customize Workshop. Permanent unlock."
    }

    static func proHammerShopDescription() -> String {
        let mult = formatMultiplier(GameCatalog.proProductionMultiplier)
        let proHours = offlineCapHours(pro: true)
        let baseHours = offlineCapHours(pro: false)
        return "\(mult) nails from taps and helpers. Raises offline cap to \(proHours) hr (from \(baseHours) hr)."
    }

    static func proHammerSectionFooter() -> String {
        let mult = formatMultiplier(GameCatalog.proProductionMultiplier)
        let proHours = offlineCapHours(pro: true)
        return "Pro Hammer grants a \(mult) nails boost from taps and helpers, and raises the offline cap to \(proHours) hours."
    }

    static func crateCreditedAlertMessage(bucks: Int) -> String {
        "+\(formatExactCount(bucks)) Builder Bucks added to your wallet. Supply crates are consumable — Restore Purchases will not re-grant this crate."
    }

    /// StoreKit Configuration / App Store Connect localization (keep ≤ 55 chars for Apple).
    static func storeKitLocalizationDescription(forProductID id: String) -> String? {
        if let amount = builderBucksGrant(forProductID: id) {
            return "Adds +\(formatExactCount(amount)) Builder Bucks to your wallet."
        }
        if id == ProductIDs.proHammer {
            let mult = formatMultiplier(GameCatalog.proProductionMultiplier)
            let proHours = offlineCapHours(pro: true)
            return "\(mult) nails from taps/helpers. Offline cap \(proHours) hr."
        }
        return nil
    }
}
