import Foundation
import Testing
@testable import HammerAndNail

struct MenuClarityCopyTests {

    @Test func burgerMenuUsesBrandAndDestinationTitles() {
        #expect(MenuClarityCopy.panelTitle == "Hammer!")
        #expect(MenuClarityCopy.panelSubtitle == "Jobsite menu")
        #expect(MenuClarityCopy.options.count == 6)
        #expect(MenuClarityCopy.options.map(\.title) == [
            "Leaderboard",
            "Workshop Trophy Shelf",
            "Customize Workshop",
            "Progress",
            "Jobsite Settings",
            "Share Build Card"
        ])
        for option in MenuClarityCopy.options {
            #expect(!option.accessibilityHint.isEmpty)
        }
        #expect(!MenuClarityCopy.options.map(\.title).contains("Jobsite Shop"))
        #expect(!MenuClarityCopy.options.map(\.title).contains("Contractor Yard"))
    }

    @Test func yardBuyButtonsPreferBuyVerbAndShortfallCopy() {
        #expect(YardRowCopy.buyButtonTitle(cost: 15) == "15")
        #expect(YardRowCopy.buyButtonTitle(cost: 15, wallet: 15) == "15")
        #expect(YardRowCopy.buyButtonTitle(cost: 15, wallet: 10) == "+5")
        #expect(
            YardRowCopy.buySpokenTitle(itemName: "Worn Grip", cost: 15, wallet: 10)
                == "Can't afford Worn Grip. Need 5 more Builder Bucks"
        )
        #expect(
            YardRowCopy.buySpokenTitle(itemName: "Worn Grip", cost: 15, wallet: 20)
                == "Buy Worn Grip for 15 Builder Bucks"
        )
    }

    @Test func helperHireButtonsSpellOutBulkAndShortfall() {
        #expect(
            YardRowCopy.helperBuyButtonTitle(quantity: 1, totalCost: 50, buyQuantity: .one)
                == "50"
        )
        #expect(
            YardRowCopy.helperBuyButtonTitle(quantity: 10, totalCost: 1_200, buyQuantity: .ten)
                == "×10 · \(ConstructionTheme.formatBucks(1_200))"
        )
        #expect(
            YardRowCopy.helperBuyButtonTitle(
                quantity: 10,
                totalCost: 1_200,
                buyQuantity: .ten,
                wallet: 100
            ) == "+\(ConstructionTheme.formatBucks(1_100))"
        )
        #expect(
            YardRowCopy.helperBuySpokenTitle(
                name: "Apprentice",
                quantity: 10,
                totalCost: 1_200,
                buyQuantity: .ten,
                wallet: 100
            ).contains("Builder Bucks")
        )
    }

    @Test func renovationCopyListsGainResetAndKeepSections() throws {
        var state = GameState.fresh()
        state.currentJobIndex = GameCatalog.jobs.count
        state.runNailsHammered = 3_000_000
        state.blueprints = 2
        let model = GameModel(state: state)
        let preview = try #require(model.renovationPreview)

        let withPurchased = YardRowCopy.renovationPreviewDetail(preview, purchasedBuilderBucks: 350)
        #expect(withPurchased.contains("YOU GAIN:"))
        #expect(withPurchased.contains("RESETS:"))
        #expect(withPurchased.contains("KEEPS:"))
        #expect(withPurchased.contains("earned Builder Bucks"))
        #expect(withPurchased.contains("350 unspent purchased Builder Bucks"))
        #expect(withPurchased.contains("Workshop trophies"))
        #expect(withPurchased.contains("Nail Finishes"))

        let withoutPurchased = YardRowCopy.renovationPreviewDetail(preview, purchasedBuilderBucks: 0)
        #expect(!withoutPurchased.contains("purchased Builder Bucks"))
        #expect(YardRowCopy.renovationLockedDetail().contains("Mountain Cabin"))
        #expect(YardRowCopy.renovationConfirmTitle().contains("Blueprint Renovation"))
    }

    @Test func jobAndHandleStatesUseExplicitStatusWords() {
        #expect(YardRowCopy.jobLockedDetail().hasPrefix("Locked"))
        #expect(YardRowCopy.jobCurrentDetail(progress: 10, required: 150, reward: 25).contains("In progress"))
        #expect(YardRowCopy.jobCurrentDetail(progress: 10, required: 150, reward: 25).contains("Builder Bucks"))
        #expect(YardRowCopy.handleOwnedDetail(nailsPerHit: 2, blurb: "Solid.").hasPrefix("Owned"))
        #expect(
            YardRowCopy.handleLockedDetail(previousHandleName: "Basic Grip")
                == "Locked — unlock Basic Grip first."
        )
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
}
