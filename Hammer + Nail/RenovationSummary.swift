//
//  RenovationSummary.swift
//  Hammer + Nail
//
//  Plain-language Blueprint Renovation (prestige) summary —
//  pitch, boost before→after, readiness badge, KEEP / RESET lists.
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

    /// Boost line used everywhere: `Boost  +140% → +250%`.
    var beforeAfterHeadline: String {
        BlueprintCopy.boostRange(from: currentMultiplier, to: resultingMultiplier)
    }

    /// Small gain chip, e.g. `+11`.
    var blueprintsGainLine: String {
        BlueprintCopy.gainChip(count: blueprintsToEarn)
    }

    static let pitchLine = BlueprintCopy.oneLiner

    static let confirmTitle = "Renovate"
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

    // MARK: - Timing / readiness

    static func timingHint(
        blueprintsToEarn: Int,
        currentMultiplier: Double,
        resultingMultiplier: Double,
        renovationCount: Int
    ) -> RenovationTimingHint {
        let ratio = resultingMultiplier / max(currentMultiplier, 0.01)
        if renovationCount == 0 {
            return RenovationTimingHint(kind: .strong, text: "Great time!")
        }
        if ratio >= 1.45 {
            return RenovationTimingHint(kind: .strong, text: "Great time!")
        }
        if ratio >= 1.2 {
            return RenovationTimingHint(kind: .fair, text: "Good time")
        }
        return RenovationTimingHint(kind: .early, text: "Wait a bit")
    }

    // MARK: - Lists (accurate to GameModel.performBlueprintRenovation)
    // Titles stay 1–3 words for the compact icon rows.

    static func resetItems() -> [RenovationListItem] {
        [
            RenovationListItem(symbolName: "list.bullet.clipboard", title: "Jobs"),
            RenovationListItem(symbolName: "person.3", title: "Helpers"),
            RenovationListItem(symbolName: "dollarsign.circle", title: "Earned bucks"),
            RenovationListItem(symbolName: "hammer", title: "Run nails"),
        ]
    }

    static func keepItems(purchasedBuilderBucks: Int, starterToolboxBucks: Int) -> [RenovationListItem] {
        var items: [RenovationListItem] = [
            RenovationListItem(symbolName: "hand.raised.fill", title: "Handles"),
            RenovationListItem(symbolName: "star.circle.fill", title: "Perks"),
            RenovationListItem(symbolName: "person.line.dotted.person.fill", title: "Synergies"),
            RenovationListItem(symbolName: "paintpalette.fill", title: "Looks"),
            RenovationListItem(symbolName: "trophy.fill", title: "Trophies"),
            RenovationListItem(symbolName: "bolt.badge.checkmark.fill", title: "Pro"),
            RenovationListItem(symbolName: "sum", title: "All nails"),
        ]
        if purchasedBuilderBucks > 0 {
            items.insert(
                RenovationListItem(
                    symbolName: "shippingbox.fill",
                    title: "Bought \(ShortNumberFormatter.string(purchasedBuilderBucks))"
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
    /// Short Yard-row blurb — pitch. Full lists live on RenovationConfirmViewController.
    static func renovationYardDetail(_ summary: RenovationSummary) -> String {
        BlueprintCopy.oneLiner
    }

    static func renovationConfirmButtonTitle() -> String {
        RenovationSummary.confirmTitle
    }
}
