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

    /// Friendly “how much faster” line from the Blueprint boost alone.
    var productionFasterDescription: String {
        let before = max(currentMultiplier, 0.01)
        let ratio = resultingMultiplier / before
        if ratio >= 1.95 {
            return "About \(String(format: "%.0f", ratio))× faster forever"
        }
        if abs(ratio - 1.0) < 0.01 {
            return "Same boost — still permanent"
        }
        let pctGain = Int(((ratio - 1.0) * 100).rounded())
        return "About \(pctGain)% faster forever"
    }

    var beforeAfterHeadline: String {
        "\(currentMultiplierPercent)% → \(resultingMultiplierPercent)%"
    }

    var blueprintsGainLine: String {
        "+\(blueprintsToEarn) Blueprints (\(currentUnspentBlueprints) → \(resultingUnspentBlueprints))"
    }

    static let pitchLine = "Blueprints = permanent boost. Renovate to cash them in."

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
            return RenovationTimingHint(kind: .strong, text: "Great first renovation.")
        }
        // Every finished board pays at least 11, so judge the relative gain.
        if ratio >= 1.45 {
            return RenovationTimingHint(kind: .strong, text: "Strong boost — renovate now.")
        }
        if ratio >= 1.2 {
            return RenovationTimingHint(kind: .fair, text: "Solid boost — good time.")
        }
        return RenovationTimingHint(kind: .early, text: "Smaller boost — or keep building.")
    }

    // MARK: - Lists (accurate to GameModel.performBlueprintRenovation)

    static func resetItems() -> [RenovationListItem] {
        [
            RenovationListItem(symbolName: "list.bullet.clipboard", title: "Jobs & Work Orders"),
            RenovationListItem(symbolName: "person.3", title: "Hired helpers"),
            RenovationListItem(symbolName: "dollarsign.circle", title: "Earned Builder Bucks"),
            RenovationListItem(symbolName: "hammer", title: "This-run nails"),
        ]
    }

    static func keepItems(purchasedBuilderBucks: Int, starterToolboxBucks: Int) -> [RenovationListItem] {
        var items: [RenovationListItem] = [
            RenovationListItem(symbolName: "hand.raised.fill", title: "Handles"),
            RenovationListItem(symbolName: "star.circle.fill", title: "Perks & Blueprints"),
            RenovationListItem(symbolName: "person.line.dotted.person.fill", title: "Synergies"),
            RenovationListItem(symbolName: "paintpalette.fill", title: "Colors & finishes"),
            RenovationListItem(symbolName: "trophy.fill", title: "Trophies & Marks"),
            RenovationListItem(symbolName: "bolt.badge.checkmark.fill", title: "Pro Hammer"),
            RenovationListItem(symbolName: "sum", title: "Lifetime nails"),
        ]
        if purchasedBuilderBucks > 0 {
            items.insert(
                RenovationListItem(
                    symbolName: "shippingbox.fill",
                    title: "Bought · \(ShortNumberFormatter.string(purchasedBuilderBucks))"
                ),
                at: 0
            )
        }
        if starterToolboxBucks > 0 {
            items.append(
                RenovationListItem(
                    symbolName: "toolbox.fill",
                    title: "Toolbox +\(ShortNumberFormatter.string(starterToolboxBucks))"
                )
            )
        }
        return items
    }

    private static func secondConfirmBody(preview: BlueprintRenovationPreview, purchasedBuilderBucks: Int) -> String {
        var lines = [
            "+\(preview.blueprintsToEarn) Blueprints. Restart at Hang a Picture Frame.",
            "Helpers, jobs, and earned Builder Bucks reset.",
        ]
        if purchasedBuilderBucks > 0 {
            lines.append(
                "\(ShortNumberFormatter.spoken(purchasedBuilderBucks)) purchased Builder Bucks stay."
            )
        }
        lines.append("This can’t be undone.")
        return lines.joined(separator: "\n")
    }
}

extension YardRowCopy {
    /// Short Yard-row blurb — pitch + before/after. Full lists live on RenovationConfirmViewController.
    static func renovationYardDetail(_ summary: RenovationSummary) -> String {
        // Long pitch/timing live on the confirm screen / long-press; card stays numeric.
        BlueprintCopy.oneLiner
    }

    static func renovationConfirmButtonTitle() -> String {
        RenovationSummary.confirmTitle
    }
}
