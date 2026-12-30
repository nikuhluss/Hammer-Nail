//
//  RenovateViewController.swift
//  Hammer + Nail
//
//  The Renovate tab: what a renovation is worth right now, and the Blueprint tree.
//

import UIKit

final class RenovateViewController: PageViewController {
    private let earnedLabel = DesignChrome.makeLabel(font: DesignTypography.rounded(.largeTitle, weight: .heavy, maximumPointSize: 44).withMonospacedDigits, color: Phase3Chrome.blueprintInk, alignment: .center)
    private let boostLabel = DesignChrome.makeLabel(font: DesignTypography.headline(), color: Phase3Chrome.blueprintInk, alignment: .center)
    private let nextLabel = DesignChrome.makeLabel(font: DesignTypography.footnoteSemibold(), color: Phase3Chrome.blueprintInk, alignment: .center)
    private let nextBar = UIProgressView(progressViewStyle: .default)
    private let renovateButton = UIButton(type: .system)
    private let treeButton = UIButton(type: .system)
    private let treeLabel = DesignChrome.makeLabel(font: DesignTypography.callout(), color: DesignPalette.walnutSoft)
    private var renovateReady: Bool?

    override func viewDidLoad() {
        super.viewDidLoad()
        let column = installPageColumn(in: view, spacing: DesignSpacing.sm)

        let renovate = PageCard(title: "Renovate", art: .renovated, detail: BlueprintCopy.oneLiner, isBlueprint: true)
        DesignChrome.styleProgressBar(nextBar, tint: DesignPalette.honey)
        nextBar.heightAnchor.constraint(equalToConstant: 10).isActive = true
        renovateButton.accessibilityIdentifier = "renovationReviewButton"
        renovateButton.accessibilityHint = "Shows what you gain, what resets, and what you keep"
        renovateButton.addAction(UIAction { [weak self] _ in self?.host.openRenovation() }, for: .touchUpInside)
        renovate.add(earnedLabel, boostLabel, nextBar, nextLabel, renovateButton)
        column.addArrangedSubview(renovate)

        let tree = PageCard(title: "Blueprint Tree", art: .yardPurchase(.perk), detail: "Spend Blueprints on perks you keep forever. Spending them never lowers your boost.")
        DesignChrome.styleButton(treeButton, .secondary, title: "Open the tree")
        treeButton.accessibilityIdentifier = "openSkillTree"
        treeButton.addAction(UIAction { [weak self] _ in self?.host.openSkillTree() }, for: .touchUpInside)
        tree.add(treeLabel, treeButton)
        column.addArrangedSubview(tree)
        refresh()
    }

    override func refresh() {
        guard isViewLoaded else { return }
        let state = model.state
        let earned = GameCatalog.blueprintsEarned(runNails: state.runNailsHammered)
        set(earnedLabel, "+\(ShortNumberFormatter.string(earned)) Blueprint\(earned == 1 ? "" : "s")")
        set(boostLabel, model.renovationPreview.map {
            BlueprintCopy.boostRange(from: $0.currentMultiplier, to: $0.resultingMultiplier)
        } ?? "Boost now: \(BlueprintCopy.boostLabel(multiplier: model.blueprintMultiplier))")

        let from = GameCatalog.runNails(forBlueprints: earned)
        let to = GameCatalog.runNails(forBlueprints: earned + 1)
        nextBar.progress = Float(state.runNailsHammered - from) / Float(max(1, to - from))
        set(nextLabel, "\(ShortNumberFormatter.string(max(0, to - state.runNailsHammered))) nails to the next Blueprint")

        if renovateReady != model.canRenovate {
            renovateReady = model.canRenovate
            DesignChrome.styleButton(renovateButton, model.canRenovate ? .primary : .pillUnavailable, title: "Renovate")
            renovateButton.isEnabled = model.canRenovate
        }
        set(treeLabel, "\(state.blueprints) Blueprint\(state.blueprints == 1 ? "" : "s") to spend")
    }

    private func set(_ label: UILabel, _ text: String) {
        if label.text != text { label.text = text }
    }
}
