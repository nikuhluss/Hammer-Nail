import Foundation
import Testing
import UIKit
@testable import HammerAndNail

struct ShopTypographyTests {

    @Test func sectionHeadersUseHighContrastTitles() {
        #expect(ShopRowCopy.sectionHeader(for: 0, hasProducts: true) == "PRO TOOLS")
        #expect(ShopRowCopy.sectionHeader(for: 1, hasProducts: true) == "SUPPLY CRATES (BUILDER BUCKS)")
        #expect(ShopRowCopy.sectionHeader(for: 2, hasProducts: true) == "HAMMER COLOR PACKS")
        #expect(ShopRowCopy.sectionHeader(for: 0, hasProducts: false) == nil)
        #expect(ShopRowCopy.sectionHeader(for: 99, hasProducts: true) == nil)
    }

    @Test func buyButtonTitlesCoverOwnedAndProcessingStates() {
        #expect(ShopRowCopy.buyButtonTitle(isPurchased: false, isConsumable: true, processing: false) == "Buy")
        #expect(ShopRowCopy.buyButtonTitle(isPurchased: true, isConsumable: true, processing: false) == "Buy")
        #expect(ShopRowCopy.buyButtonTitle(isPurchased: true, isConsumable: false, processing: false) == "Owned")
        #expect(ShopRowCopy.buyButtonTitle(isPurchased: false, isConsumable: false, processing: true) == "…")
        #expect(ShopRowCopy.ownedBadgeTitle() == "Owned")
    }

    @Test func shopThemeKeepsOpaqueCardsAndDarkInk() {
        var inkR: CGFloat = 0, inkG: CGFloat = 0, inkB: CGFloat = 0, inkA: CGFloat = 0
        var secondaryR: CGFloat = 0, secondaryG: CGFloat = 0, secondaryB: CGFloat = 0, secondaryA: CGFloat = 0
        var cardR: CGFloat = 0, cardG: CGFloat = 0, cardB: CGFloat = 0, cardA: CGFloat = 0
        #expect(ConstructionTheme.ink.getRed(&inkR, green: &inkG, blue: &inkB, alpha: &inkA))
        #expect(ConstructionTheme.inkSecondary.getRed(&secondaryR, green: &secondaryG, blue: &secondaryB, alpha: &secondaryA))
        #expect(ConstructionTheme.cardFill.getRed(&cardR, green: &cardG, blue: &cardB, alpha: &cardA))
        #expect(cardA >= 0.99)
        #expect(inkR + inkG + inkB < 0.5)
        #expect(secondaryR + secondaryG + secondaryB < 1.0)
        #expect(cardR + cardG + cardB > 2.5)
    }

    @Test func readableNavigationBarAppearanceUsesOpaqueCardFillAndInkTitle() {
        let appearance = ConstructionTheme.makeReadableNavigationBarAppearance()

        var cardR: CGFloat = 0, cardG: CGFloat = 0, cardB: CGFloat = 0, cardA: CGFloat = 0
        #expect(appearance.backgroundColor?.getRed(&cardR, green: &cardG, blue: &cardB, alpha: &cardA) == true)
        #expect(cardA >= 0.99)
        #expect(cardR + cardG + cardB > 2.5)
        #expect(appearance.backgroundEffect == nil)

        let titleColor = appearance.titleTextAttributes[.foregroundColor] as? UIColor
        var titleR: CGFloat = 0, titleG: CGFloat = 0, titleB: CGFloat = 0, titleA: CGFloat = 0
        #expect(titleColor?.getRed(&titleR, green: &titleG, blue: &titleB, alpha: &titleA) == true)
        #expect(titleR + titleG + titleB < 0.5)

        let titleFont = appearance.titleTextAttributes[.font] as? UIFont
        #expect(titleFont != nil)
        #expect((titleFont?.pointSize ?? 0) > 0)
    }

    @Test func menuTitleFontIsBoldDynamicType() {
        let font = ConstructionTheme.menuTitleFont()
        #expect(font.pointSize >= UIFont.preferredFont(forTextStyle: .title2).pointSize - 0.5)
        let traits = font.fontDescriptor.object(forKey: .traits) as? [UIFontDescriptor.TraitKey: Any]
        let weight = traits?[.weight] as? CGFloat ?? 0
        #expect(weight >= UIFont.Weight.bold.rawValue - 0.05)
    }
}
