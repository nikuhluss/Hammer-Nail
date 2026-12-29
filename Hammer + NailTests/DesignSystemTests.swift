import Foundation
import Testing
import UIKit
@testable import HammerAndNail

struct DesignSystemTests {

    @Test func settingsSectionsFollowProfessionalOrder() {
        let order = SettingsSectionID.displayOrder
        #expect(order == [
            .soundAndHaptics,
            .hammerSide,
            .gameCenter,
            .iCloud,
            .purchases,
            .about
        ])
        // Game Center stays above Purchases; About/Legal is last.
        let gameCenter = order.firstIndex(of: .gameCenter)!
        let purchases = order.firstIndex(of: .purchases)!
        let about = order.firstIndex(of: .about)!
        #expect(gameCenter < purchases)
        #expect(purchases < about)
        #expect(about == order.count - 1)
    }

    @Test func settingsAboutCopyKeepsCurrencyAndSupport() {
        #expect(SettingsAboutCopy.privacyTitle == "Privacy Policy")
        #expect(SettingsAboutCopy.restoreTitle == "Restore Purchases")
        #expect(SettingsAboutCopy.restoreNote.contains("Builder Bucks") == false)
        #expect(SettingsAboutCopy.restoreNote.contains("Pro Hammer"))
        #expect(SettingsAboutCopy.supportURL.host?.contains("github") == true)
        let version = SettingsAboutCopy.versionLine()
        #expect(version.hasPrefix("Version "))
        #expect(SettingsAboutCopy.creditsBody.contains("Builder Bucks"))
        #expect(SettingsAboutCopy.creditsBody.contains("Hammer!"))
    }

    @Test func roundedFontsUseRoundedDesign() {
        let fonts = [
            DesignTypography.headline(),
            DesignTypography.body(),
            DesignTypography.buttonPrimary(),
            DesignTypography.hudStat(),
            ConstructionTheme.yardTitleFont(),
            ConstructionTheme.menuTitleFont()
        ]
        for font in fonts {
            #expect(font.pointSize > 0)
            // SF Pro Rounded postscript / family names include "Rounded".
            let name = font.fontName.lowercased()
            let family = font.familyName.lowercased()
            #expect(name.contains("rounded") || family.contains("rounded"))
        }
    }

    @Test func softPaletteKeepsReadableInkOnCard() {
        let inkOnCard = DesignContrast.ratio(
            foreground: ConstructionTheme.ink,
            background: ConstructionTheme.cardFill
        )
        let secondaryOnCard = DesignContrast.ratio(
            foreground: ConstructionTheme.inkSecondary,
            background: ConstructionTheme.cardFill
        )
        #expect(inkOnCard >= 4.5)
        #expect(secondaryOnCard >= 4.5)

        var cardA: CGFloat = 0
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0
        #expect(ConstructionTheme.cardFill.getRed(&r, green: &g, blue: &b, alpha: &cardA))
        #expect(cardA >= 0.99)
    }

    @Test func primaryButtonColorsClearLargeTextAA() {
        let ratio = DesignContrast.ratio(
            foreground: DesignPalette.onAccent,
            background: ConstructionTheme.shopBuyFill
        )
        #expect(ratio >= 3.0)
    }

    @Test func spacingAndRadiusTokensArePositive() {
        #expect(DesignSpacing.xs < DesignSpacing.sm)
        #expect(DesignSpacing.sm < DesignSpacing.md)
        #expect(DesignSpacing.md < DesignSpacing.lg)
        #expect(DesignRadius.chip < DesignRadius.card)
        #expect(DesignRadius.card < DesignRadius.sheet)
        #expect(DesignStroke.hairline > 0)
        #expect(DesignStroke.soft >= DesignStroke.hairline)
    }

    @Test func softPadlockRendersNonEmptyImage() {
        let image = DesignArt.softPadlock(pointSize: 28)
        #expect(image.size.width >= 28)
        #expect(image.size.height >= 28)
        let twinkle = DesignArt.twinkle(pointSize: 16)
        #expect(twinkle.size.width >= 16)
    }

    @Test func yardAccessoryIncludesLockedState() {
        // Compile-time presence + soft padlock used for locked rows.
        let locked: YardAccessory = .locked
        switch locked {
        case .locked: break
        default: Issue.record("Expected .locked accessory")
        }
    }
}
