//
//  YardViewController.swift
//  Hammer + Nail
//
//  Spend Builder Bucks on handle upgrades and idle helpers.
//

import UIKit

protocol YardViewControllerDelegate: AnyObject {
    func yardDidChangeGameState()
    func yardDidRequestBlueprintRenovation()
}

extension YardViewControllerDelegate {
    func yardDidRequestBlueprintRenovation() {}
}

/// Shop-style yard card: effect (icon + numbers) first, then level/title, then price.
final class YardItemCell: UITableViewCell {
    static let identifier = "YardItemCell"

    enum ChromeStyle {
        case standard
        case blueprint
        case synergy
    }

    private let titleLabel = UILabel()
    private let effectLabel = UILabel()
    private let detailLabel = UILabel()
    private let progressView = UIProgressView(progressViewStyle: .default)
    private let textStack = UIStackView()
    private let leadingIcon = UIImageView()
    private let rowStack = UIStackView()
    private let cardView = UIView()
    private var buyButton: UIButton?
    private var leadingWidth: NSLayoutConstraint?
    private var infoBlurb: String = ""
    private static let iconSide: CGFloat = 52

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        selectionStyle = .none
        backgroundColor = .clear
        backgroundConfiguration = .clear()
        cardView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(cardView)
        sendSubviewToBack(cardView)
        NSLayoutConstraint.activate([
            cardView.topAnchor.constraint(equalTo: topAnchor, constant: 4),
            cardView.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -4),
            cardView.leadingAnchor.constraint(equalTo: leadingAnchor),
            cardView.trailingAnchor.constraint(equalTo: trailingAnchor)
        ])
        contentView.preservesSuperviewLayoutMargins = false
        contentView.layoutMargins = UIEdgeInsets(top: 14, left: 12, bottom: 14, right: 10)

        // Effect first (numbers), then title/level — blurbs hide behind long-press.
        effectLabel.font = ConstructionTheme.yardTitleFont().withMonospacedDigits
        effectLabel.textColor = ConstructionTheme.ink
        effectLabel.numberOfLines = 2
        effectLabel.adjustsFontForContentSizeCategory = true
        effectLabel.adjustsFontSizeToFitWidth = true
        effectLabel.minimumScaleFactor = 0.7
        effectLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        effectLabel.isHidden = true

        titleLabel.font = ConstructionTheme.yardMetaFont()
        titleLabel.textColor = ConstructionTheme.inkSecondary
        titleLabel.numberOfLines = 1
        titleLabel.adjustsFontForContentSizeCategory = true
        titleLabel.adjustsFontSizeToFitWidth = true
        titleLabel.minimumScaleFactor = 0.75
        titleLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        detailLabel.font = ConstructionTheme.yardMetaFont()
        detailLabel.textColor = ConstructionTheme.inkSecondary
        detailLabel.numberOfLines = 0
        detailLabel.adjustsFontForContentSizeCategory = true
        detailLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        detailLabel.isHidden = true

        DesignChrome.styleProgressBar(progressView)
        progressView.isHidden = true
        let barHeight = progressView.heightAnchor.constraint(equalToConstant: 8)
        barHeight.priority = .init(999)
        barHeight.isActive = true

        leadingIcon.contentMode = .scaleAspectFit
        leadingIcon.isAccessibilityElement = false
        leadingIcon.translatesAutoresizingMaskIntoConstraints = false
        leadingWidth = leadingIcon.widthAnchor.constraint(equalToConstant: Self.iconSide)
        leadingWidth?.priority = .init(999)

        textStack.axis = .vertical
        textStack.spacing = 2
        textStack.alignment = .fill
        textStack.addArrangedSubview(effectLabel)
        textStack.addArrangedSubview(titleLabel)
        textStack.addArrangedSubview(detailLabel)
        textStack.addArrangedSubview(progressView)
        textStack.setCustomSpacing(DesignSpacing.xs, after: titleLabel)

        rowStack.axis = .horizontal
        rowStack.spacing = DesignSpacing.sm
        rowStack.alignment = .center
        rowStack.addArrangedSubview(leadingIcon)
        rowStack.addArrangedSubview(textStack)
        rowStack.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(rowStack)

        let longPress = UILongPressGestureRecognizer(target: self, action: #selector(showInfoTip(_:)))
        longPress.minimumPressDuration = 0.45
        contentView.addGestureRecognizer(longPress)

        NSLayoutConstraint.activate([
            leadingWidth!,
            leadingIcon.heightAnchor.constraint(equalToConstant: Self.iconSide),
            rowStack.topAnchor.constraint(equalTo: contentView.layoutMarginsGuide.topAnchor),
            rowStack.bottomAnchor.constraint(equalTo: contentView.layoutMarginsGuide.bottomAnchor),
            rowStack.leadingAnchor.constraint(equalTo: contentView.layoutMarginsGuide.leadingAnchor),
            rowStack.trailingAnchor.constraint(equalTo: contentView.layoutMarginsGuide.trailingAnchor)
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        sendSubviewToBack(cardView)
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        accessoryType = .none
        accessoryView = nil
        accessibilityIdentifier = nil
        buyButton?.removeFromSuperview()
        buyButton = nil
        leadingIcon.image = nil
        effectLabel.attributedText = nil
        effectLabel.isHidden = true
        detailLabel.attributedText = nil
        detailLabel.isHidden = true
        infoBlurb = ""
        alpha = 1
        progressView.progress = 0
        progressView.isHidden = true
    }

    /// The purchase control, whether it sits beside or below the text.
    var actionButton: UIButton? { buyButton }

    func configure(
        title: String,
        detail: String,
        titleColor: UIColor = ConstructionTheme.ink,
        detailColor: UIColor = ConstructionTheme.inkSecondary,
        accessory: YardAccessory,
        chrome: ChromeStyle = .standard,
        leadingImage: UIImage? = nil,
        effect: String? = nil,
        progress: Float? = nil,
        completed: Bool = false
    ) {
        accessoryType = .none
        accessoryView = nil
        buyButton?.removeFromSuperview()
        buyButton = nil

        var isLocked = false
        if case .locked = accessory { isLocked = true }
        let isBlueprint = chrome == .blueprint
        let isLarge = traitCollection.preferredContentSizeCategory.isAccessibilityCategory
        infoBlurb = detail

        // Effect (numbers) first; title is the short level/name line.
        titleLabel.text = title
        titleLabel.textColor = isBlueprint ? Phase3Chrome.blueprintInk : (completed ? DesignPalette.sageInk : titleColor)
        detailLabel.isHidden = true
        detailLabel.text = nil
        detailLabel.attributedText = nil

        if let effect, !effect.isEmpty {
            effectLabel.isHidden = false
            let numberInk: UIColor
            if isBlueprint {
                numberInk = Phase3Chrome.brassLight
            } else if isLocked || completed {
                numberInk = DesignPalette.walnutSoft
            } else {
                numberInk = DesignPalette.orangeInk
            }
            effectLabel.attributedText = Self.boldingNumbers(
                in: effect,
                font: ConstructionTheme.yardTitleFont().withMonospacedDigits,
                color: isBlueprint ? Phase3Chrome.blueprintInk : DesignPalette.walnut,
                numberColor: numberInk
            )
        } else {
            effectLabel.isHidden = true
            effectLabel.attributedText = nil
        }

        if isBlueprint {
            DesignChrome.styleProgressBar(progressView, tint: DesignPalette.honey, track: UIColor.white.withAlphaComponent(0.22))
        } else {
            DesignChrome.styleProgressBar(progressView, tint: (progress ?? 0) >= 1 ? DesignPalette.sage : DesignPalette.tangerine)
        }
        if let progress {
            progressView.isHidden = false
            progressView.progress = min(max(progress, 0), 1)
        } else {
            progressView.isHidden = true
        }

        leadingIcon.image = leadingImage
        leadingIcon.isHidden = leadingImage == nil || isLarge
        leadingIcon.alpha = (isLocked || completed) ? 0.55 : 1
        alpha = completed ? 0.72 : 1

        switch chrome {
        case .standard:
            DesignChrome.styleCard(cardView, fill: (isLocked || completed) ? DesignPalette.parchment : DesignPalette.card)
        case .blueprint:
            DesignChrome.styleCard(cardView, fill: Phase3Chrome.blueprintNavy, borderColor: Phase3Chrome.blueprintLine)
        case .synergy:
            DesignChrome.styleCard(cardView, borderColor: DesignPalette.honeyShade)
        }

        // VoiceOver keeps the full blurb even when the card is icon+number only.
        var spokenParts = [effect].compactMap { $0 }.filter { !$0.isEmpty }
        spokenParts.append(title)
        if !detail.isEmpty { spokenParts.append(detail) }

        switch accessory {
        case .none:
            break
        case .checkmark:
            accessoryView = makeStatusIcon(.check, label: "Done")
            spokenParts.append("Done")
        case .locked:
            accessoryView = makeStatusIcon(.lock, label: "Locked")
            spokenParts.append("Locked")
        case .buy(let title, let spokenTitle, let enabled, let tag, let target, let action):
            let button = makeBuyButton(title: title, spokenTitle: spokenTitle, enabled: enabled, blueprint: isBlueprint)
            button.tag = tag
            button.addTarget(target, action: action, for: .touchUpInside)
            buyButton = button
            if isLarge {
                textStack.addArrangedSubview(button)
            } else {
                accessoryView = button
            }
        }
        accessibilityLabel = spokenParts.joined(separator: ". ")
        accessibilityHint = detail.isEmpty ? nil : "Long press for more info"
    }

    @objc private func showInfoTip(_ gesture: UILongPressGestureRecognizer) {
        guard gesture.state == .began, !infoBlurb.isEmpty else { return }
        UIAccessibility.post(notification: .announcement, argument: infoBlurb)
        let alert = UIAlertController(title: titleLabel.text, message: infoBlurb, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        parentViewController?.present(alert, animated: true)
    }

    private var parentViewController: UIViewController? {
        var responder: UIResponder? = self
        while let next = responder?.next {
            if let vc = next as? UIViewController { return vc }
            responder = next
        }
        return nil
    }

    private func makeStatusIcon(_ doodle: DesignDoodle, label: String) -> UIImageView {
        let icon = UIImageView(image: DesignArt.icon(doodle, size: 30))
        icon.frame = CGRect(x: 0, y: 0, width: 30, height: 30)
        icon.isAccessibilityElement = true
        icon.accessibilityLabel = label
        return icon
    }

    private static func boldingNumbers(in text: String, font body: UIFont, color: UIColor, numberColor: UIColor) -> NSAttributedString {
        let result = NSMutableAttributedString(string: text, attributes: [.font: body, .foregroundColor: color])
        let bold = DesignTypography.roundedFixed(size: body.pointSize, weight: .heavy).withMonospacedDigits
        // Match short suffixes: K/M/B/T and letter ladder aa, ab…
        let pattern = "[+]?[0-9][0-9.,]*([KMBT]|[a-z]{2})?(%|×|/s|/hit)?"
        var start = text.startIndex
        while let range = text.range(of: pattern, options: .regularExpression, range: start..<text.endIndex) {
            result.addAttributes([.font: bold, .foregroundColor: numberColor], range: NSRange(range, in: text))
            start = range.upperBound
        }
        return result
    }

    private func makeBuyButton(
        title: String,
        spokenTitle: String?,
        enabled: Bool,
        blueprint: Bool = false
    ) -> UIButton {
        let button = UIButton(type: .system)
        let style: DesignButtonStyle = enabled ? .pill : .pillUnavailable
        var config = DesignChrome.buttonConfiguration(style, title: title)
        // Coin stands in visually; VoiceOver still says Builder Bucks via spokenTitle.
        if enabled, !blueprint {
            config.image = DesignArt.icon(.coin, size: 18)
            config.imagePadding = 4
            config.imagePlacement = .leading
        } else if enabled, blueprint {
            config.image = DesignArt.icon(.sparkle, size: 18)
            config.imagePadding = 4
            config.imagePlacement = .leading
        }
        config.contentInsets = NSDirectionalEdgeInsets(top: 10, leading: 12, bottom: 10, trailing: 12)
        config.titleLineBreakMode = .byClipping
        var ink = style.ink
        if blueprint && enabled {
            config.background.backgroundColor = DesignPalette.honey
            config.background.strokeColor = DesignPalette.honeyShade
            ink = DesignPalette.walnut
        }
        let font = style.font.withMonospacedDigits
        config.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { incoming in
            var outgoing = incoming
            outgoing.font = font
            outgoing.foregroundColor = ink
            return outgoing
        }
        button.configuration = config
        button.isEnabled = enabled
        button.accessibilityLabel = spokenTitle ?? (enabled ? "Buy for \(title) Builder Bucks" : "Can't afford \(title)")
        if enabled {
            DesignShadow.softPill(on: button.layer)
            DesignMotion.attachPressAnimation(to: button)
        }
        button.sizeToFit()
        return button
    }
}

enum YardAccessory {
    case none
    case checkmark
    case locked
    case buy(title: String, spokenTitle: String? = nil, enabled: Bool, tag: Int, target: Any?, action: Selector)
}

final class YardViewController: UIViewController {

    weak var delegate: YardViewControllerDelegate?
    var initialTab: YardTab = .handles
    /// When true, close is owned by `ShopHubViewController` and this VC has no Done button.
    var embedsInShopHub = false
    private let gameModel: GameModel
    private let segmentedControl = UISegmentedControl(items: ["Handles", "Helpers", "Perks", "Jobs"])
    private let buyQuantityControl = UISegmentedControl(items: HelperBuyQuantity.allCases.map(\.title))
    private let tableView = UITableView(frame: .zero, style: .insetGrouped)
    private let walletStack = UIStackView()
    private var buyQuantity: HelperBuyQuantity = .one
    private var handleActiveOrder: [Int] = []
    private var handleOwnedOrder: [Int] = []
    private var helperOrder: [Int] = []
    private var synergyActiveOrder: [Int] = []
    private var synergyOwnedOrder: [Int] = []
    private var perkActiveOrder: [Int] = []
    private var perkOwnedOrder: [Int] = []
    private var jobActiveOrder: [Int] = []
    private var jobOwnedOrder: [Int] = []
    private var expandedOwned: Set<OwnedGroup> = []
    private lazy var tableBelowQuantity = tableView.topAnchor.constraint(equalTo: buyQuantityControl.bottomAnchor, constant: 10)
    private lazy var tableBelowSegments = tableView.topAnchor.constraint(equalTo: segmentedControl.bottomAnchor, constant: 10)

    private enum Segment: Int {
        case handles = 0
        case helpers = 1
        case perks = 2
        case jobs = 3
    }

    private enum HelperSection: Int {
        case crew = 0
        case synergies = 1
    }

    private enum OwnedGroup: Hashable {
        case handles
        case synergies
        case perks
        case jobs
    }

    private enum CollapsibleRow {
        case item(Int)
        case ownedHeader(count: Int, expanded: Bool)
    }

    init(gameModel: GameModel) {
        self.gameModel = gameModel
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = DesignArt.paperBackground
        title = embedsInShopHub ? nil : "Yard"
        if !embedsInShopHub {
            navigationItem.rightBarButtonItem = UIBarButtonItem(
                barButtonSystemItem: .done,
                target: self,
                action: #selector(closeTapped)
            )
            if let nav = navigationController {
                ConstructionTheme.applyReadableNavigationBar(to: nav)
            }
        }

        walletStack.axis = .horizontal
        walletStack.alignment = .center
        walletStack.spacing = DesignSpacing.sm
        walletStack.isLayoutMarginsRelativeArrangement = true
        walletStack.directionalLayoutMargins = NSDirectionalEdgeInsets(top: 8, leading: 12, bottom: 8, trailing: 12)
        walletStack.translatesAutoresizingMaskIntoConstraints = false
        DesignChrome.styleCard(walletStack, radius: DesignRadius.card, fill: DesignPalette.honeyWash, borderColor: DesignPalette.honeyShade, shadowed: true)

        DesignChrome.styleSegmentedControl(segmentedControl)
        if !ProgressionReveal.showsPerksTab(state: gameModel.state) {
            segmentedControl.removeSegment(at: Segment.perks.rawValue, animated: false)
        }
        segmentedControl.selectedSegmentIndex = segmentIndex(for: initialTab)
        segmentedControl.addTarget(self, action: #selector(segmentChanged), for: .valueChanged)
        segmentedControl.translatesAutoresizingMaskIntoConstraints = false

        DesignChrome.styleSegmentedControl(buyQuantityControl, fontSize: 13)
        buyQuantityControl.selectedSegmentTintColor = DesignPalette.card
        buyQuantityControl.selectedSegmentIndex = 0
        buyQuantityControl.addTarget(self, action: #selector(buyQuantityChanged), for: .valueChanged)
        buyQuantityControl.translatesAutoresizingMaskIntoConstraints = false
        buyQuantityControl.isHidden = true
        buyQuantityControl.accessibilityLabel = "Helper buy quantity"

        tableView.dataSource = self
        tableView.delegate = self
        tableView.register(YardItemCell.self, forCellReuseIdentifier: YardItemCell.identifier)
        tableView.backgroundColor = .clear
        tableView.separatorStyle = .none
        tableView.sectionHeaderTopPadding = 0
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = 104
        tableView.translatesAutoresizingMaskIntoConstraints = false

        view.addSubview(walletStack)
        view.addSubview(segmentedControl)
        view.addSubview(buyQuantityControl)
        view.addSubview(tableView)

        NSLayoutConstraint.activate([
            walletStack.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 12),
            walletStack.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            walletStack.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),

            segmentedControl.topAnchor.constraint(equalTo: walletStack.bottomAnchor, constant: 14),
            segmentedControl.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            segmentedControl.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            segmentedControl.heightAnchor.constraint(greaterThanOrEqualToConstant: 40),

            buyQuantityControl.topAnchor.constraint(equalTo: segmentedControl.bottomAnchor, constant: 10),
            buyQuantityControl.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            buyQuantityControl.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            buyQuantityControl.heightAnchor.constraint(greaterThanOrEqualToConstant: 34),

            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])

        refreshHeader()
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        guard traitCollection.preferredContentSizeCategory != previousTraitCollection?.preferredContentSizeCategory else {
            return
        }
        refreshHeader()
    }

    @objc private func closeTapped() {
        let host = navigationController?.presentingViewController as? GameViewController
        dismiss(animated: true) {
            host?.restoreJobsiteChrome()
        }
    }

    private func updateQuantityControlVisibility() {
        let showsQuantity = currentSegment == .helpers
        buyQuantityControl.isHidden = !showsQuantity
        // Deactivate first so the two top constraints never conflict.
        (showsQuantity ? tableBelowSegments : tableBelowQuantity).isActive = false
        (showsQuantity ? tableBelowQuantity : tableBelowSegments).isActive = true
    }

    @objc private func segmentChanged() {
        refreshHeader()
        scrollToActiveJob()
    }

    @objc private func buyQuantityChanged() {
        let index = buyQuantityControl.selectedSegmentIndex
        buyQuantity = HelperBuyQuantity.allCases[safe: index] ?? .one
        refreshHeader()
    }

    private func refreshHeader() {
        rebuildWalletChips()
        if segmentedControl.numberOfSegments == 3, ProgressionReveal.showsPerksTab(state: gameModel.state) {
            segmentedControl.insertSegment(withTitle: "Perks", at: Segment.perks.rawValue, animated: false)
            DesignChrome.styleSegmentedControl(segmentedControl)
        }
        rebuildOrders()
        updateQuantityControlVisibility()
        tableView.reloadData()
        maybeShowBlueprintsTip()
    }

    /// Coin chip always; blueprint chips only on Perks (owned boost + spendable count).
    private func rebuildWalletChips() {
        walletStack.arrangedSubviews.forEach {
            walletStack.removeArrangedSubview($0)
            $0.removeFromSuperview()
        }

        let bucks = gameModel.state.builderBucks
        let coinChip = makeWalletChip(
            icon: .coin,
            text: ShortNumberFormatter.string(bucks),
            tint: DesignPalette.walnut,
            wash: DesignPalette.card
        )
        coinChip.accessibilityLabel = "\(ShortNumberFormatter.spoken(bucks)) Builder Bucks"
        walletStack.addArrangedSubview(coinChip)

        if currentSegment == .perks, ProgressionReveal.showsPerksTab(state: gameModel.state) {
            let owned = BlueprintCopy.ownedChip(
                lifetime: gameModel.state.totalBlueprintsEarned,
                multiplier: gameModel.blueprintMultiplier
            )
            let boostChip = makeWalletChip(
                icon: .sparkle,
                text: owned,
                tint: DesignPalette.blueprint,
                wash: DesignPalette.blueprintWash
            )
            boostChip.accessibilityLabel = "Blueprints \(owned)"
            walletStack.addArrangedSubview(boostChip)

            if gameModel.state.blueprints > 0 {
                let spendChip = makeWalletChip(
                    icon: .sparkle,
                    text: ShortNumberFormatter.string(gameModel.state.blueprints),
                    tint: DesignPalette.blueprint,
                    wash: DesignPalette.card
                )
                spendChip.accessibilityLabel = "\(gameModel.state.blueprints) Blueprints ready for perks"
                walletStack.addArrangedSubview(spendChip)
            }
        }

        let spacer = UIView()
        spacer.setContentHuggingPriority(.defaultLow, for: .horizontal)
        walletStack.addArrangedSubview(spacer)
    }

    private func makeWalletChip(icon: DesignDoodle, text: String, tint: UIColor, wash: UIColor) -> UIView {
        let iconView = DesignArt.imageView(icon, size: 22)
        let label = UILabel()
        label.text = text
        label.font = DesignTypography.rounded(.callout, weight: .heavy, maximumPointSize: 24).withMonospacedDigits
        label.textColor = tint
        label.adjustsFontSizeToFitWidth = true
        label.minimumScaleFactor = 0.7
        label.setContentCompressionResistancePriority(.required, for: .horizontal)

        let row = UIStackView(arrangedSubviews: [iconView, label])
        row.axis = .horizontal
        row.alignment = .center
        row.spacing = 6
        row.isLayoutMarginsRelativeArrangement = true
        row.directionalLayoutMargins = NSDirectionalEdgeInsets(top: 6, leading: 10, bottom: 6, trailing: 10)
        DesignChrome.styleCard(row, radius: DesignRadius.pill, fill: wash, borderColor: tint.withAlphaComponent(0.25))
        row.setContentHuggingPriority(.required, for: .horizontal)
        return row
    }

    private func rebuildOrders() {
        let wallet = gameModel.state.builderBucks
        let tier = gameModel.state.handleTier
        handleActiveOrder = ShopListOrdering.activeHandleIndices(handleTier: tier, wallet: wallet)
        handleOwnedOrder = ShopListOrdering.ownedHandleIndices(handleTier: tier)
        helperOrder = ShopListOrdering.sortedHelperIndices(
            visibleCount: ProgressionReveal.visibleHelperCount(state: gameModel.state),
            wallet: wallet,
            buyQuantity: buyQuantity,
            model: gameModel
        )
        synergyActiveOrder = ShopListOrdering.activeSynergyIndices(model: gameModel)
        synergyOwnedOrder = ShopListOrdering.ownedSynergyIndices(model: gameModel)
        perkActiveOrder = ShopListOrdering.activePerkIndices(model: gameModel)
        perkOwnedOrder = ShopListOrdering.ownedPerkIndices(model: gameModel)
        let jobIndex = gameModel.state.currentJobIndex
        let allDone = gameModel.isAllMainJobsComplete
        jobActiveOrder = ShopListOrdering.activeJobIndices(currentJobIndex: jobIndex, allMainComplete: allDone)
        jobOwnedOrder = ShopListOrdering.ownedJobIndices(currentJobIndex: jobIndex, allMainComplete: allDone)
    }

    private func collapsibleRows(active: [Int], owned: [Int], group: OwnedGroup) -> [CollapsibleRow] {
        var rows = active.map { CollapsibleRow.item($0) }
        guard !owned.isEmpty else { return rows }
        let expanded = expandedOwned.contains(group)
        rows.append(.ownedHeader(count: owned.count, expanded: expanded))
        if expanded {
            rows.append(contentsOf: owned.map { CollapsibleRow.item($0) })
        }
        return rows
    }

    /// Public for ShopHub / Next Goal routing.
    func selectTab(_ tab: YardTab) {
        segmentedControl.selectedSegmentIndex = segmentIndex(for: tab)
        refreshHeader()
        if tab == .jobs {
            scrollToActiveJob()
        }
    }

    private func maybeShowBlueprintsTip() {
        guard ProgressionReveal.showsPerksTab(state: gameModel.state) else { return }
        guard !PlayerFeedbackPreferences.hasSeenBlueprintsTip else { return }
        // Screenshot / UITest launches must stay unblocked by modal tips.
        if DemoScreenshotSeed.isEnabled { return }
        PlayerFeedbackPreferences.hasSeenBlueprintsTip = true
        let tip = UIAlertController(
            title: BlueprintCopy.tipTitle,
            message: BlueprintCopy.tipBody,
            preferredStyle: .alert
        )
        tip.addAction(UIAlertAction(title: BlueprintCopy.tipSkip, style: .default))
        present(tip, animated: true)
    }

    private var currentSegment: Segment {
        let index = segmentedControl.selectedSegmentIndex
        if segmentedControl.numberOfSegments == 3, index == 2 { return .jobs }
        return Segment(rawValue: index) ?? .handles
    }

    private func segmentIndex(for tab: YardTab) -> Int {
        let hasPerks = segmentedControl.numberOfSegments == 4
        switch tab {
        case .handles: return 0
        case .helpers: return 1
        case .perks: return hasPerks ? 2 : 0
        case .jobs: return hasPerks ? 3 : 2
        }
    }

    /// Brings the active job, or Renovation once it is available, into view.
    private func scrollToActiveJob() {
        guard currentSegment == .jobs else { return }
        tableView.layoutIfNeeded()
        let count = jobsTabRowCount
        guard count > 0 else { return }
        let target = gameModel.canRenovate ? count - 1 : 0
        tableView.scrollToRow(at: IndexPath(row: target, section: 0), at: .middle, animated: false)
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        if initialTab == .jobs {
            initialTab = .handles
            scrollToActiveJob()
        }
    }

    /// Jobs tab: active chapters (+ Owned collapse), Work Order, Renovation.
    private var jobsTabRows: [CollapsibleRow] {
        var rows = collapsibleRows(active: jobActiveOrder, owned: jobOwnedOrder, group: .jobs)
        // Work Order / Renovation are live actions — keep them outside Owned.
        if gameModel.isAllMainJobsComplete {
            rows.append(.item(-1)) // sentinel for work order
        }
        if gameModel.canRenovate {
            rows.append(.item(-2)) // sentinel for renovation
        }
        return rows
    }

    private var jobsTabRowCount: Int { jobsTabRows.count }
}

extension YardViewController: UITableViewDataSource, UITableViewDelegate {
    func numberOfSections(in tableView: UITableView) -> Int {
        switch currentSegment {
        case .helpers: return ProgressionReveal.showsSynergies(state: gameModel.state) ? 2 : 1
        default: return 1
        }
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        switch currentSegment {
        case .handles:
            return collapsibleRows(active: handleActiveOrder, owned: handleOwnedOrder, group: .handles).count
        case .helpers:
            if section == HelperSection.crew.rawValue {
                return helperOrder.count
            }
            return collapsibleRows(active: synergyActiveOrder, owned: synergyOwnedOrder, group: .synergies).count
        case .perks:
            return collapsibleRows(active: perkActiveOrder, owned: perkOwnedOrder, group: .perks).count
        case .jobs:
            return jobsTabRowCount
        }
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        guard let cell = tableView.dequeueReusableCell(
            withIdentifier: YardItemCell.identifier,
            for: indexPath
        ) as? YardItemCell else {
            return UITableViewCell()
        }

        switch currentSegment {
        case .handles:
            let rows = collapsibleRows(active: handleActiveOrder, owned: handleOwnedOrder, group: .handles)
            configureCollapsible(cell, row: rows[indexPath.row]) { configureHandle(cell, at: $0) }
        case .helpers:
            if indexPath.section == HelperSection.synergies.rawValue {
                let rows = collapsibleRows(active: synergyActiveOrder, owned: synergyOwnedOrder, group: .synergies)
                configureCollapsible(cell, row: rows[indexPath.row]) { configureSynergy(cell, at: $0) }
            } else {
                configureHelper(cell, at: helperOrder[indexPath.row])
            }
        case .perks:
            let rows = collapsibleRows(active: perkActiveOrder, owned: perkOwnedOrder, group: .perks)
            configureCollapsible(cell, row: rows[indexPath.row]) { configurePerk(cell, at: $0) }
        case .jobs:
            configureJobTab(cell, at: indexPath.row)
        }

        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let group: OwnedGroup?
        let rows: [CollapsibleRow]
        switch currentSegment {
        case .handles:
            group = .handles
            rows = collapsibleRows(active: handleActiveOrder, owned: handleOwnedOrder, group: .handles)
        case .helpers where indexPath.section == HelperSection.synergies.rawValue:
            group = .synergies
            rows = collapsibleRows(active: synergyActiveOrder, owned: synergyOwnedOrder, group: .synergies)
        case .perks:
            group = .perks
            rows = collapsibleRows(active: perkActiveOrder, owned: perkOwnedOrder, group: .perks)
        case .jobs:
            group = .jobs
            rows = jobsTabRows
        default:
            return
        }
        guard let group, indexPath.row < rows.count, case .ownedHeader = rows[indexPath.row] else { return }
        if expandedOwned.contains(group) {
            expandedOwned.remove(group)
        } else {
            expandedOwned.insert(group)
        }
        tableView.reloadSections(IndexSet(integer: indexPath.section), with: .automatic)
    }

    private func configureCollapsible(_ cell: YardItemCell, row: CollapsibleRow, configureItem: (Int) -> Void) {
        switch row {
        case .item(let index):
            configureItem(index)
        case .ownedHeader(let count, let expanded):
            configureOwnedHeader(cell, count: count, expanded: expanded)
        }
    }

    private func configureOwnedHeader(_ cell: YardItemCell, count: Int, expanded: Bool) {
        let chevron = expanded ? "▾" : "▸"
        cell.configure(
            title: "Owned (\(count)) \(chevron)",
            detail: expanded ? "Hide finished items" : "Show finished items",
            titleColor: DesignPalette.sageInk,
            accessory: .none,
            leadingImage: DesignArt.icon(.check, size: 36),
            effect: nil,
            completed: true
        )
        cell.accessibilityTraits = .button
        cell.accessibilityHint = expanded ? "Collapses owned items" : "Expands owned items"
        cell.selectionStyle = .default
    }

    func tableView(_ tableView: UITableView, viewForHeaderInSection section: Int) -> UIView? {
        switch currentSegment {
        case .perks:
            let blueprint = Phase3Chrome.blueprintSectionContainer(
                title: "Perks"
            )
            let wrap = UIView()
            blueprint.translatesAutoresizingMaskIntoConstraints = false
            wrap.addSubview(blueprint)
            NSLayoutConstraint.activate([
                blueprint.topAnchor.constraint(equalTo: wrap.topAnchor, constant: 6),
                blueprint.bottomAnchor.constraint(equalTo: wrap.bottomAnchor, constant: -4),
                blueprint.leadingAnchor.constraint(equalTo: wrap.leadingAnchor, constant: 2),
                blueprint.trailingAnchor.constraint(equalTo: wrap.trailingAnchor, constant: -2),
            ])
            return wrap
        default:
            break
        }

        let heading: String
        switch currentSegment {
        case .handles:
            heading = "Handles"
        case .helpers:
            heading = section == HelperSection.synergies.rawValue ? "Synergies" : "Helpers"
        case .perks:
            heading = "Perks"
        case .jobs:
            heading = "Jobs"
        }
        let label = UILabel()
        label.attributedText = DesignChrome.sectionHeading(heading)
        label.accessibilityTraits = .header
        label.numberOfLines = 0
        let container = UIView()
        label.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(label)
        NSLayoutConstraint.activate([
            label.topAnchor.constraint(equalTo: container.topAnchor, constant: 6),
            label.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -8),
            label.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 4),
            label.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -4)
        ])
        return container
    }

    private func configureHandle(_ cell: YardItemCell, at row: Int) {
        let handle = GameCatalog.handles[row]
        let owned = row <= gameModel.state.handleTier
        let isNext = row == gameModel.state.handleTier + 1
        let effect = YardRowCopy.handleEffect(nailsPerHit: handle.nailsPerHit)
        let icon = DesignArt.tile(.yardPurchase(.handle), size: 52, wash: owned ? DesignPalette.sageWash : (isNext ? DesignPalette.orangeWash : DesignPalette.cream))

        if owned {
            cell.configure(
                title: handle.name,
                detail: handle.blurb,
                titleColor: ConstructionTheme.ink,
                accessory: .checkmark,
                leadingImage: icon,
                effect: effect,
                completed: true
            )
        } else if isNext {
            let wallet = gameModel.state.builderBucks
            let canAfford = wallet >= handle.cost
            let previousHits = row > 0 ? GameCatalog.handles[row - 1].nailsPerHit : 0
            cell.configure(
                title: handle.name,
                detail: handle.blurb,
                accessory: .buy(
                    title: YardRowCopy.buyButtonTitle(cost: handle.cost, wallet: wallet),
                    spokenTitle: YardRowCopy.buySpokenTitle(itemName: handle.name, cost: handle.cost, wallet: wallet),
                    enabled: canAfford,
                    tag: row,
                    target: self,
                    action: #selector(buyHandleTapped(_:))
                ),
                leadingImage: icon,
                effect: YardRowCopy.handleUpgradeEffect(from: previousHits, to: handle.nailsPerHit)
            )
        } else {
            let previous = row > 0 ? GameCatalog.handles[row - 1].name : "earlier grips"
            cell.configure(
                title: handle.name,
                detail: YardRowCopy.handleLockedDetail(previousHandleName: previous),
                titleColor: ConstructionTheme.inkSecondary,
                detailColor: DesignPalette.walnutMuted,
                accessory: .locked,
                leadingImage: icon,
                effect: effect
            )
        }
    }

    private func configureHelper(_ cell: YardItemCell, at row: Int) {
        let helper = GameCatalog.helpers[row]
        let owned = gameModel.state.helperCounts[helper.id] ?? 0
        let quote = gameModel.helperBulkQuote(id: helper.id, buyQuantity: buyQuantity)
        let milestone = GameCatalog.crewMilestoneMultiplier(owned: owned)
        let wallet = gameModel.state.builderBucks
        let each = helper.nailsPerSecond * milestone
        let total = each * Double(owned)
        let effect = YardRowCopy.helperEffectLine(
            eachPerSecond: each,
            totalPerSecond: total,
            owned: owned,
            milestoneMultiplier: milestone
        )
        let milestoneProgress = YardRowCopy.helperMilestoneProgress(owned: owned)
        cell.configure(
            title: YardRowCopy.helperTitle(name: helper.name, owned: owned),
            detail: helper.blurb,
            accessory: .buy(
                title: YardRowCopy.helperBuyButtonTitle(
                    quantity: quote.quantity,
                    totalCost: quote.totalCost,
                    buyQuantity: buyQuantity,
                    wallet: wallet
                ),
                spokenTitle: YardRowCopy.helperBuySpokenTitle(
                    name: helper.name,
                    quantity: quote.quantity,
                    totalCost: quote.totalCost,
                    buyQuantity: buyQuantity,
                    wallet: wallet
                ),
                enabled: quote.affordable,
                tag: row,
                target: self,
                action: #selector(buyHelperTapped(_:))
            ),
            leadingImage: DesignArt.tile(.yardPurchase(.helper(id: helper.id)), size: 52, wash: DesignPalette.blueprintWash),
            effect: effect,
            progress: milestoneProgress
        )
    }

    private func configureJobTab(_ cell: YardItemCell, at row: Int) {
        let rows = jobsTabRows
        guard row < rows.count else {
            cell.configure(title: "—", detail: "", accessory: .none)
            return
        }
        switch rows[row] {
        case .ownedHeader(let count, let expanded):
            configureOwnedHeader(cell, count: count, expanded: expanded)
        case .item(-1):
            configureActiveWorkOrder(cell)
        case .item(-2):
            configureRenovation(cell)
        case .item(let jobIndex):
            configureJob(cell, at: jobIndex)
        }
    }

    private func configureJob(_ cell: YardItemCell, at row: Int) {
        let job = GameCatalog.jobs[row]
        let unlocked = row <= gameModel.state.currentJobIndex
        let isCurrent = row == gameModel.state.currentJobIndex && !gameModel.isAllMainJobsComplete
        let done = row < gameModel.state.currentJobIndex || gameModel.isAllMainJobsComplete
        let art = CelebrationArtKind.job(jobID: job.id)

        if isCurrent {
            let progress = job.nailsRequired > 0
                ? Float(gameModel.state.currentJobProgress) / Float(job.nailsRequired)
                : 0
            cell.configure(
                title: job.name,
                detail: ProgressionReveal.jobDetail(job),
                titleColor: ConstructionTheme.blueprint,
                accessory: .none,
                leadingImage: DesignArt.tile(art, size: 52, wash: DesignPalette.blueprintWash),
                effect: YardRowCopy.jobCurrentEffect(
                    progress: gameModel.state.currentJobProgress,
                    required: job.nailsRequired,
                    reward: job.builderBucksReward
                ),
                progress: progress
            )
        } else if done {
            cell.configure(
                title: job.name,
                detail: job.blurb,
                titleColor: DesignPalette.sageInk,
                accessory: .checkmark,
                leadingImage: DesignArt.tile(art, size: 52, wash: DesignPalette.sageWash),
                effect: YardRowCopy.jobCompletedDetail(reward: job.builderBucksReward),
                completed: true
            )
        } else if unlocked {
            cell.configure(
                title: job.name,
                detail: job.blurb,
                accessory: .none,
                leadingImage: DesignArt.tile(art, size: 52),
                effect: YardRowCopy.jobUnlockedDetail(
                    required: job.nailsRequired,
                    reward: job.builderBucksReward
                )
            )
        } else {
            cell.configure(
                title: job.name,
                detail: YardRowCopy.jobLockedDetail(),
                titleColor: ConstructionTheme.inkSecondary,
                detailColor: DesignPalette.walnutMuted,
                accessory: .locked,
                leadingImage: DesignArt.tile(art, size: 52, wash: DesignPalette.cream)
            )
        }
    }

    private func configureActiveWorkOrder(_ cell: YardItemCell) {
        guard let job = gameModel.currentJob,
              gameModel.isOnWorkOrder else {
            cell.configure(
                title: "Work Orders",
                detail: "Locked — complete every job chapter, including \(YardRowCopy.renovationUnlockJobName), to unlock repeatable Work Orders.",
                accessory: .locked,
                leadingImage: DesignArt.tile(.job(jobID: nil), size: 52, wash: DesignPalette.cream)
            )
            return
        }
        let progress = job.nailsRequired > 0
            ? Float(gameModel.state.currentJobProgress) / Float(job.nailsRequired)
            : 0
        cell.configure(
            title: job.name,
            detail: ProgressionReveal.jobDetail(job),
            titleColor: ConstructionTheme.blueprint,
            accessory: .none,
            leadingImage: DesignArt.tile(.job(jobID: nil), size: 52, wash: DesignPalette.blueprintWash),
            effect: YardRowCopy.jobCurrentEffect(
                progress: gameModel.state.currentJobProgress,
                required: job.nailsRequired,
                reward: job.builderBucksReward
            ),
            progress: progress
        )
    }

    private func configureRenovation(_ cell: YardItemCell) {
        guard let summary = RenovationSummary.make(from: gameModel),
              let preview = gameModel.renovationPreview else {
            cell.configure(
                title: "Blueprint Renovation",
                detail: YardRowCopy.renovationLockedDetail(),
                titleColor: ConstructionTheme.inkSecondary,
                detailColor: DesignPalette.walnutMuted,
                accessory: .locked,
                leadingImage: DesignArt.tile(.renovated, size: 52, wash: DesignPalette.blueprintWash)
            )
            return
        }
        cell.configure(
            title: "Renovate",
            detail: YardRowCopy.renovationYardDetail(summary),
            titleColor: ConstructionTheme.blueprint,
            accessory: .buy(
                title: "Go",
                spokenTitle: "Open Blueprint Renovation. See what you gain, what resets, and what you keep.",
                enabled: true,
                tag: 0,
                target: self,
                action: #selector(renovateTapped)
            ),
            chrome: .blueprint,
            leadingImage: DesignArt.tile(.renovated, size: 52, wash: DesignPalette.blueprintWash),
            effect: YardRowCopy.renovationGainEffect(preview)
        )
        cell.accessibilityIdentifier = "renovationYardRow"
        cell.actionButton?.accessibilityIdentifier = "renovationReviewButton"
    }

    private func configurePerk(_ cell: YardItemCell, at row: Int) {
        let perk = Phase3Catalog.blueprintPerks[row]
        let rank = gameModel.blueprintPerkRank(perk.id)
        let detail = YardRowCopy.blueprintPerkDetail(
            perk: perk,
            rank: rank,
            unspentBlueprints: gameModel.state.blueprints
        )
        let rankTitle = rank >= perk.maxRank
            ? "\(perk.id.displayName) · Rank\u{00A0}\(perk.maxRank)/\(perk.maxRank)"
            : "\(perk.id.displayName) · Rank\u{00A0}\(rank)/\(perk.maxRank)"
        let rankProgress = perk.maxRank > 0 ? Float(rank) / Float(perk.maxRank) : 0
        if rank >= perk.maxRank {
            cell.configure(
                title: rankTitle,
                detail: perk.blurb,
                accessory: .checkmark,
                chrome: .blueprint,
                leadingImage: DesignArt.tile(.yardPurchase(.perk), size: 52, wash: DesignPalette.blueprintWash),
                effect: detail,
                progress: 1,
                completed: true
            )
            return
        }
        let cost = Phase3Catalog.perkRankCost(id: perk.id, nextRank: rank + 1) ?? 0
        let unspent = gameModel.state.blueprints
        let canAfford = unspent >= cost
        cell.configure(
            title: rankTitle,
            detail: perk.blurb,
            accessory: .buy(
                title: YardRowCopy.blueprintPerkButtonTitle(cost: cost, unspentBlueprints: unspent),
                spokenTitle: YardRowCopy.blueprintPerkSpokenTitle(
                    name: perk.id.displayName,
                    cost: cost,
                    unspentBlueprints: unspent
                ),
                enabled: canAfford,
                tag: row,
                target: self,
                action: #selector(buyPerkTapped(_:))
            ),
            chrome: .blueprint,
            leadingImage: DesignArt.tile(.yardPurchase(.perk), size: 52, wash: DesignPalette.blueprintWash),
            effect: detail,
            progress: rankProgress
        )
    }

    private func configureSynergy(_ cell: YardItemCell, at row: Int) {
        let synergy = Phase3Catalog.crewSynergies[row]
        let unlocked = gameModel.hasSynergy(synergy.id)
        let prereqsMet = synergy.prerequisites.allSatisfy {
            (gameModel.state.helperCounts[$0.helperID] ?? 0) >= $0.ownedRequired
        }
        let detail = YardRowCopy.crewSynergyDetail(
            synergy: synergy,
            unlocked: unlocked,
            prerequisitesMet: prereqsMet,
            liveContribution: gameModel.synergyContributionDetail(id: synergy.id)
        )
        let icon = Phase3Chrome.synergyPairImage(id: synergy.id)
        if unlocked {
            cell.configure(
                title: synergy.displayName,
                detail: detail,
                titleColor: ConstructionTheme.ink,
                accessory: .checkmark,
                chrome: .synergy,
                leadingImage: icon,
                completed: true
            )
        } else {
            let wallet = gameModel.state.builderBucks
            let canBuy = prereqsMet && wallet >= synergy.cost
            cell.configure(
                title: synergy.displayName,
                detail: detail,
                titleColor: prereqsMet ? ConstructionTheme.ink : ConstructionTheme.inkSecondary,
                accessory: .buy(
                    title: YardRowCopy.buyButtonTitle(cost: synergy.cost, wallet: wallet),
                    spokenTitle: YardRowCopy.buySpokenTitle(
                        itemName: synergy.displayName,
                        cost: synergy.cost,
                        wallet: wallet
                    ),
                    enabled: canBuy,
                    tag: row,
                    target: self,
                    action: #selector(buySynergyTapped(_:))
                ),
                chrome: .synergy,
                leadingImage: icon
            )
        }
    }

    @objc private func buyHandleTapped(_ sender: UIButton) {
        let result = gameModel.buyNextHandle()
        showPurchaseToast(result, kind: .handle)
        refreshHeader()
        delegate?.yardDidChangeGameState()
    }

    @objc private func buyHelperTapped(_ sender: UIButton) {
        let helper = GameCatalog.helpers[sender.tag]
        let result = gameModel.buyHelper(id: helper.id, quantity: buyQuantity)
        showPurchaseToast(result, kind: .helper(id: helper.id))
        refreshHeader()
        delegate?.yardDidChangeGameState()
    }

    @objc private func buyPerkTapped(_ sender: UIButton) {
        let perk = Phase3Catalog.blueprintPerks[sender.tag]
        let result = gameModel.buyBlueprintPerkRank(perk.id)
        showPurchaseToast(result, kind: .perk)
        refreshHeader()
        delegate?.yardDidChangeGameState()
    }

    @objc private func buySynergyTapped(_ sender: UIButton) {
        let synergy = Phase3Catalog.crewSynergies[sender.tag]
        let result = gameModel.buyCrewSynergy(synergy.id)
        showPurchaseToast(result, kind: .synergy)
        refreshHeader()
        delegate?.yardDidChangeGameState()
    }

    @objc private func renovateTapped() {
        guard let summary = RenovationSummary.make(from: gameModel) else { return }
        let controller = RenovationConfirmViewController(gameModel: gameModel, summary: summary)
        controller.delegate = self
        present(controller, animated: true)
    }

    private func showPurchaseToast(_ result: PurchaseResult, kind: YardPurchaseKind) {
        Phase3Chrome.showCelebration(
            .yardPurchase(message: result.message, success: result.success, kind: kind),
            in: view
        ) {
            $0.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -16)
        }
    }
}

extension YardViewController: RenovationConfirmViewControllerDelegate {
    func renovationConfirmDidCancel(_ controller: RenovationConfirmViewController) {}

    func renovationConfirmDidComplete(_ controller: RenovationConfirmViewController, result: RenovationResult) {
        refreshHeader()
        if result.success {
            // Major flourish on the Yard first; jobsite HUD refreshes via delegate.
            CelebrationPresenter.presentFlourish(
                .renovationComplete(
                    blueprintsEarned: result.blueprintsEarned,
                    message: result.message,
                    starterToolboxBucks: Phase3Catalog.starterToolboxBuilderBucks(
                        rank: gameModel.blueprintPerkRank(.starterToolbox)
                    )
                ),
                in: view
            )
        } else {
            Phase3Chrome.showCelebration(
                .yardPurchase(message: result.message, success: false),
                in: view
            ) {
                $0.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -16)
            }
        }
        delegate?.yardDidRequestBlueprintRenovation()
    }
}

private extension Array {
    subscript(safe index: Int) -> Element? {
        guard indices.contains(index) else { return nil }
        return self[index]
    }
}
