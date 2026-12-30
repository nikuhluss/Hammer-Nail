import Foundation
import Testing
@testable import HammerAndNail

struct SimplifiedUXTests {

    @Test func burgerMenuNoLongerListsShopOrYard() {
        let titles = MenuClarityCopy.options.map(\.title)
        #expect(!titles.contains("Jobsite Shop"))
        #expect(!titles.contains("Contractor Yard"))
        #expect(titles.contains("Progress"))
        #expect(titles.contains("Jobsite Settings"))
        #expect(titles.contains("Customize Workshop"))
        #expect(titles.contains("Workshop Trophy Shelf"))
        for banned in MenuClarityCopy.shopHubMenuTitles {
            #expect(!titles.contains(banned))
        }
    }

    @Test func nailTabSitsOppositeHammerSide() {
        #expect(NailTabEdge.opposite(of: .right) == .leading)
        #expect(NailTabEdge.opposite(of: .left) == .trailing)
    }

    @Test func handleOrderingPutsOwnedBelowActionable() {
        // Tier 0 owned, next affordable, rest locked.
        let order = ShopListOrdering.sortedHandleIndices(handleTier: 0, wallet: 10_000)
        #expect(order.first == 1) // next upgrade first
        #expect(order.contains(0))
        // Owned (0) sinks below actionable (1); locked upcoming stay in the middle.
        let ownedIndex = order.firstIndex(of: 0)!
        let nextIndex = order.firstIndex(of: 1)!
        #expect(nextIndex < ownedIndex)
        #expect(order.last == 0)
    }

    @Test func activeHandlesExcludeOwned() {
        let active = ShopListOrdering.activeHandleIndices(handleTier: 0, wallet: 10_000)
        let owned = ShopListOrdering.ownedHandleIndices(handleTier: 0)
        #expect(!active.contains(0))
        #expect(owned == [0])
        #expect(active.first == 1)
    }

    @Test func jobOrderingPutsCompletedAtBottom() {
        let order = ShopListOrdering.sortedJobIndices(currentJobIndex: 3, allMainComplete: false)
        #expect(order.first == 3) // current job first
        // Completed 0,1,2 should be after actionable/upcoming
        let firstComplete = order.firstIndex(of: 0)!
        let current = order.firstIndex(of: 3)!
        #expect(current < firstComplete)
    }

    @Test func perkOrderingPutsMaxedAtBottom() {
        var state = GameState.fresh()
        state.blueprints = 50
        state.totalBlueprintsEarned = 50
        state.blueprintPerkRanks = [
            BlueprintPerkID.crewDiscount.rawValue: Phase3Catalog.blueprintPerks
                .first { $0.id == .crewDiscount }!.maxRank
        ]
        let model = GameModel(state: state)
        let order = ShopListOrdering.sortedPerkIndices(model: model)
        let maxedRow = Phase3Catalog.blueprintPerks.firstIndex { $0.id == .crewDiscount }!
        #expect(order.last == maxedRow)
        #expect(ShopListOrdering.ownedPerkIndices(model: model).contains(maxedRow))
        #expect(!ShopListOrdering.activePerkIndices(model: model).contains(maxedRow))
    }

    @Test func upgradeEffectsPreferIconNumberLanguage() {
        #expect(YardRowCopy.handleUpgradeEffect(from: 84, to: 96) == "84 → 96/hit")
        #expect(YardRowCopy.handleEffect(nailsPerHit: 8) == "8/hit")
        #expect(YardRowCopy.buyButtonTitle(cost: 15) == "15")
        #expect(YardRowCopy.jobCompletedDetail(reward: 40) == "+40")
        #expect(BlueprintCopy.oneLiner.contains("permanent boost"))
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
        let effect = YardRowCopy.renovationGainEffect(preview)
        #expect(effect.contains("+11"))
        #expect(effect.contains("+0%"))
        #expect(effect.contains("+110%"))
        #expect(!effect.lowercased().contains("production"))
        #expect(!effect.lowercased().contains("unspent"))
    }
}
