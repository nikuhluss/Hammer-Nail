import Foundation
import Testing
@testable import HammerAndNail

struct YardTypographyTests {

    @Test func handleDetailIncludesNailsAndBlurb() {
        let detail = YardRowCopy.handleDetail(nailsPerHit: 2, blurb: "A little worn, still solid.")
        #expect(detail == "2 nails/hit — A little worn, still solid.")
    }

    @Test func helperCopyKeepsOwnedCountAndRate() {
        #expect(YardRowCopy.helperTitle(name: "Apprentice", owned: 3) == "Apprentice  ×3")
        let detail = YardRowCopy.helperDetail(nailsPerSecond: 0.5, blurb: "Steady helper.")
        let milestoneDetail = YardRowCopy.helperDetail(
            baseNailsPerSecond: 0.5,
            owned: 10,
            milestoneMultiplier: 2.0,
            blurb: "Steady helper."
        )
        #expect(milestoneDetail == "+1.0/s each (10/s total) · 2× milestone bonus, next at 25 — Steady helper.")
        #expect(detail.hasPrefix("+0.5/s each"))
        #expect(detail.contains("Steady helper."))
    }

    @Test func jobCopyUsesBuilderBucksConsistently() {
        let current = YardRowCopy.jobCurrentDetail(progress: 10, required: 150, reward: 25)
        #expect(current.contains("In progress"))
        #expect(current.contains("10/150"))
        #expect(current.contains("Builder Bucks"))
        #expect(YardRowCopy.jobCompletedDetail(reward: 40) == "Completed · +40 Builder Bucks")
        #expect(YardRowCopy.jobUnlockedDetail(required: 200, reward: 50).contains("Builder Bucks"))
        #expect(YardRowCopy.jobCurrentEffect(progress: 10, required: 150, reward: 25).contains("Pays"))
    }

    @Test func buyButtonTitleFormatsCostsWithoutBBAbbreviation() {
        #expect(YardRowCopy.buyButtonTitle(cost: 15) == "Buy · 15")
        #expect(YardRowCopy.buyButtonTitle(cost: 12_500).hasPrefix("Buy ·"))
        #expect(!YardRowCopy.buyButtonTitle(cost: 15).contains("BB"))
        #expect(YardRowCopy.handleUpgradeEffect(from: 2, to: 4) == "2 → 4 nails per hit")
        #expect(YardRowCopy.handleEffect(nailsPerHit: 1) == "1 nail per hit")
        #expect(YardRowCopy.handleEffect(nailsPerHit: 8) == "8 nails per hit")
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

    @Test func yardFontsAreDynamicTypeAware() {
        #expect(ConstructionTheme.yardTitleFont().pointSize > 0)
        #expect(ConstructionTheme.yardBodyFont().pointSize > 0)
        #expect(ConstructionTheme.yardHeaderFont().pointSize >= ConstructionTheme.yardBodyFont().pointSize)
        #expect(ConstructionTheme.shopPriceFont().pointSize > 0)
    }
}
