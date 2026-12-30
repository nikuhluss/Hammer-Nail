//
//  StoreCopy.swift
//  Hammer + Nail
//
//  Wording for store rows, prices, and the renovation card — unit-tested without UIKit cells.
//

import Foundation

enum StoreCopy {
    /// What one more helper adds. The owned total sits in the row's count.
    static func helperEffectLine(eachPerSecond: Double) -> String {
        "+\(ShortNumberFormatter.rate(eachPerSecond)) each"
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

    static func blueprintPerkDetail(
        perk: BlueprintPerkDefinition,
        rank: Int
    ) -> String {
        let effect: String
        let focusRank = rank >= perk.maxRank ? rank : min(rank + 1, perk.maxRank)
        switch perk.id {
        case .perfectStrike:
            effect = "+\(Int(((Phase3Catalog.strongArmMultiplier(rank: focusRank) - 1) * 100).rounded()))% nails per swing"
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

    /// Hint under a `???` row.
    static func lockedHelperHint(baseCost: Int) -> String {
        "Drive \(ShortNumberFormatter.string(baseCost)) nails to meet them"
    }

    /// Info box text.
    static func upgradeInfo(_ item: StoreUpgradeItem) -> String {
        "\(item.effectLine).\n\n\(item.flavour)"
    }
}
