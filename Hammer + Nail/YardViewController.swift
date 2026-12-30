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
    private let bucksLabel = UILabel()
    private let walletStack = UIStackView()
    private var buyQuantity: HelperBuyQuantity = .one
    private var handleOrder: [Int] = []
    private var helperOrder: [Int] = []
    private var synergyOrder: [Int] = []
    private var perkOrder: [Int] = []
    private var jobOrder: [Int] = []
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

        bucksLabel.font = ConstructionTheme.yardHeaderFont()
        bucksLabel.textColor = ConstructionTheme.ink
        bucksLabel.textAlignment = .natural
        bucksLabel.adjustsFontForContentSizeCategory = true
        bucksLabel.numberOfLines = 0
        bucksLabel.accessibilityTraits = .header

        walletStack.addArrangedSubview(DesignArt.imageView(.coin, size: 36))
        walletStack.addArrangedSubview(bucksLabel)
        walletStack.alignment = .center
        walletStack.spacing = DesignSpacing.sm
        walletStack.isLayoutMarginsRelativeArrangement = true
        walletStack.directionalLayoutMargins = NSDirectionalEdgeInsets(top: 10, leading: 14, bottom: 10, trailing: 18)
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
        let balance = NSMutableAttributedString(
            string: ShortNumberFormatter.string(gameModel.state.builderBucks),
            attributes: [
                .font: DesignTypography.rounded(.title3, weight: .heavy, maximumPointSize: 32).withMonospacedDigits,
                .foregroundColor: DesignPalette.walnut
            ]
        )
        if gameModel.state.totalBlueprintsEarned > 0 || gameModel.state.blueprints > 0 {
            let pct = Int((gameModel.blueprintMultiplier * 100).rounded())
            balance.append(NSAttributedString(
                string: "\n\(BlueprintCopy.walletLine(unspent: gameModel.state.blueprints, lifetime: gameModel.state.totalBlueprintsEarned, multiplierPercent: pct))",
                attributes: [
                    .font: DesignTypography.rounded(.footnote, weight: .semibold, maximumPointSize: 22).withMonospacedDigits,
                    .foregroundColor: DesignPalette.blueprint
                ]
            ))
        }
        bucksLabel.attributedText = balance
        bucksLabel.accessibilityLabel = "\(ShortNumberFormatter.spoken(gameModel.state.builderBucks)) Builder Bucks"
        if segmentedControl.numberOfSegments == 3, ProgressionReveal.showsPerksTab(state: gameModel.state) {
            segmentedControl.insertSegment(withTitle: "Perks", at: Segment.perks.rawValue, animated: false)
            DesignChrome.styleSegmentedControl(segmentedControl)
        }
        rebuildOrders()
        updateQuantityControlVisibility()
        tableView.reloadData()
        maybeShowBlueprintsTip()
    }

    private func rebuildOrders() {
        let wallet = gameModel.state.builderBucks
        handleOrder = ShopListOrdering.sortedHandleIndices(handleTier: gameModel.state.handleTier, wallet: wallet)
        helperOrder = ShopListOrdering.sortedHelperIndices(
            visibleCount: ProgressionReveal.visibleHelperCount(state: gameModel.state),
            wallet: wallet,
            buyQuantity: buyQuantity,
            model: gameModel
        )
        synergyOrder = ShopListOrdering.sortedSynergyIndices(model: gameModel)
        perkOrder = ShopListOrdering.sortedPerkIndices(model: gameModel)
        jobOrder = ShopListOrdering.sortedJobIndices(
            currentJobIndex: gameModel.state.currentJobIndex,
            allMainComplete: gameModel.isAllMainJobsComplete
        )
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
        guard currentSegment == .jobs, gameModel.state.currentJobIndex > 0 else { return }
        tableView.layoutIfNeeded()
        let row = min(gameModel.state.currentJobIndex, jobsTabRowCount - 1)
        let target = gameModel.canRenovate ? jobsTabRowCount - 1 : row
        tableView.scrollToRow(at: IndexPath(row: target, section: 0), at: .middle, animated: false)
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        if initialTab == .jobs {
            initialTab = .handles
            scrollToActiveJob()
        }
    }

    /// Jobs tab rows: ordered main chapters, plus Work Order when unlocked, plus Renovation when available.
    private var jobsTabRowCount: Int {
        var count = jobOrder.count
        if gameModel.isAllMainJobsComplete {
            count += 1 // active / next Work Order
        }
        if gameModel.canRenovate {
            count += 1 // Blueprint Renovation
        }
        return count
    }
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
            return handleOrder.count
        case .helpers:
            return section == HelperSection.crew.rawValue
                ? helperOrder.count
                : synergyOrder.count
        case .perks:
            return perkOrder.count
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
            configureHandle(cell, at: handleOrder[indexPath.row])
        case .helpers:
            if indexPath.section == HelperSection.synergies.rawValue {
                configureSynergy(cell, at: synergyOrder[indexPath.row])
            } else {
                configureHelper(cell, at: helperOrder[indexPath.row])
            }
        case .perks:
            configurePerk(cell, at: perkOrder[indexPath.row])
        case .jobs:
            configureJobTab(cell, at: indexPath.row)
        }

        return cell
    }

    func tableView(_ tableView: UITableView, viewForHeaderInSection section: Int) -> UIView? {
        switch currentSegment {
        case .perks:
            let blueprint = Phase3Chrome.blueprintSectionContainer(
                title: "Perks\n\(BlueprintCopy.oneLiner)"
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
        let mainCount = jobOrder.count
        if row < mainCount {
            configureJob(cell, at: jobOrder[row])
            return
        }

        var cursor = mainCount
        if gameModel.isAllMainJobsComplete {
            if row == cursor {
                configureActiveWorkOrder(cell)
                return
            }
            cursor += 1
        }

        if gameModel.canRenovate, row == cursor {
            configureRenovation(cell)
            return
        }

        cell.configure(title: "—", detail: "", accessory: .none)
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
