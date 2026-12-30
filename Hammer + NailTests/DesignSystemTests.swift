import Foundation
import Testing
import UIKit
@testable import HammerAndNail

struct DesignSystemTests {

    @Test func settingsSectionsFollowProfessionalOrder() {
        let order = SettingsSectionID.displayOrder
        #expect(order == [.soundAndHaptics, .hammerSide, .gameCenter, .iCloud, .purchases])
        #expect(order.firstIndex(of: .gameCenter)! < order.firstIndex(of: .purchases)!)
        #expect(SettingsSectionID.iCloud.title == "iCloud")
    }

    @MainActor
    @Test func settingsScreenRendersSectionsInOrder() {
        let settings = SettingsViewController()
        settings.sections = SettingsSectionID.displayOrder + [.about]
        settings.loadViewIfNeeded()
        settings.view.frame = CGRect(x: 0, y: 0, width: 390, height: 844)
        settings.view.layoutIfNeeded()
        #expect(settings.renderedSections == SettingsSectionID.displayOrder + [.about])

        func find(_ id: String, in view: UIView) -> UIView? {
            if view.accessibilityIdentifier == id { return view }
            for sub in view.subviews {
                if let match = find(id, in: sub) { return match }
            }
            return nil
        }
        let ids = ["settings.gameCenter", "settings.restorePurchases", "settings.privacyPolicy", "settings.support", "settings.credits", "settings.version"]
        let tops = ids.compactMap { id in find(id, in: settings.view).map { $0.convert($0.bounds, to: settings.view).minY } }
        #expect(tops.count == ids.count)
        #expect(tops == tops.sorted())
        #expect(Set(tops).count == ids.count)
    }

    @Test func settingsCopyUsesBuilderBucks() {
        #expect(SettingsAboutCopy.privacyTitle == "Privacy Policy")
        #expect(SettingsAboutCopy.restoreTitle == "Restore Purchases")
        #expect(SettingsAboutCopy.restoreNote.contains("Builder Bucks"))
        #expect(SettingsAboutCopy.versionLine().hasPrefix("Version "))
        #expect(!SettingsAboutCopy.supportSections.isEmpty)
        #expect(!SettingsAboutCopy.creditsSections.isEmpty)
        let privacy = AppLegal.privacySections
        #expect(privacy.count > 3)
        #expect(privacy.allSatisfy { !$0.body.isEmpty })
    }

    @Test func roundedFontsFollowDynamicType() {
        let fonts = [
            DesignTypography.headline(),
            DesignTypography.body(),
            DesignTypography.buttonPrimary(),
            DesignTypography.hudStat(),
            ConstructionTheme.yardTitleFont(),
            ConstructionTheme.menuTitleFont()
        ]
        for font in fonts {
            #expect((font.fontName + font.familyName).lowercased().contains("rounded"))
        }
        func size(_ category: UIContentSizeCategory, max: CGFloat? = nil) -> CGFloat {
            DesignTypography.scaled(size: 17, weight: .bold, maximumPointSize: max, compatibleWith: UITraitCollection(preferredContentSizeCategory: category)).pointSize
        }
        #expect(size(.accessibilityLarge) > size(.large))
        #expect(size(.accessibilityExtraExtraExtraLarge, max: 30) <= 30.5)
    }

    @Test func textColorsMeetWCAGAA() {
        typealias P = DesignPalette
        let surfaces = [P.cream, P.card, P.parchment, P.honeyWash, P.orangeWash, P.blueprintWash, P.sageWash]
        for ink in [P.walnut, P.walnutSoft, P.walnutMuted, P.orangeInk, P.sageInk, P.blueprint] {
            for surface in surfaces {
                #expect(DesignContrast.ratio(foreground: ink, background: surface) >= 4.5)
            }
        }
        let styles: [DesignButtonStyle] = [.primary, .secondary, .blueprint, .success, .quiet, .pill, .pillUnavailable, .pillSuccess]
        for style in styles {
            #expect(DesignContrast.ratio(foreground: style.ink, background: style.fill) >= 4.5)
        }
        for ink in [Phase3Chrome.blueprintInk, Phase3Chrome.brassLight, P.hex(0xDCE8F6)] {
            #expect(DesignContrast.ratio(foreground: ink, background: Phase3Chrome.blueprintNavy) >= 4.5)
        }
        #expect(DesignContrast.ratio(foreground: P.onAccent, background: Phase3Chrome.stampFill) >= 4.5)
    }

    @MainActor
    @Test func buttonsAndCardsUseSharedChrome() {
        let button = DesignChrome.makeButton(.primary, title: "Go")
        DesignChrome.styleButton(button, .secondary, title: "Go")
        #expect(button.constraints.filter { $0.identifier == "design.minHeight" }.count == 1)
        #expect(button.configuration?.background.backgroundColor == DesignPalette.honey)

        let card = UIView()
        DesignChrome.styleCard(card)
        DesignChrome.addStitchBorder(to: card)
        DesignChrome.addStitchBorder(to: card)
        #expect(card.layer.cornerCurve == .continuous)
        #expect(card.subviews.count == 1)
    }

    @Test func spacingAndRadiusTokensAscend() {
        #expect(DesignSpacing.xs < DesignSpacing.sm)
        #expect(DesignSpacing.sm < DesignSpacing.md)
        #expect(DesignSpacing.md < DesignSpacing.lg)
        #expect(DesignRadius.chip < DesignRadius.button)
        #expect(DesignRadius.button < DesignRadius.card)
        #expect(DesignRadius.card < DesignRadius.sheet)
    }

    @Test func everyDoodleAssetLoads() {
        for doodle in DesignDoodle.allCases {
            #expect(UIImage(named: doodle.assetName) != nil, "Missing \(doodle.assetName)")
        }
        #expect(DesignArt.softPadlock(pointSize: 28).size == CGSize(width: 28, height: 28))
    }
}
