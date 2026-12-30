//
//  SpecialViewController.swift
//  Hammer + Nail
//
//  The Special tab: one card per feature, in registry order.
//

import UIKit

final class SpecialViewController: PageViewController {
    private var column = UIStackView()
    private var cards: [SpecialCard: UIView] = [:]
    /// Text of what each card currently shows. A card is rebuilt only when this changes.
    private var signatures: [SpecialCard: String] = [:]
    private var order: [SpecialCard] = []
    private var petMessage: String?

    override func viewDidLoad() {
        super.viewDidLoad()
        column = installPageColumn(in: view, spacing: DesignSpacing.sm)
        refresh()
    }

    override func refresh() {
        guard isViewLoaded else { return }
        let visible = SpecialCard.visible(in: model.state)
        if visible != order {
            for card in order where !visible.contains(card) {
                cards.removeValue(forKey: card)?.removeFromSuperview()
                signatures[card] = nil
            }
            order = visible
        }
        for (index, card) in visible.enumerated() {
            let signature = self.signature(of: card)
            guard signatures[card] != signature else { continue }
            signatures[card] = signature
            cards[card]?.removeFromSuperview()
            let view = makeCard(card)
            view.accessibilityIdentifier = "special.\(card.rawValue)"
            cards[card] = view
            column.insertArrangedSubview(view, at: index)
        }
    }

    private func changed() {
        host.gameDidChange()
        refresh()
    }

    private func signature(of card: SpecialCard) -> String {
        let state = model.state
        switch card {
        case .legacy:
            return "\(state.totalBlueprintsEarned)|\(state.blueprints)|\(state.renovationCount)|\(model.renovationPreview?.blueprintsToEarn ?? -1)|\(ProgressionReveal.isVeteran(state))|\(min(state.currentJobIndex, GameCatalog.jobs.count))"
        case .switches:
            return "\(model.owns(.powerSwings))\(model.owns(.nightShift))|\(state.powerSwingsOn)|\(Int(state.powerCharges))|\(PowerSwings.cap(state: state))|\(PowerSwings.multiplier(state: state))|\(state.nightShiftOn)"
        case .dog:
            let owned = ShopDog.nextTraining(level: state.dogLevel).map { state.helperCounts[$0.helperID] ?? 0 } ?? 0
            return "\(state.dogLevel)|\(state.dogTrick?.rawValue ?? "")|\(owned)|\(model.canFetch())|\(model.owns(.fetch))|\(petMessage ?? "")"
        case .season:
            let costs = Season.allCases.map { state.builderBucks >= model.seasonSwitchCost(to: $0) ? "y" : "n" }.joined()
            return "\(state.activeSeason?.rawValue ?? "")|\(costs)|\(model.seasonSwitchCost(to: nextSeason))|\(model.owns(.peakSeason))"
        case .quickButtons:
            let owned = QuickButton.allCases.filter { model.owns($0.requiredNode) }.map(\.rawValue).joined(separator: ",")
            return owned + "|" + PlayerFeedbackPreferences.quickButtons.map(\.rawValue).joined(separator: ",")
        case .look:
            return "\(model.owns(.freshPaint))\(model.owns(.fineFinishes))|\(PlayerFeedbackPreferences.wallColor)|\(PlayerFeedbackPreferences.sawdustColor)"
        }
    }

    private func makeCard(_ card: SpecialCard) -> UIView {
        switch card {
        case .legacy: return makeLegacyCard()
        case .switches: return makeSwitchesCard()
        case .dog: return makeDogCard()
        case .season: return makeSeasonCard()
        case .quickButtons: return makeQuickButtonsCard()
        case .look: return makeLookCard()
        }
    }

    // MARK: Legacy

    private func makeLegacyCard() -> UIView {
        let state = model.state
        let card = PageCard(title: "Legacy", art: .renovated, detail: BlueprintCopy.oneLiner, isBlueprint: true)
        let next = model.renovationPreview
        let stats = makeGrid([
            Phase3Chrome.makeStatTile(title: "Blueprints earned", value: ShortNumberFormatter.string(state.totalBlueprintsEarned)),
            Phase3Chrome.makeStatTile(title: "Boost", value: BlueprintCopy.boostLabel(multiplier: model.blueprintMultiplier)),
            Phase3Chrome.makeStatTile(title: "To spend", value: ShortNumberFormatter.string(state.blueprints)),
        ], columns: 3)
        card.add(stats)

        let gain: String
        if let next {
            gain = "Renovate now for +\(next.blueprintsToEarn) Blueprint\(next.blueprintsToEarn == 1 ? "" : "s"): \(BlueprintCopy.boostRange(from: next.currentMultiplier, to: next.resultingMultiplier).replacingOccurrences(of: "  ", with: " "))"
        } else {
            let done = min(state.currentJobIndex, GameCatalog.jobs.count)
            gain = "Finish every job up to \(StoreCopy.renovationUnlockJobName) to renovate. \(done) of \(GameCatalog.jobs.count) done."
        }
        card.add(DesignChrome.makeLabel(gain, font: DesignTypography.subheadlineBold(), color: Phase3Chrome.blueprintInk))

        let renovate = DesignChrome.makeButton(next == nil ? .pillUnavailable : .primary, title: "Renovate", image: DesignArt.icon(next == nil ? .lock : .house, size: 24))
        renovate.isEnabled = next != nil
        renovate.accessibilityIdentifier = "renovationReviewButton"
        renovate.accessibilityHint = "Shows what you gain, what resets, and what you keep"
        renovate.addAction(UIAction { [weak self] _ in self?.host.openRenovation() }, for: .touchUpInside)
        let tree = DesignChrome.makeButton(.secondary, title: "Blueprint tree", image: DesignArt.icon(.sparkle, size: 24))
        tree.accessibilityIdentifier = "openSkillTree"
        tree.addAction(UIAction { [weak self] _ in self?.host.openSkillTree() }, for: .touchUpInside)
        card.add(makeGrid([renovate, tree], columns: 2))
        return card
    }

    // MARK: Switches

    private func makeSwitchesCard() -> UIView {
        let state = model.state
        let card = PageCard(title: "Switches", art: .foremanRush)
        if model.owns(.powerSwings) {
            let charges = Int(state.powerCharges)
            card.add(makeSwitchRow(
                title: "Power Swings",
                detail: "×\(PowerSwings.multiplier(state: state)) nails, one charge per swing. \(charges)/\(PowerSwings.cap(state: state)) charges.",
                isOn: state.powerSwingsOn,
                isEnabled: state.powerSwingsOn || charges > 0,
                identifier: "switch.powerSwings"
            ) { [weak self] in self?.model.togglePowerSwings() })
        }
        if model.owns(.nightShift) {
            card.add(makeSwitchRow(
                title: "Night Shift",
                detail: "Helpers work 50% faster, but Golden Nails stay home.",
                isOn: state.nightShiftOn,
                isEnabled: true,
                identifier: "switch.nightShift"
            ) { [weak self] in self?.model.toggleNightShift() })
        }
        return card
    }

    private func makeSwitchRow(title: String, detail: String, isOn: Bool, isEnabled: Bool, identifier: String, toggle: @escaping () -> Void) -> UIView {
        let control = UISwitch()
        control.isOn = isOn
        control.isEnabled = isEnabled
        control.onTintColor = DesignPalette.sage
        control.accessibilityLabel = title
        control.accessibilityIdentifier = identifier
        control.accessibilityHint = detail
        control.setContentHuggingPriority(.required, for: .horizontal)
        control.addAction(UIAction { [weak self] _ in
            toggle()
            self?.changed()
        }, for: .valueChanged)
        let text = UIStackView(arrangedSubviews: [
            DesignChrome.makeLabel(title, font: DesignTypography.headline()),
            DesignChrome.makeLabel(detail, font: DesignTypography.footnote(), color: DesignPalette.walnutSoft),
        ])
        text.axis = .vertical
        let row = UIStackView(arrangedSubviews: [text, control])
        row.alignment = .center
        row.spacing = DesignSpacing.sm
        return row
    }

    // MARK: Shop Dog

    private func makeDogCard() -> UIView {
        let state = model.state
        let level = state.dogLevel
        let bonus = Int((Double(level) * ShopDog.bonusPerLevel * 100).rounded())
        let card = PageCard(
            title: "\(ShopDog.name) the Shop Dog",
            art: .shopDog,
            detail: "Level \(level)/\(ShopDog.maxLevel). +\(bonus)% to everything."
        )

        let pet = DesignChrome.makeButton(.primary, title: model.canFetch() ? "Pet (\(ShopDog.name) has something!)" : "Pet", image: DesignArt.icon(.heart, size: 24))
        pet.accessibilityIdentifier = "dog.pet"
        pet.addAction(UIAction { [weak self] _ in self?.pet() }, for: .touchUpInside)
        card.add(pet)
        if let petMessage {
            card.add(DesignChrome.makeLabel(petMessage, font: DesignTypography.callout(), color: DesignPalette.walnutSoft, alignment: .center))
        }

        let known = ShopDog.knownTricks(level: level)
        if !known.isEmpty {
            card.add(DesignChrome.makeLabel("Active trick: \(state.dogTrick?.effect ?? "none")", font: DesignTypography.footnoteSemibold(), color: DesignPalette.walnutSoft))
            card.add(makeGrid(known.map { trick in
                makeChoiceButton(title: trick.title, isSelected: trick == state.dogTrick, identifier: "dog.trick.\(trick.rawValue)") { [weak self] in
                    self?.model.setDogTrick(trick)
                    self?.changed()
                }
            }, columns: 3))
        }

        if let next = ShopDog.nextTraining(level: level), let helper = GameCatalog.helper(id: next.helperID) {
            let owned = state.helperCounts[next.helperID] ?? 0
            card.add(DesignChrome.makeLabel(
                "Next trick: \(next.teaches.title). \(next.teaches.effect).\n\(next.count)× \(helper.name) leave the crew to train \(ShopDog.name) (you have \(owned)).",
                font: DesignTypography.footnote(), color: DesignPalette.walnutSoft
            ))
            let train = DesignChrome.makeButton(owned >= next.count ? .success : .pillUnavailable, title: "Teach \(next.teaches.title)")
            train.isEnabled = owned >= next.count
            train.accessibilityIdentifier = "dog.train"
            train.addAction(UIAction { [weak self] _ in self?.confirmTraining(next, helperName: helper.name) }, for: .touchUpInside)
            card.add(train)
        } else {
            card.add(DesignChrome.makeLabel("\(ShopDog.name) knows every trick.", font: DesignTypography.footnoteSemibold(), color: DesignPalette.sageInk))
        }
        return card
    }

    private func pet() {
        if model.petDog() != nil {
            petMessage = "\(ShopDog.name) dug up a Golden Nail! It's waiting on the Build tab."
            host.gameDidChange()
            host.select(.build)
        } else {
            petMessage = ShopDog.reactions.filter { $0 != petMessage }.randomElement()
        }
        HammerFeedbackPlayer.shared.playHit(perfect: true)
        refresh()
    }

    private func confirmTraining(_ training: DogTraining, helperName: String) {
        showInfo(
            title: "Teach \(training.teaches.title)?",
            message: "\(training.count)× \(helperName) leave your crew. You can hire more.",
            actions: [UIAlertAction(title: "Teach", style: .default) { [weak self] _ in
                guard let self else { return }
                let result = self.model.trainDog()
                self.petMessage = result.message
                self.changed()
            }]
        )
    }

    // MARK: Season

    private var nextSeason: Season {
        Season.allCases.first { $0 != model.state.activeSeason } ?? .spring
    }

    private func makeSeasonCard() -> UIView {
        let active = model.state.activeSeason
        let doubled = model.owns(.peakSeason)
        let card = PageCard(title: "Season", art: .job(jobID: "treehouse"), detail: active.map { "\($0.title): \($0.effect(doubled: doubled))." } ?? "Pick a season for your jobsite.")
        for season in Season.allCases {
            let cost = model.seasonSwitchCost(to: season)
            let price = cost > 0 && season != active ? " · \(ShortNumberFormatter.string(cost))" : ""
            card.add(makeChoiceButton(
                title: "\(season.title)\(price)\n\(season.effect(doubled: doubled))",
                isSelected: season == active,
                isEnabled: season == active || model.state.builderBucks >= cost,
                identifier: "season.\(season.rawValue)"
            ) { [weak self] in
                guard let self else { return }
                // Tapping the running season ends it.
                self.model.setSeason(season == self.model.state.activeSeason ? nil : season)
                self.changed()
            })
        }
        return card
    }

    // MARK: Quick buttons

    private func makeQuickButtonsCard() -> UIView {
        let card = PageCard(title: "Quick Buttons", detail: "Pick which shortcuts sit on the Build screen.")
        let pinned = PlayerFeedbackPreferences.quickButtons
        let owned = QuickButton.allCases.filter { model.owns($0.requiredNode) }
        card.add(makeGrid(owned.map { item in
            makeChoiceButton(title: item.title, isSelected: pinned.contains(item), identifier: "pin.\(item.rawValue)") { [weak self] in
                var next = PlayerFeedbackPreferences.quickButtons
                if let index = next.firstIndex(of: item) { next.remove(at: index) } else { next.append(item) }
                PlayerFeedbackPreferences.quickButtons = next
                self?.host.applyLook()
                self?.refresh()
            }
        }, columns: 2))
        return card
    }

    // MARK: Look

    private func makeLookCard() -> UIView {
        let card = PageCard(title: "Customize", detail: "Purely for looks.")
        let hammer = DesignChrome.makeButton(.secondary, title: "Hammer", image: DesignArt.icon(.hammer, size: 24))
        hammer.accessibilityIdentifier = "customize.hammer"
        hammer.addAction(UIAction { [weak self] _ in self?.host.openCustomize() }, for: .touchUpInside)
        let finishes = DesignChrome.makeButton(.secondary, title: "Nails & boards", image: DesignArt.icon(.palette, size: 24))
        finishes.addAction(UIAction { [weak self] _ in self?.host.openCosmeticPicker() }, for: .touchUpInside)
        card.add(makeGrid([hammer, finishes], columns: 2))

        let walls = WallColor.allCases.filter { isUnlocked($0.requiredNode) }
        if walls.count > 1 {
            card.add(DesignChrome.makeLabel("Wall color", font: DesignTypography.footnoteSemibold(), color: DesignPalette.walnutSoft))
            card.add(makeGrid(walls.map { wall in
                makeChoiceButton(title: wall.title, isSelected: wall == PlayerFeedbackPreferences.wallColor, identifier: "wall.\(wall.rawValue)") { [weak self] in
                    PlayerFeedbackPreferences.wallColor = wall
                    self?.host.applyLook()
                    self?.refresh()
                }
            }, columns: 3))
        }
        let piles = SawdustColor.allCases.filter { isUnlocked($0.requiredNode) }
        if piles.count > 1 {
            card.add(DesignChrome.makeLabel("Sawdust color", font: DesignTypography.footnoteSemibold(), color: DesignPalette.walnutSoft))
            card.add(makeGrid(piles.map { pile in
                makeChoiceButton(title: pile.title, isSelected: pile == PlayerFeedbackPreferences.sawdustColor, identifier: "sawdust.\(pile.rawValue)") { [weak self] in
                    PlayerFeedbackPreferences.sawdustColor = pile
                    self?.host.applyLook()
                    self?.refresh()
                }
            }, columns: 2))
        }
        if walls.count < WallColor.allCases.count {
            card.add(DesignChrome.makeLabel("More colors unlock on the Blueprint tree.", font: DesignTypography.footnote(), color: DesignPalette.walnutSoft))
        }
        return card
    }

    private func isUnlocked(_ node: SkillNodeID?) -> Bool {
        node.map { model.owns($0) } ?? true
    }
}
