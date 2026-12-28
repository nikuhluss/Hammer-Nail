//
//  ConstructionTheme.swift
//  Hammer + Nail
//
//  Shared construction-site colors and formatting helpers.
//

import UIKit

enum ConstructionTheme {
    static let wood = UIColor(red: 0.55, green: 0.36, blue: 0.20, alpha: 1)
    static let darkWood = UIColor(red: 0.32, green: 0.20, blue: 0.10, alpha: 1)
    /// Near-black wood ink for primary body text on light cards (high contrast).
    static let ink = UIColor(red: 0.14, green: 0.09, blue: 0.05, alpha: 1)
    /// Secondary copy that stays readable on sawdust / white cards (~7:1 on white).
    static let inkSecondary = UIColor(red: 0.28, green: 0.20, blue: 0.14, alpha: 1)
    static let hardHat = UIColor(red: 0.95, green: 0.72, blue: 0.12, alpha: 1)
    static let safetyOrange = UIColor(red: 0.93, green: 0.45, blue: 0.12, alpha: 1)
    static let blueprint = UIColor(red: 0.10, green: 0.28, blue: 0.48, alpha: 1)
    static let sawdust = UIColor(red: 0.93, green: 0.88, blue: 0.78, alpha: 1)
    static let steel = UIColor(red: 0.45, green: 0.48, blue: 0.52, alpha: 1)
    /// Opaque card fill — translucent white washed out secondary text.
    static let cardFill = UIColor(red: 0.99, green: 0.97, blue: 0.93, alpha: 1)
    /// Deep jobsite green for Owned badges — pairs with near-white label for WCAG AAA contrast.
    static let ownedBadgeFill = UIColor(red: 0.06, green: 0.33, blue: 0.22, alpha: 1)
    /// Near-white mint on `ownedBadgeFill` (not dimmed gray-on-gray).
    static let ownedBadgeLabel = UIColor(red: 0.94, green: 0.99, blue: 0.95, alpha: 1)
    /// Shop Buy pill — slightly deeper than `safetyOrange` so white label clears large-text AA (3:1).
    static let shopBuyFill = UIColor(red: 0.85, green: 0.38, blue: 0.08, alpha: 1)

    // MARK: - Dynamic Type (Contractor Yard / Shop readability)

    static func yardTitleFont() -> UIFont {
        preferredFont(textStyle: .headline, weight: .semibold)
    }

    static func yardBodyFont() -> UIFont {
        preferredFont(textStyle: .subheadline, weight: .regular)
    }

    static func yardMetaFont() -> UIFont {
        preferredFont(textStyle: .footnote, weight: .medium)
    }

    static func yardHeaderFont() -> UIFont {
        preferredFont(textStyle: .title3, weight: .bold)
    }

    static func yardSectionFont() -> UIFont {
        preferredFont(textStyle: .footnote, weight: .semibold)
    }

    static func yardBuyFont() -> UIFont {
        preferredFont(textStyle: .subheadline, weight: .bold)
    }

    /// Bold modal / overlay titles (Menu, Customize) — stays dark on light panels in Dark Mode.
    static func menuTitleFont() -> UIFont {
        preferredFont(textStyle: .title2, weight: .bold)
    }

    static func menuOptionFont() -> UIFont {
        preferredFont(textStyle: .body, weight: .semibold)
    }

    static func navigationTitleFont() -> UIFont {
        preferredFont(textStyle: .headline, weight: .bold)
    }

    static func shopPriceFont() -> UIFont {
        preferredFont(textStyle: .headline, weight: .bold)
    }

    private static func preferredFont(textStyle: UIFont.TextStyle, weight: UIFont.Weight) -> UIFont {
        let base = UIFont.preferredFont(forTextStyle: textStyle)
        let descriptor = base.fontDescriptor.addingAttributes([
            .traits: [UIFontDescriptor.TraitKey.weight: weight]
        ])
        return UIFont(descriptor: descriptor, size: base.pointSize)
    }

    /// Opaque high-contrast bar chrome shared by Shop / Yard / Settings modals.
    static func makeReadableNavigationBarAppearance() -> UINavigationBarAppearance {
        let appearance = UINavigationBarAppearance()
        appearance.configureWithOpaqueBackground()
        appearance.backgroundColor = cardFill
        appearance.backgroundEffect = nil
        appearance.shadowColor = UIColor(white: 0.75, alpha: 1)
        let titleAttributes: [NSAttributedString.Key: Any] = [
            .foregroundColor: ink,
            .font: navigationTitleFont()
        ]
        appearance.titleTextAttributes = titleAttributes
        appearance.largeTitleTextAttributes = titleAttributes
        return appearance
    }

    /// Applies opaque high-contrast navigation bar styling for modal sheets.
    static func applyReadableNavigationBar(to navigationController: UINavigationController) {
        let appearance = makeReadableNavigationBarAppearance()
        let bar = navigationController.navigationBar
        bar.standardAppearance = appearance
        bar.scrollEdgeAppearance = appearance
        bar.compactAppearance = appearance
        if #available(iOS 15.0, *) {
            bar.compactScrollEdgeAppearance = appearance
        }
        bar.tintColor = blueprint
        bar.isTranslucent = false
        bar.prefersLargeTitles = false
    }

    static func formatBucks(_ value: Int) -> String {
        if value >= 1_000_000 {
            return String(format: "%.1fM", Double(value) / 1_000_000)
        }
        if value >= 10_000 {
            return String(format: "%.1fK", Double(value) / 1_000)
        }
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        return formatter.string(from: NSNumber(value: value)) ?? "\(value)"
    }

    static func formatNailsPerSecond(_ value: Double) -> String {
        if value < 0.1 {
            return String(format: "%.2f", value)
        }
        if value < 10 {
            return String(format: "%.1f", value)
        }
        return String(format: "%.0f", value)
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

/// Pure formatting for Contractor Yard rows — unit-tested without UIKit cells.
enum YardRowCopy {
    enum Kind: Equatable {
        case handle(name: String, detail: String, state: HandleState)
        case helper(name: String, owned: Int, detail: String)
        case job(name: String, detail: String, state: JobState)
    }

    enum HandleState: Equatable {
        case owned
        case nextAffordable
        case nextUnaffordable
        case locked
    }

    enum JobState: Equatable {
        case current
        case completed
        case unlocked
        case locked
    }

    /// Last main-chapter job name used in Renovation lock copy.
    static var renovationUnlockJobName: String {
        GameCatalog.jobs.last?.name ?? "Build a Mountain Cabin"
    }

    static func handleDetail(nailsPerHit: Int, blurb: String) -> String {
        "\(nailsPerHit) nails/hit — \(blurb)"
    }

    /// Egg, Inc.–style one-line effect for handle rows (big readable number).
    static func handleEffect(nailsPerHit: Int) -> String {
        "\(nailsPerHit) nails per hit"
    }

    /// Current → next nails/hit when buying the next grip.
    static func handleUpgradeEffect(from: Int, to: Int) -> String {
        if from > 0 {
            return "\(from) → \(to) nails per hit"
        }
        return "\(to) nails per hit"
    }

    /// Owned handle row — explicit state so ownership isn't checkmark-only.
    static func handleOwnedDetail(nailsPerHit: Int, blurb: String) -> String {
        "Owned · \(nailsPerHit) nails/hit — \(blurb)"
    }

    static func handleLockedDetail(previousHandleName: String) -> String {
        "Locked — unlock \(previousHandleName) first."
    }

    /// Compact helper rate line — numbers first, milestone note second (Egg, Inc. research style).
    static func helperEffectLine(
        eachPerSecond: Double,
        totalPerSecond: Double,
        owned: Int,
        milestoneMultiplier: Double
    ) -> String {
        var line = "+\(ConstructionTheme.formatNailsPerSecond(eachPerSecond))/s each"
        if owned > 0 {
            line += " · \(ConstructionTheme.formatNailsPerSecond(totalPerSecond))/s total"
        }
        if milestoneMultiplier > 1.0 {
            line += " · \(Int(milestoneMultiplier))× milestone"
        } else if let next = GameCatalog.nextCrewMilestone(owned: owned) {
            line += " · next milestone at \(next.ownedRequired)"
        }
        return line
    }

    /// Progress toward the next crew milestone (nil when maxed or no milestones).
    static func helperMilestoneProgress(owned: Int) -> Float? {
        let milestones = GameCatalog.crewMilestones
        guard let next = GameCatalog.nextCrewMilestone(owned: owned) else { return nil }
        let previousOwned = milestones.last(where: { $0.ownedRequired <= owned })?.ownedRequired ?? 0
        let span = next.ownedRequired - previousOwned
        guard span > 0 else { return nil }
        return Float(owned - previousOwned) / Float(span)
    }

    static func jobCurrentEffect(progress: Int, required: Int, reward: Int) -> String {
        "\(progress)/\(required) nails · Pays \(ShopProductCopy.formatExactCount(reward)) Builder Bucks"
    }

    /// Prestige headline — Egg, Inc. Soul Egg gain number, adapted to Blueprints.
    static func renovationGainEffect(_ preview: BlueprintRenovationPreview) -> String {
        "+\(preview.blueprintsToEarn) Blueprints · \(formatMultiplier(preview.currentMultiplier)) → \(formatMultiplier(preview.resultingMultiplier)) production"
    }

    static func helperTitle(name: String, owned: Int) -> String {
        "\(name)  ×\(owned)"
    }

    static func helperDetail(nailsPerSecond: Double, blurb: String) -> String {
        "+\(ConstructionTheme.formatNailsPerSecond(nailsPerSecond))/s each — \(blurb)"
    }

    /// Includes crew milestone multiplier and exact total nails/sec for owned helpers.
    static func helperDetail(
        baseNailsPerSecond: Double,
        owned: Int,
        milestoneMultiplier: Double,
        blurb: String
    ) -> String {
        let each = baseNailsPerSecond * milestoneMultiplier
        let total = each * Double(owned)
        let milestoneNote: String
        if milestoneMultiplier > 1.0 {
            let bonus = " · \(Int(milestoneMultiplier))× milestone bonus"
            milestoneNote = GameCatalog.nextCrewMilestone(owned: owned)
                .map { "\(bonus), next at \($0.ownedRequired)" } ?? bonus
        } else if let next = GameCatalog.nextCrewMilestone(owned: owned) {
            milestoneNote = " · Next milestone at \(next.ownedRequired)"
        } else {
            milestoneNote = ""
        }
        return "+\(ConstructionTheme.formatNailsPerSecond(each))/s each (\(ConstructionTheme.formatNailsPerSecond(total))/s total)\(milestoneNote) — \(blurb)"
    }

    static func helperBuyButtonTitle(
        quantity: Int,
        totalCost: Int,
        buyQuantity: HelperBuyQuantity,
        wallet: Int? = nil
    ) -> String {
        if let wallet, wallet < totalCost {
            return cantAffordButtonTitle(cost: totalCost, wallet: wallet)
        }
        switch buyQuantity {
        case .one:
            return buyButtonTitle(cost: totalCost)
        case .ten:
            return "Hire 10 · \(ConstructionTheme.formatBucks(totalCost))"
        case .max:
            // With nothing affordable the quote is the price of the next one.
            return "Hire \(max(quantity, 1)) · \(ConstructionTheme.formatBucks(totalCost))"
        }
    }

    static func helperBuySpokenTitle(
        name: String,
        quantity: Int,
        totalCost: Int,
        buyQuantity: HelperBuyQuantity,
        wallet: Int
    ) -> String {
        if wallet < totalCost {
            let shortfall = totalCost - wallet
            return "Can't afford \(name). Need \(ShopProductCopy.formatExactCount(shortfall)) more Builder Bucks"
        }
        switch buyQuantity {
        case .one:
            return "Hire \(name) for \(ShopProductCopy.formatExactCount(totalCost)) Builder Bucks"
        case .ten, .max:
            return "Hire \(quantity) \(name) for \(ShopProductCopy.formatExactCount(totalCost)) Builder Bucks"
        }
    }

    static func jobCurrentDetail(progress: Int, required: Int, reward: Int) -> String {
        "In progress · \(progress)/\(required) nails · Pays \(ShopProductCopy.formatExactCount(reward)) Builder Bucks"
    }

    static func jobCompletedDetail(reward: Int) -> String {
        "Completed · +\(ShopProductCopy.formatExactCount(reward)) Builder Bucks"
    }

    static func jobUnlockedDetail(required: Int, reward: Int) -> String {
        "Ready · \(ShopProductCopy.formatExactCount(required)) nails · \(ShopProductCopy.formatExactCount(reward)) Builder Bucks"
    }

    static func jobLockedDetail() -> String {
        "Locked — finish earlier jobs to unlock"
    }

    /// Compact cost on the buy pill; full “Builder Bucks” lives in spokenTitle / detail.
    static func buyButtonTitle(cost: Int, wallet: Int? = nil) -> String {
        if let wallet, wallet < cost {
            return cantAffordButtonTitle(cost: cost, wallet: wallet)
        }
        return "Buy · \(ConstructionTheme.formatBucks(cost))"
    }

    static func cantAffordButtonTitle(cost: Int, wallet: Int) -> String {
        let shortfall = max(cost - wallet, 0)
        return "Need \(ConstructionTheme.formatBucks(shortfall)) more"
    }

    static func buySpokenTitle(itemName: String, cost: Int, wallet: Int) -> String {
        if wallet < cost {
            let shortfall = cost - wallet
            return "Can't afford \(itemName). Need \(ShopProductCopy.formatExactCount(shortfall)) more Builder Bucks"
        }
        return "Buy \(itemName) for \(ShopProductCopy.formatExactCount(cost)) Builder Bucks"
    }

    static func blueprintPerkButtonTitle(cost: Int, unspentBlueprints: Int) -> String {
        if unspentBlueprints < cost {
            let shortfall = cost - unspentBlueprints
            return "Need \(shortfall) more BP"
        }
        return "Draft · \(cost) BP"
    }

    static func blueprintPerkSpokenTitle(name: String, cost: Int, unspentBlueprints: Int) -> String {
        if unspentBlueprints < cost {
            let shortfall = cost - unspentBlueprints
            return "Can't draft \(name). Need \(shortfall) more unspent Blueprints"
        }
        return "Draft \(name) for \(cost) Blueprints"
    }

    /// Scannable Resets / Keeps / You gain block for the Yard row and confirm alert.
    static func renovationPreviewDetail(_ preview: BlueprintRenovationPreview, purchasedBuilderBucks: Int) -> String {
        let pct = Int((GameCatalog.blueprintBonusPerBlueprint * 100).rounded())
        var keeps = [
            "handles",
            "Pro Hammer",
            "hammer colors",
            "Nail Finishes & Board Stains",
            "Blueprint Perks",
            "Crew Synergies",
            "Workshop trophies & Craftsmanship Marks",
            "lifetime nails"
        ]
        if purchasedBuilderBucks > 0 {
            keeps.append(
                "\(ShopProductCopy.formatExactCount(purchasedBuilderBucks)) unspent purchased Builder Bucks"
            )
        }
        let keepsList = Self.joinedList(keeps)
        return [
            "YOU GAIN: \(preview.blueprintsToEarn) Blueprints (\(preview.currentBlueprints) → \(preview.resultingBlueprints) unspent). Production \(formatMultiplier(preview.currentMultiplier)) → \(formatMultiplier(preview.resultingMultiplier)) (+\(pct)% each lifetime Blueprint).",
            "RESETS: job progress, Work Orders, helpers, and earned Builder Bucks.",
            "KEEPS: \(keepsList)."
        ].joined(separator: "\n\n")
    }

    static func renovationLockedDetail() -> String {
        "Locked — finish \(renovationUnlockJobName), then Work Orders unlock Renovation."
    }

    static func renovationConfirmTitle() -> String {
        "Start Blueprint Renovation?"
    }

    static func joinedList(_ items: [String]) -> String {
        guard let last = items.last else { return "" }
        if items.count == 1 { return last }
        if items.count == 2 { return "\(items[0]) and \(items[1])" }
        return items.dropLast().joined(separator: ", ") + ", and \(last)"
    }

    static func blueprintPerkDetail(
        perk: BlueprintPerkDefinition,
        rank: Int,
        unspentBlueprints: Int
    ) -> String {
        // Rank lives in the title — keep the detail to exact bonuses + cost only.
        let effect: String
        let focusRank = rank >= perk.maxRank ? rank : min(rank + 1, perk.maxRank)
        switch perk.id {
        case .perfectStrike:
            effect = "+\(Int((Phase3Catalog.perfectStrikeBonusFraction(rank: focusRank) * 100).rounded()))% strike · +\(Int((Phase3Catalog.perfectStrikeWindowBonus(rank: focusRank) * 1000).rounded()))ms window"
        case .offlineCrew:
            effect = "+\(Int(Phase3Catalog.offlineCapBonusSeconds(rank: focusRank) / 3600))h offline · \(Int((Phase3Catalog.offlineEfficiency(rank: focusRank) * 100).rounded()))% efficiency"
        case .starterToolbox:
            effect = "+\(ConstructionTheme.formatBucks(Phase3Catalog.starterToolboxBuilderBucks(rank: focusRank))) Builder Bucks after Renovation"
        case .luckyJobsite:
            let faster = Int(((1.0 - Phase3Catalog.goldenNailIntervalFactor(luckyRank: focusRank)) * 100).rounded())
            effect = "\(faster)% faster Golden Nails · \(Int(Phase3Catalog.foremanRushDuration(luckyRank: focusRank)))s Rush"
        case .crewDiscount:
            let pct = Int(((1.0 - Phase3Catalog.crewDiscountMultiplier(rank: focusRank)) * 100).rounded())
            effect = "\(pct)% cheaper helpers"
        }
        if rank >= perk.maxRank {
            return "Maxed · \(effect)"
        }
        let cost = Phase3Catalog.perkRankCost(id: perk.id, nextRank: rank + 1) ?? 0
        let nextRank = rank + 1
        let afford: String
        if unspentBlueprints >= cost {
            afford = "Ready to draft rank \(nextRank) · costs \(cost) unspent Blueprints"
        } else {
            let shortfall = cost - unspentBlueprints
            afford = "Can't afford yet · need \(shortfall) more unspent Blueprints (costs \(cost))"
        }
        return "Next: \(effect). \(afford)"
    }

    static func crewSynergyDetail(
        synergy: CrewSynergyDefinition,
        unlocked: Bool,
        prerequisitesMet: Bool,
        liveContribution: String
    ) -> String {
        let prereqText = synergy.prerequisites.map { prereq in
            let name = GameCatalog.helper(id: prereq.helperID)?.name ?? prereq.helperID
            return "\(prereq.ownedRequired)× \(name)"
        }.joined(separator: ", ")
        if unlocked {
            return "Owned · \(synergy.blurb)\n\(liveContribution)"
        }
        if prerequisitesMet {
            return "\(synergy.blurb) Unlocks with \(prereqText). Cost \(ConstructionTheme.formatBucks(synergy.cost)) Builder Bucks."
        }
        return "Locked — need \(prereqText). \(synergy.blurb)"
    }

    private static func formatMultiplier(_ value: Double) -> String {
        let pct = Int((value * 100).rounded())
        return "\(pct)%"
    }
}

/// Burger menu titles, subtitles, and VoiceOver hints — destination names match screen chrome.
enum MenuClarityCopy {
    struct Option: Equatable {
        let title: String
        let accessibilityHint: String
    }

    static let panelTitle = "Hammer!"
    static let panelSubtitle = "Jobsite menu"

    static let options: [Option] = [
        Option(title: "Leaderboard", accessibilityHint: "Opens Game Center leaderboard for Hammer!"),
        Option(title: "Workshop Trophy Shelf", accessibilityHint: "Opens trophies and Craftsmanship Marks"),
        Option(title: "Customize Workshop", accessibilityHint: "Paint hammer colors, nail finishes, and board stains"),
        Option(title: "Jobsite Shop", accessibilityHint: "Buy Builder Bucks crates, Pro Hammer, and color packs"),
        Option(title: "Contractor Yard", accessibilityHint: "Spend Builder Bucks on handles, helpers, perks, and jobs"),
        Option(title: "Jobsite Settings", accessibilityHint: "Sound, haptics, Hammer Side, Game Center, and Restore Purchases"),
        Option(title: "Share Build Card", accessibilityHint: "Share your Workshop Build Card image")
    ]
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
