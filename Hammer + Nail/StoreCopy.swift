//
//  StoreCopy.swift
//  Hammer + Nail
//
//  Wording for store rows, prices, and the renovation card — unit-tested without UIKit cells.
//

import Foundation

enum StoreCopy {
    /// Last main-chapter job name used in Renovation lock copy.
    static var renovationUnlockJobName: String {
        GameCatalog.jobs.last?.name ?? "Build a Mountain Cabin"
    }

    /// Compact helper rate line — icon-friendly numbers only.
    static func helperEffectLine(
        eachPerSecond: Double,
        totalPerSecond: Double,
        owned: Int,
        milestoneMultiplier: Double
    ) -> String {
        var line = "+\(ShortNumberFormatter.rate(eachPerSecond))"
        if owned > 0 {
            line += " · \(ShortNumberFormatter.rate(totalPerSecond))"
        }
        if milestoneMultiplier > 1.0 {
            line += " · \(Int(milestoneMultiplier))×"
        } else if let next = GameCatalog.nextCrewMilestone(owned: owned) {
            line += " · →\(next.ownedRequired)"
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

    /// Prestige headline — boost as +% above base, matching Progress / Renovation.
    static func renovationGainEffect(_ preview: BlueprintRenovationPreview) -> String {
        "+\(preview.blueprintsToEarn) · \(BlueprintCopy.boostLabel(multiplier: preview.currentMultiplier)) → \(BlueprintCopy.boostLabel(multiplier: preview.resultingMultiplier))"
    }

    static func helperBuyButtonTitle(
        quantity: Int,
        totalCost: Int,
        buyQuantity: HelperBuyQuantity
    ) -> String {
        guard totalCost != Int.max else { return "Too far off" }
        switch buyQuantity {
        case .one:
            return buyButtonTitle(cost: totalCost)
        case .ten, .hundred, .max:
            return "×\(max(quantity, 1)) · \(ShortNumberFormatter.string(totalCost))"
        }
    }

    static func helperBuySpokenTitle(
        name: String,
        quantity: Int,
        totalCost: Int,
        buyQuantity: HelperBuyQuantity,
        wallet: Int
    ) -> String {
        guard totalCost != Int.max else { return "Can't afford \(name). The price is out of reach" }
        if wallet < totalCost {
            let shortfall = totalCost - wallet
            return "Can't afford \(name). Need \(ShopProductCopy.formatExactCount(shortfall)) more Builder Bucks"
        }
        switch buyQuantity {
        case .one:
            return "Hire \(name) for \(ShopProductCopy.formatExactCount(totalCost)) Builder Bucks"
        case .ten, .hundred, .max:
            return "Hire \(quantity) \(name) for \(ShopProductCopy.formatExactCount(totalCost)) Builder Bucks"
        }
    }

    /// Compact cost on the buy pill (coin icon + short number in the cell).
    /// Full “Builder Bucks” lives in spokenTitle / VoiceOver.
    static func buyButtonTitle(cost: Int) -> String {
        ShortNumberFormatter.string(cost)
    }

    static func buySpokenTitle(itemName: String, cost: Int, wallet: Int) -> String {
        if wallet < cost {
            let shortfall = cost - wallet
            return "Can't afford \(itemName). Need \(ShopProductCopy.formatExactCount(shortfall)) more Builder Bucks"
        }
        return "Buy \(itemName) for \(ShopProductCopy.formatExactCount(cost)) Builder Bucks"
    }

    static func renovationLockedDetail() -> String {
        "Locked — finish \(renovationUnlockJobName), then Work Orders unlock Renovation."
    }

    static func blueprintPerkDetail(
        perk: BlueprintPerkDefinition,
        rank: Int
    ) -> String {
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
        return effect
    }

    static func sellSpokenTitle(name: String, quantity: Int, refund: Int) -> String {
        "Sell \(quantity) \(name) for \(ShopProductCopy.formatExactCount(refund)) Builder Bucks"
    }

    /// Hint under a `???` row.
    static func lockedHelperHint(baseCost: Int) -> String {
        "Shows up when you’ve earned \(ShortNumberFormatter.string(baseCost))"
    }

    static func ownedCount(_ owned: Int) -> String { "×\(ShortNumberFormatter.string(owned))" }

    static func tierTag(for item: StoreUpgradeItem) -> String {
        switch item {
        case .handle(let handle):
            let tier = GameCatalog.handles.firstIndex(of: handle) ?? 0
            return "Handle · Tier \(tier)"
        case .synergy: return "Synergy"
        case .upgrade(let upgrade): return "Upgrade · Tier \(upgrade.tier)"
        }
    }

    /// Info box text. The Label Maker adds what tier the upgrade belongs to.
    static func upgradeInfo(_ item: StoreUpgradeItem, state: GameState) -> String {
        var lines = [item.effectLine, item.flavour]
        lines.append(item.isPermanent ? "Yours for good, even after renovating." : "Lasts until you renovate, unless it's a Kept Tool.")
        if SkillTreeCatalog.isOwned(.labelMaker, in: state) { lines.insert(tierTag(for: item), at: 0) }
        return lines.joined(separator: "\n\n")
    }
}
