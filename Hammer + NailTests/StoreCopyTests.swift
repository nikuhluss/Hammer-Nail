import Foundation
import Testing
@testable import HammerAndNail

struct StoreCopyTests {

    @Test func buyButtonsPreferBuyVerbAndShortfallCopy() {
        #expect(StoreCopy.buyButtonTitle(cost: 15) == "15")
        #expect(StoreCopy.buyButtonTitle(cost: 15, wallet: 15) == "15")
        #expect(StoreCopy.buyButtonTitle(cost: 15, wallet: 10) == "+5")
        #expect(
            StoreCopy.buySpokenTitle(itemName: "Worn Grip", cost: 15, wallet: 10)
                == "Can't afford Worn Grip. Need 5 more Builder Bucks"
        )
        #expect(
            StoreCopy.buySpokenTitle(itemName: "Worn Grip", cost: 15, wallet: 20)
                == "Buy Worn Grip for 15 Builder Bucks"
        )
    }

    @Test func helperHireButtonsSpellOutBulkAndShortfall() {
        #expect(
            StoreCopy.helperBuyButtonTitle(quantity: 1, totalCost: 50, buyQuantity: .one)
                == "50"
        )
        #expect(
            StoreCopy.helperBuyButtonTitle(quantity: 10, totalCost: 1_200, buyQuantity: .ten)
                == "×10 · \(ConstructionTheme.formatBucks(1_200))"
        )
        #expect(
            StoreCopy.helperBuyButtonTitle(
                quantity: 10,
                totalCost: 1_200,
                buyQuantity: .ten,
                wallet: 100
            ) == "+\(ConstructionTheme.formatBucks(1_100))"
        )
        #expect(
            StoreCopy.helperBuySpokenTitle(
                name: "Apprentice",
                quantity: 10,
                totalCost: 1_200,
                buyQuantity: .ten,
                wallet: 100
            ).contains("Builder Bucks")
        )
    }

    @Test func blueprintBoostIsPercentAboveBaseEverywhere() {
        #expect(BlueprintCopy.boostLabel(multiplier: 1.0) == "+0%")
        #expect(BlueprintCopy.boostLabel(multiplier: 2.4) == "+140%")
        #expect(BlueprintCopy.ownedChip(lifetime: 14, multiplier: 2.4) == "14 (+140%)")
        #expect(BlueprintCopy.boostRange(from: 2.4, to: 3.5) == "Boost  +140% → +250%")
        #expect(BlueprintCopy.gainChip(count: 11) == "+11")
        #expect(!BlueprintCopy.oneLiner.lowercased().contains("unspent"))
        #expect(!BlueprintCopy.oneLiner.lowercased().contains("lifetime"))
        #expect(!BlueprintCopy.oneLiner.lowercased().contains("production"))
    }

    @Test func renovationGainEffectUsesBoostLabels() {
        let preview = BlueprintRenovationPreview(
            blueprintsToEarn: 11,
            currentBlueprints: 0,
            resultingBlueprints: 11,
            currentMultiplier: 1.0,
            resultingMultiplier: 2.1
        )
        let effect = StoreCopy.renovationGainEffect(preview)
        #expect(effect.contains("+11"))
        #expect(effect.contains("+0%"))
        #expect(effect.contains("+110%"))
        #expect(!effect.lowercased().contains("production"))
        #expect(!effect.lowercased().contains("unspent"))
    }

    @Test func shopSectionSubtitlesAndColorPackCopy() {
        #expect(ShopRowCopy.sectionSubtitle(for: 0, hasProducts: true)?.contains("Permanent") == true)
        #expect(ShopRowCopy.sectionSubtitle(for: 1, hasProducts: true)?.contains("Builder Bucks") == true)
        #expect(ShopRowCopy.restoreCompleteMessage().contains("Supply crates"))
        #expect(ShopRowCopy.buyButtonTitle(isPurchased: false, isConsumable: true, processing: true) == "Buying…")

        let teal = ShopProductCopy.shopDescription(forProductID: ProductIDs.teal, storeKitFallback: "fallback")
        #expect(teal.contains("Customize Workshop"))
        #expect(teal.contains("Teal"))
        #expect(teal != "fallback")

        #expect(
            ShopProductCopy.shopDescription(forProductID: ProductIDs.crateSmall, storeKitFallback: "x")
                == "+500 Builder Bucks added to your wallet"
        )
    }

    @Test func welcomeBackNotesExplainOfflineCap() {
        let capped = OfflineProgressSummary(
            secondsAway: 36_000,
            cappedSeconds: 28_800,
            nailsEarned: 1_000,
            builderBucksEarned: 50,
            jobsCompleted: 0,
            completedJobNames: []
        )
        let notes = WelcomeBackViewController.notes(for: capped)
        #expect(notes.first?.contains("Offline cap applied") == true)

        let full = OfflineProgressSummary(
            secondsAway: 3_600,
            cappedSeconds: 3_600,
            nailsEarned: 100,
            builderBucksEarned: 10,
            jobsCompleted: 1,
            completedJobNames: ["Hang a Picture Frame"]
        )
        let fullNotes = WelcomeBackViewController.notes(for: full)
        #expect(fullNotes.contains { $0.contains("Full offline shift") })
        #expect(fullNotes.contains { $0.contains("Hang a Picture Frame") })
    }

    @Test func themeInkColorsRemainHighContrastOnCardFill() {
        // Regression: translucent white cells previously washed out secondary text.
        // Keep card fill opaque and ink darker than steel.
        var inkR: CGFloat = 0, inkG: CGFloat = 0, inkB: CGFloat = 0, inkA: CGFloat = 0
        var cardR: CGFloat = 0, cardG: CGFloat = 0, cardB: CGFloat = 0, cardA: CGFloat = 0
        #expect(ConstructionTheme.ink.getRed(&inkR, green: &inkG, blue: &inkB, alpha: &inkA))
        #expect(ConstructionTheme.cardFill.getRed(&cardR, green: &cardG, blue: &cardB, alpha: &cardA))
        #expect(cardA >= 0.99)
        #expect(inkR + inkG + inkB < 0.5)
        #expect(cardR + cardG + cardB > 2.5)
    }

    @Test func fontsAreDynamicTypeAware() {
        #expect(ConstructionTheme.yardTitleFont().pointSize > 0)
        #expect(ConstructionTheme.yardBodyFont().pointSize > 0)
        #expect(ConstructionTheme.yardHeaderFont().pointSize >= ConstructionTheme.yardBodyFont().pointSize)
        #expect(ConstructionTheme.shopPriceFont().pointSize > 0)
    }

    @Test func unreachablePricesDoNotShowAGiantNumber() {
        let title = StoreCopy.helperBuyButtonTitle(quantity: 100, totalCost: Int.max, buyQuantity: .hundred, wallet: 5)
        #expect(title == "Too far off")
        #expect(StoreCopy.renovationLockedDetail().contains("Mountain Cabin"))
    }
}
