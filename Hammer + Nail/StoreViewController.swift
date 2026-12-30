//
//  StoreViewController.swift
//  Hammer + Nail
//
//  The Store tab: crew, upgrades, and real-money supplies, with a footer
//  that stays put while the list scrolls.
//

import UIKit

/// Turns the game state into store rows. No views, so it can be tested on its own.
enum StoreRows {
    static func crew(model: GameModel, quantity: HelperBuyQuantity, selling: Bool) -> [StoreRowModel] {
        let state = model.state
        let visible = GameCatalog.helpers.prefix(ProgressionReveal.visibleHelperCount(state: state))
        var rows = visible.map { helper -> StoreRowModel in
            let owned = state.helperCounts[helper.id] ?? 0
            let total = model.helperTotalNailsPerSecond(id: helper.id)
            let each = owned > 0 ? total / Double(owned) : helper.nailsPerSecond * model.modifiers.crew
                * (model.modifiers.perHelper[helper.id] ?? 1) * model.productionMultiplier
            var row = StoreRowModel(
                id: helper.id,
                kind: selling ? .sell : .buy,
                icon: .art(.yardPurchase(.helper(id: helper.id))),
                title: helper.name,
                count: owned > 0 ? ShortNumberFormatter.string(owned) : nil,
                effect: StoreCopy.helperEffectLine(
                    eachPerSecond: each,
                    totalPerSecond: total,
                    owned: owned,
                    milestoneMultiplier: GameCatalog.crewMilestoneMultiplier(owned: owned)
                ),
                flavour: owned == 0 ? helper.blurb : "",
                progress: owned > 0 ? StoreCopy.helperMilestoneProgress(owned: owned) : nil
            )
            if selling {
                let quote = model.helperSellQuote(id: helper.id, quantity: quantity)
                row.isEnabled = quote.affordable
                row.price = quote.affordable ? "+\(ShortNumberFormatter.string(quote.totalCost))" : "–"
                row.spokenPrice = quote.affordable
                    ? StoreCopy.sellSpokenTitle(name: helper.name, quantity: quote.quantity, refund: quote.totalCost)
                    : "No \(helper.name) to sell"
            } else {
                let quote = model.helperBulkQuote(id: helper.id, buyQuantity: quantity)
                row.isEnabled = quote.affordable
                row.price = StoreCopy.helperBuyButtonTitle(quantity: quote.quantity, totalCost: quote.totalCost, buyQuantity: quantity)
                row.spokenPrice = StoreCopy.helperBuySpokenTitle(
                    name: helper.name, quantity: quote.quantity, totalCost: quote.totalCost,
                    buyQuantity: quantity, wallet: state.builderBucks
                )
            }
            return row
        }
        if !selling {
            rows += ProgressionReveal.silhouetteHelpers(state: state).map {
                StoreRowModel(
                    id: $0.id,
                    kind: .mystery,
                    icon: .silhouette(.yardPurchase(.helper(id: $0.id))),
                    title: "???",
                    effect: StoreCopy.lockedHelperHint(baseCost: $0.baseCost)
                )
            }
        }
        return rows
    }

    static func upgrades(model: GameModel) -> [StoreRowModel] {
        let wallet = model.state.builderBucks
        return model.availableUpgrades.map { item in
            let price = model.price(of: item)
            return StoreRowModel(
                id: item.id,
                icon: icon(for: item),
                title: item.name,
                effect: item.effectLine,
                flavour: item.flavour,
                price: StoreCopy.buyButtonTitle(cost: price),
                spokenPrice: StoreCopy.buySpokenTitle(itemName: item.name, cost: price, wallet: wallet),
                isEnabled: wallet >= price
            )
        }
    }

    static func icon(for item: StoreUpgradeItem) -> RowIcon {
        switch item {
        case .handle: return .art(.yardPurchase(.handle))
        case .synergy(let synergy): return .synergy(synergy.id)
        case .upgrade(let upgrade): return icon(for: upgrade)
        }
    }

    static func icon(for upgrade: UpgradeDefinition) -> RowIcon {
        switch upgrade.effect {
        case .helper(let id, _): return .art(.yardPurchase(.helper(id: id)))
        case .swing, .swingFromCrew: return .art(.yardPurchase(.handle))
        case .everything: return .art(.workshop)
        case .pride: return .art(.achievement)
        case .goldenInterval, .rushDuration: return .art(.goldenNail)
        }
    }
}

final class StoreViewController: PageViewController {
    private(set) var section: StoreSection = .crew

    private let sectionControl = UISegmentedControl(items: StoreSection.allCases.map(\.title))
    private let modeControl = UISegmentedControl(items: ["Buy", "Sell"])
    private let quantityControl = UISegmentedControl(items: HelperBuyQuantity.allCases.map(\.title))
    private let buyAllButton = UIButton(type: .system)
    private let crewList = StoreListView(emptyText: "")
    private let upgradeList = StoreListView(emptyText: "The shelf is empty. Hire more crew and keep hammering to unlock upgrades.")
    private lazy var supplies: ShopViewController = {
        let shop = ShopViewController()
        shop.storeManager = host.storeManager
        return shop
    }()
    private let content = UIView()
    private let crewControls = UIStackView()
    private var buyAllEnabled: Bool?

    override func viewDidLoad() {
        super.viewDidLoad()

        sectionControl.accessibilityLabel = "Store section"
        sectionControl.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            self.show(StoreSection(rawValue: self.sectionControl.selectedSegmentIndex) ?? .crew)
        }, for: .valueChanged)
        modeControl.selectedSegmentIndex = PlayerFeedbackPreferences.isSellingInStore ? 1 : 0
        modeControl.accessibilityLabel = "Buy or sell"
        modeControl.addAction(UIAction { [weak self] _ in
            PlayerFeedbackPreferences.isSellingInStore = self?.modeControl.selectedSegmentIndex == 1
            self?.refresh()
        }, for: .valueChanged)
        quantityControl.selectedSegmentIndex = HelperBuyQuantity.allCases.firstIndex(of: PlayerFeedbackPreferences.storeQuantity) ?? 0
        quantityControl.accessibilityLabel = "How many at a time"
        quantityControl.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            PlayerFeedbackPreferences.storeQuantity = HelperBuyQuantity.allCases[self.quantityControl.selectedSegmentIndex]
            self.refresh()
        }, for: .valueChanged)
        for control in [sectionControl, modeControl, quantityControl] {
            DesignChrome.styleSegmentedControl(control)
            control.heightAnchor.constraint(greaterThanOrEqualToConstant: 38).isActive = true
        }

        buyAllButton.accessibilityIdentifier = "store.buyAll"
        buyAllButton.addAction(UIAction { [weak self] _ in self?.buyAll() }, for: .touchUpInside)

        crewControls.addArrangedSubview(modeControl)
        crewControls.addArrangedSubview(quantityControl)
        crewControls.spacing = DesignSpacing.xs
        modeControl.widthAnchor.constraint(equalTo: crewControls.widthAnchor, multiplier: 0.36).isActive = true

        let footer = UIView()
        footer.backgroundColor = DesignPalette.card
        DesignShadow.softPill(on: footer.layer)
        let controls = UIStackView(arrangedSubviews: [crewControls, buyAllButton, sectionControl])
        controls.axis = .vertical
        controls.spacing = DesignSpacing.xs

        for child in [content, footer] {
            child.translatesAutoresizingMaskIntoConstraints = false
            view.addSubview(child)
        }
        controls.translatesAutoresizingMaskIntoConstraints = false
        footer.addSubview(controls)
        for list in [crewList, upgradeList] { fill(content, with: list) }

        let wide = controls.widthAnchor.constraint(equalTo: footer.widthAnchor, constant: -24)
        wide.priority = .init(999)
        NSLayoutConstraint.activate([
            content.topAnchor.constraint(equalTo: view.topAnchor),
            content.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            content.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            content.bottomAnchor.constraint(equalTo: footer.topAnchor),
            footer.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            footer.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            footer.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            controls.topAnchor.constraint(equalTo: footer.topAnchor, constant: 8),
            controls.bottomAnchor.constraint(equalTo: footer.bottomAnchor, constant: -8),
            controls.centerXAnchor.constraint(equalTo: footer.centerXAnchor),
            controls.widthAnchor.constraint(lessThanOrEqualToConstant: 620),
            wide
        ])

        crewList.onAction = { [weak self] in self?.tapCrew($0) }
        crewList.onInfo = { [weak self] in self?.explainHelper($0) }
        upgradeList.onAction = { [weak self] in self?.buyUpgrade($0) }
        upgradeList.onInfo = { [weak self] in self?.explainUpgrade($0) }
        show(section)
    }

    private func fill(_ container: UIView, with child: UIView) {
        child.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(child)
        NSLayoutConstraint.activate([
            child.topAnchor.constraint(equalTo: container.topAnchor),
            child.bottomAnchor.constraint(equalTo: container.bottomAnchor),
            child.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            child.trailingAnchor.constraint(equalTo: container.trailingAnchor)
        ])
    }

    func show(_ section: StoreSection) {
        self.section = section
        guard isViewLoaded else { return }
        if section == .supplies, supplies.parent == nil {
            addChild(supplies)
            fill(content, with: supplies.view)
            supplies.didMove(toParent: self)
        }
        sectionControl.selectedSegmentIndex = section.rawValue
        crewList.isHidden = section != .crew
        crewControls.isHidden = section != .crew
        upgradeList.isHidden = section != .upgrades
        buyAllButton.isHidden = section != .upgrades
        if supplies.parent != nil { supplies.view.isHidden = section != .supplies }
        refresh()
    }

    override func refresh() {
        guard isViewLoaded else { return }
        switch section {
        case .crew:
            crewList.show(StoreRows.crew(
                model: model,
                quantity: PlayerFeedbackPreferences.storeQuantity,
                selling: PlayerFeedbackPreferences.isSellingInStore
            ))
        case .upgrades:
            let rows = StoreRows.upgrades(model: model)
            upgradeList.show(rows)
            let canBuy = rows.first?.isEnabled ?? false
            if buyAllEnabled != canBuy {
                buyAllEnabled = canBuy
                DesignChrome.styleButton(buyAllButton, canBuy ? .primary : .secondary, title: "Buy all I can afford", font: DesignTypography.buttonPill())
                buyAllButton.isEnabled = canBuy
            }
        case .supplies:
            break
        }
    }

    // MARK: Actions

    private func tapCrew(_ id: String) {
        let quantity = PlayerFeedbackPreferences.storeQuantity
        let result = PlayerFeedbackPreferences.isSellingInStore
            ? model.sellHelper(id: id, quantity: quantity)
            : model.buyHelper(id: id, quantity: quantity)
        guard result.success else { return }
        finishPurchase(announcing: result.message)
        crewList.celebrate(id)
    }

    private func buyUpgrade(_ id: String) {
        guard let item = model.availableUpgrades.first(where: { $0.id == id }) else { return }
        let result = model.buy(item)
        guard result.success else { return }
        finishPurchase(announcing: result.message)
    }

    private func buyAll() {
        let bought = model.buyAllUpgrades()
        guard !bought.isEmpty else { return }
        finishPurchase(announcing: "Bought \(bought.count) upgrade\(bought.count == 1 ? "" : "s").")
    }

    private func finishPurchase(announcing message: String) {
        HammerFeedbackPlayer.shared.playHit(perfect: true)
        UIAccessibility.post(notification: .announcement, argument: message)
        host.gameDidChange()
        refresh()
    }

    private func explainHelper(_ id: String) {
        guard let helper = GameCatalog.helper(id: id) else { return }
        let owned = model.state.helperCounts[id] ?? 0
        let total = model.helperTotalNailsPerSecond(id: id)
        var lines = [helper.blurb]
        if owned > 0 {
            lines.append("\(ShortNumberFormatter.string(owned)) on the crew drive \(ShortNumberFormatter.rate(total)).")
            if model.nailsPerSecond > 0 {
                lines.append("That's \(Int((total / model.nailsPerSecond * 100).rounded()))% of all helper work.")
            }
        }
        if let next = GameCatalog.nextCrewMilestone(owned: owned) {
            lines.append("At \(next.ownedRequired) hired, all of them work \(Int(next.multiplier))× faster.")
        }
        showInfo(title: helper.name, message: lines.joined(separator: "\n\n"))
    }

    private func explainUpgrade(_ id: String) {
        guard let item = model.availableUpgrades.first(where: { $0.id == id }) else { return }
        showInfo(title: item.name, message: StoreCopy.upgradeInfo(item, state: model.state))
    }
}

// MARK: - Owned upgrades

/// Every upgrade bought this run. Kept Tool slots are filled here.
final class OwnedUpgradesViewController: PageViewController {
    private let stack = UIStackView()

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Your Upgrades"
        navigationItem.rightBarButtonItem = UIBarButtonItem(systemItem: .done, primaryAction: UIAction { [weak self] _ in
            self?.dismiss(animated: true)
        })
        let column = installPageColumn(in: view, spacing: DesignSpacing.sm)
        stack.axis = .vertical
        stack.spacing = DesignSpacing.xs
        column.addArrangedSubview(stack)
        rebuild()
    }

    private func rebuild() {
        stack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        let slots = model.keptToolSlots
        let kept = model.state.keptUpgradeIDs
        if slots > 0 {
            stack.addArrangedSubview(DesignChrome.makeLabel(
                "Kept Tools \(kept.count)/\(slots). Kept upgrades survive a renovation.",
                font: DesignTypography.footnoteSemibold(), color: DesignPalette.walnutSoft
            ))
        }
        let owned = UpgradeCatalog.all.filter { model.state.ownedUpgradeIDs.contains($0.id) }
        if owned.isEmpty {
            stack.addArrangedSubview(DesignChrome.makeLabel("Nothing yet. Upgrades show up in the Store as your crew grows.", font: DesignTypography.callout(), color: DesignPalette.walnutSoft))
        }
        for upgrade in owned {
            let card = PageCard(title: upgrade.name, detail: "\(upgrade.effectLine)\n\(upgrade.flavour)")
            if slots > 0 {
                let isKept = kept.contains(upgrade.id)
                card.add(makeChoiceButton(
                    title: isKept ? "Kept" : "Keep this one",
                    isSelected: isKept,
                    isEnabled: isKept || kept.count < slots
                ) { [weak self] in
                    self?.model.toggleKeptUpgrade(id: upgrade.id)
                    self?.host.gameDidChange()
                    self?.rebuild()
                })
            }
            stack.addArrangedSubview(card)
        }
    }
}
