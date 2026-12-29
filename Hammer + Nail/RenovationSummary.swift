//
//  RenovationSummary.swift
//  Hammer + Nail
//
//  Plain-language Blueprint Renovation (prestige) summary —
//  pitch, before→after numbers, timing hint, KEEP / RESET lists.
//  Pure model for unit tests; UI lives in RenovationConfirmViewController.
//

import Foundation

struct RenovationListItem: Equatable {
    let symbolName: String
    let title: String
}

enum RenovationTimingKind: Equatable {
    case strong
    case fair
    case early
}

struct RenovationTimingHint: Equatable {
    let kind: RenovationTimingKind
    let text: String
}

struct RenovationSummary: Equatable {
    let pitch: String
    let blueprintsToEarn: Int
    let currentUnspentBlueprints: Int
    let resultingUnspentBlueprints: Int
    let currentMultiplier: Double
    let resultingMultiplier: Double
    let bonusPerBlueprintPercent: Int
    let lifetimeBlueprintsBefore: Int
    let lifetimeBlueprintsAfter: Int
    let purchasedBuilderBucksKept: Int
    let starterToolboxBucks: Int
    let timingHint: RenovationTimingHint
    let resets: [RenovationListItem]
    let keeps: [RenovationListItem]
    let confirmButtonTitle: String
    let secondConfirmTitle: String
    let secondConfirmMessage: String

    var currentMultiplierPercent: Int {
        Int((currentMultiplier * 100).rounded())
    }

    var resultingMultiplierPercent: Int {
        Int((resultingMultiplier * 100).rounded())
    }

    /// Friendly “how much faster” line from the Blueprint production bonus alone.
    var productionFasterDescription: String {
        let before = max(currentMultiplier, 0.01)
        let ratio = resultingMultiplier / before
        if ratio >= 1.95 {
            return "About \(String(format: "%.0f", ratio))× faster Blueprint earning forever"
        }
        if abs(ratio - 1.0) < 0.01 {
            return "Same Blueprint bonus — still earns permanent Blueprints"
        }
        let pctGain = Int(((ratio - 1.0) * 100).rounded())
        return "About \(pctGain)% faster Blueprint earning forever"
    }

    var beforeAfterHeadline: String {
        "\(currentMultiplierPercent)% → \(resultingMultiplierPercent)% production"
    }

    var blueprintsGainLine: String {
        "+\(blueprintsToEarn) Blueprints (\(currentUnspentBlueprints) → \(resultingUnspentBlueprints) unspent)"
    }

    static let pitchLine = "Start a fresh job site — build faster forever."

    static let confirmTitle = "Renovate & build faster"
    static let secondConfirmAlertTitle = "Confirm Renovation?"

    static func make(
        preview: BlueprintRenovationPreview,
        purchasedBuilderBucks: Int,
        lifetimeBlueprintsEarned: Int,
        starterToolboxRank: Int,
        renovationCount: Int
    ) -> RenovationSummary {
        let pct = Int((GameCatalog.blueprintBonusPerBlueprint * 100).rounded())
        let lifetimeBefore = max(lifetimeBlueprintsEarned, preview.currentBlueprints)
        let lifetimeAfter = lifetimeBefore + preview.blueprintsToEarn
        let toolbox = Phase3Catalog.starterToolboxBuilderBucks(rank: starterToolboxRank)

        return RenovationSummary(
            pitch: pitchLine,
            blueprintsToEarn: preview.blueprintsToEarn,
            currentUnspentBlueprints: preview.currentBlueprints,
            resultingUnspentBlueprints: preview.resultingBlueprints,
            currentMultiplier: preview.currentMultiplier,
            resultingMultiplier: preview.resultingMultiplier,
            bonusPerBlueprintPercent: pct,
            lifetimeBlueprintsBefore: lifetimeBefore,
            lifetimeBlueprintsAfter: lifetimeAfter,
            purchasedBuilderBucksKept: max(0, purchasedBuilderBucks),
            starterToolboxBucks: toolbox,
            timingHint: timingHint(
                blueprintsToEarn: preview.blueprintsToEarn,
                currentMultiplier: preview.currentMultiplier,
                resultingMultiplier: preview.resultingMultiplier,
                renovationCount: renovationCount
            ),
            resets: resetItems(),
            keeps: keepItems(purchasedBuilderBucks: purchasedBuilderBucks, starterToolboxBucks: toolbox),
            confirmButtonTitle: confirmTitle,
            secondConfirmTitle: secondConfirmAlertTitle,
            secondConfirmMessage: secondConfirmBody(preview: preview, purchasedBuilderBucks: purchasedBuilderBucks)
        )
    }

    static func make(from model: GameModel) -> RenovationSummary? {
        guard let preview = model.renovationPreview else { return nil }
        return make(
            preview: preview,
            purchasedBuilderBucks: model.state.purchasedBuilderBucks,
            lifetimeBlueprintsEarned: model.state.totalBlueprintsEarned,
            starterToolboxRank: model.blueprintPerkRank(.starterToolbox),
            renovationCount: model.state.renovationCount
        )
    }

    // MARK: - Timing

    static func timingHint(
        blueprintsToEarn: Int,
        currentMultiplier: Double,
        resultingMultiplier: Double,
        renovationCount: Int
    ) -> RenovationTimingHint {
        let ratio = resultingMultiplier / max(currentMultiplier, 0.01)
        if renovationCount == 0 {
            return RenovationTimingHint(
                kind: .strong,
                text: "Great first renovation — lock in a permanent production boost."
            )
        }
        // Every finished board pays at least 11, so judge the relative gain.
        if ratio >= 1.45 {
            return RenovationTimingHint(
                kind: .strong,
                text: "Strong bonus this run — a great time to renovate."
            )
        }
        if ratio >= 1.2 {
            return RenovationTimingHint(
                kind: .fair,
                text: "Solid permanent bump — renovating now is a good call."
            )
        }
        return RenovationTimingHint(
            kind: .early,
            text: "Smaller bump this run — still permanent, or keep building for more Blueprints."
        )
    }

    // MARK: - Lists (accurate to GameModel.performBlueprintRenovation)

    static func resetItems() -> [RenovationListItem] {
        [
            RenovationListItem(symbolName: "list.bullet.clipboard", title: "Job progress & Work Orders"),
            RenovationListItem(symbolName: "person.3", title: "Hired helpers (crew leaves the site)"),
            RenovationListItem(symbolName: "dollarsign.circle", title: "Earned Builder Bucks"),
            RenovationListItem(symbolName: "hammer", title: "This-run nail count (lifetime nails stay)"),
        ]
    }

    static func keepItems(purchasedBuilderBucks: Int, starterToolboxBucks: Int) -> [RenovationListItem] {
        var items: [RenovationListItem] = [
            RenovationListItem(symbolName: "hand.raised.fill", title: "Handle upgrades"),
            RenovationListItem(symbolName: "star.circle.fill", title: "Blueprint Perks & unspent Blueprints"),
            RenovationListItem(symbolName: "person.line.dotted.person.fill", title: "Crew Synergies (effects idle until rehired)"),
            RenovationListItem(symbolName: "paintpalette.fill", title: "Hammer colors, Nail Finishes & Board Stains"),
            RenovationListItem(symbolName: "trophy.fill", title: "Workshop trophies & Craftsmanship Marks"),
            RenovationListItem(symbolName: "bolt.badge.checkmark.fill", title: "Pro Hammer (if owned)"),
            RenovationListItem(symbolName: "sum", title: "Lifetime nails & renovation count"),
        ]
        if purchasedBuilderBucks > 0 {
            items.insert(
                RenovationListItem(
                    symbolName: "shippingbox.fill",
                    title: "\(ShopProductCopy.formatExactCount(purchasedBuilderBucks)) unspent purchased Builder Bucks"
                ),
                at: 0
            )
        }
        if starterToolboxBucks > 0 {
            items.append(
                RenovationListItem(
                    symbolName: "toolbox.fill",
                    title: "Starter Toolbox: +\(ConstructionTheme.formatBucks(starterToolboxBucks)) Builder Bucks after reset"
                )
            )
        }
        return items
    }

    private static func secondConfirmBody(preview: BlueprintRenovationPreview, purchasedBuilderBucks: Int) -> String {
        var lines = [
            "You’ll earn +\(preview.blueprintsToEarn) Blueprints and restart at Hang a Picture Frame.",
            "Helpers, job progress, and earned Builder Bucks reset.",
        ]
        if purchasedBuilderBucks > 0 {
            lines.append(
                "Your \(ShopProductCopy.formatExactCount(purchasedBuilderBucks)) purchased Builder Bucks stay."
            )
        }
        lines.append("This can’t be undone.")
        return lines.joined(separator: "\n")
    }
}

extension YardRowCopy {
    /// Short Yard-row blurb — pitch + before/after. Full lists live on RenovationConfirmViewController.
    static func renovationYardDetail(_ summary: RenovationSummary) -> String {
        [
            summary.pitch,
            summary.blueprintsGainLine,
            summary.beforeAfterHeadline,
            summary.timingHint.text
        ].joined(separator: "\n")
    }

    static func renovationConfirmButtonTitle() -> String {
        RenovationSummary.confirmTitle
    }
}
