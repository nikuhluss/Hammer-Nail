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

/// Egg, Inc.–inspired yard row: clean card, title, big-number effect line, short blurb, optional progress, cost button.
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
    private var buyButton: UIButton?
    private var leadingWidth: NSLayoutConstraint?

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        selectionStyle = .none
        backgroundColor = ConstructionTheme.cardFill
        contentView.layoutMargins = UIEdgeInsets(top: 10, left: 14, bottom: 10, right: 14)

        titleLabel.font = ConstructionTheme.yardTitleFont()
        titleLabel.textColor = ConstructionTheme.ink
        titleLabel.numberOfLines = 0
        titleLabel.adjustsFontForContentSizeCategory = true
        titleLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        // Egg, Inc. research rows lead with a scannable effect number line.
        effectLabel.font = ConstructionTheme.yardHeaderFont()
        effectLabel.textColor = ConstructionTheme.ink
        effectLabel.numberOfLines = 0
        effectLabel.adjustsFontForContentSizeCategory = true
        effectLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        effectLabel.isHidden = true

        detailLabel.font = ConstructionTheme.yardBodyFont()
        detailLabel.textColor = ConstructionTheme.inkSecondary
        detailLabel.numberOfLines = 0
        detailLabel.adjustsFontForContentSizeCategory = true
        detailLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        progressView.progressTintColor = ConstructionTheme.safetyOrange
        progressView.trackTintColor = ConstructionTheme.steel.withAlphaComponent(0.28)
        progressView.isHidden = true
        progressView.heightAnchor.constraint(equalToConstant: 6).isActive = true

        leadingIcon.contentMode = .scaleAspectFit
        leadingIcon.setContentHuggingPriority(.required, for: .horizontal)
        leadingIcon.translatesAutoresizingMaskIntoConstraints = false
        leadingWidth = leadingIcon.widthAnchor.constraint(equalToConstant: 0)

        textStack.axis = .vertical
        textStack.spacing = 3
        textStack.alignment = .fill
        textStack.addArrangedSubview(titleLabel)
        textStack.addArrangedSubview(effectLabel)
        textStack.addArrangedSubview(detailLabel)
        textStack.addArrangedSubview(progressView)
        textStack.setCustomSpacing(6, after: detailLabel)

        rowStack.axis = .horizontal
        rowStack.spacing = 12
        rowStack.alignment = .center
        rowStack.addArrangedSubview(leadingIcon)
        rowStack.addArrangedSubview(textStack)
        rowStack.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(rowStack)

        NSLayoutConstraint.activate([
            leadingWidth!,
            leadingIcon.heightAnchor.constraint(equalToConstant: 44),
            rowStack.topAnchor.constraint(equalTo: contentView.layoutMarginsGuide.topAnchor),
            rowStack.bottomAnchor.constraint(equalTo: contentView.layoutMarginsGuide.bottomAnchor),
            rowStack.leadingAnchor.constraint(equalTo: contentView.layoutMarginsGuide.leadingAnchor),
            rowStack.trailingAnchor.constraint(equalTo: contentView.layoutMarginsGuide.trailingAnchor)
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        accessoryType = .none
        accessoryView = nil
        buyButton = nil
        leadingIcon.image = nil
        leadingWidth?.constant = 0
        backgroundColor = ConstructionTheme.cardFill
        contentView.backgroundColor = .clear
        layer.borderWidth = 0
        titleLabel.textColor = ConstructionTheme.ink
        effectLabel.textColor = ConstructionTheme.ink
        detailLabel.textColor = ConstructionTheme.inkSecondary
        titleLabel.font = ConstructionTheme.yardTitleFont()
        effectLabel.font = ConstructionTheme.yardHeaderFont()
        detailLabel.font = ConstructionTheme.yardBodyFont()
        effectLabel.text = nil
        effectLabel.isHidden = true
        detailLabel.attributedText = nil
        progressView.progress = 0
        progressView.isHidden = true
    }

    func configure(
        title: String,
        detail: String,
        titleColor: UIColor = ConstructionTheme.ink,
        detailColor: UIColor = ConstructionTheme.inkSecondary,
        accessory: YardAccessory,
        chrome: ChromeStyle = .standard,
        leadingImage: UIImage? = nil,
        effect: String? = nil,
        progress: Float? = nil
    ) {
        titleLabel.text = title
        detailLabel.text = detail
        titleLabel.textColor = titleColor
        detailLabel.textColor = detailColor

        if let effect, !effect.isEmpty {
            effectLabel.isHidden = false
            effectLabel.attributedText = Self.boldingNumbers(in: effect, color: titleColor == ConstructionTheme.inkSecondary ? ConstructionTheme.ink : titleColor)
        } else {
            effectLabel.isHidden = true
            effectLabel.text = nil
        }

        if let progress {
            progressView.isHidden = false
            progressView.progress = min(max(progress, 0), 1)
        } else {
            progressView.isHidden = true
        }

        leadingIcon.image = leadingImage
        leadingWidth?.constant = leadingImage == nil ? 0 : 44

        var bg = UIBackgroundConfiguration.listCell()
        switch chrome {
        case .standard:
            bg.backgroundColor = ConstructionTheme.cardFill
            bg.cornerRadius = 12
            backgroundConfiguration = bg
        case .blueprint:
            bg.backgroundColor = Phase3Chrome.blueprintNavy
            bg.cornerRadius = 12
            backgroundConfiguration = bg
            titleLabel.textColor = Phase3Chrome.blueprintInk
            effectLabel.textColor = Phase3Chrome.brass
            detailLabel.textColor = UIColor(red: 0.78, green: 0.88, blue: 0.98, alpha: 1)
            progressView.progressTintColor = Phase3Chrome.brass
            progressView.trackTintColor = UIColor.white.withAlphaComponent(0.18)
        case .synergy:
            bg.backgroundColor = ConstructionTheme.cardFill
            bg.strokeColor = ConstructionTheme.hardHat.withAlphaComponent(0.65)
            bg.strokeWidth = 1.5
            bg.cornerRadius = 12
            backgroundConfiguration = bg
            detailLabel.attributedText = Self.boldingNumbers(in: detail, color: detailColor)
        }

        switch accessory {
        case .none:
            accessoryType = .none
            accessoryView = nil
        case .checkmark:
            accessoryType = .checkmark
            accessoryView = nil
            tintColor = chrome == .blueprint ? Phase3Chrome.brass : ConstructionTheme.safetyOrange
        case .buy(let title, let spokenTitle, let enabled, let tag, let target, let action):
            accessoryType = .none
            let button = makeBuyButton(
                title: title,
                spokenTitle: spokenTitle,
                enabled: enabled,
                blueprint: chrome == .blueprint
            )
            button.tag = tag
            button.addTarget(target, action: action, for: .touchUpInside)
            accessoryView = button
            buyButton = button
        }
    }

    private static func boldingNumbers(in text: String, color: UIColor) -> NSAttributedString {
        let body = ConstructionTheme.yardBodyFont()
        let result = NSMutableAttributedString(string: text, attributes: [.font: body, .foregroundColor: color])
        guard let descriptor = body.fontDescriptor.withSymbolicTraits(.traitBold) else { return result }
        // Size 0 keeps the already-scaled Dynamic Type size.
        let bold = UIFont(descriptor: descriptor, size: 0)
        var start = text.startIndex
        while let range = text.range(of: "[+]?[0-9][0-9.,]*[KMB]?(%|×|/s)?", options: .regularExpression, range: start..<text.endIndex) {
            result.addAttributes([.font: bold, .foregroundColor: ConstructionTheme.ink], range: NSRange(range, in: text))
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
        var config = UIButton.Configuration.filled()
        config.title = title
        // Set explicitly: UIKit washes out base colors when the button is disabled.
        if blueprint {
            config.background.backgroundColor = enabled ? Phase3Chrome.brass : ConstructionTheme.sawdust
        } else {
            config.background.backgroundColor = enabled ? ConstructionTheme.safetyOrange : ConstructionTheme.sawdust
        }
        config.contentInsets = NSDirectionalEdgeInsets(top: 10, leading: 14, bottom: 10, trailing: 14)
        config.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { incoming in
            var outgoing = incoming
            outgoing.font = ConstructionTheme.yardBuyFont()
            if blueprint {
                outgoing.foregroundColor = enabled ? Phase3Chrome.brassInk : ConstructionTheme.inkSecondary
            } else {
                outgoing.foregroundColor = enabled ? .white : ConstructionTheme.inkSecondary
            }
            return outgoing
        }
        button.configuration = config
        button.isEnabled = enabled
        button.accessibilityLabel = spokenTitle ?? (enabled ? "Buy for \(title) Builder Bucks" : "Can't afford \(title)")
        button.sizeToFit()
        return button
    }
}

enum YardAccessory {
    case none
    case checkmark
    case buy(title: String, spokenTitle: String? = nil, enabled: Bool, tag: Int, target: Any?, action: Selector)
}

final class YardViewController: UIViewController {

    weak var delegate: YardViewControllerDelegate?
    private let gameModel: GameModel
    private let segmentedControl = UISegmentedControl(items: ["Handles", "Helpers", "Perks", "Jobs"])
    private let buyQuantityControl = UISegmentedControl(items: HelperBuyQuantity.allCases.map(\.title))
    private let tableView = UITableView(frame: .zero, style: .insetGrouped)
    private let bucksLabel = UILabel()
    private var buyQuantity: HelperBuyQuantity = .one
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
        view.backgroundColor = ConstructionTheme.sawdust
        title = "Contractor Yard"
        navigationItem.rightBarButtonItem = UIBarButtonItem(
            barButtonSystemItem: .done,
            target: self,
            action: #selector(closeTapped)
        )
        if let nav = navigationController {
            ConstructionTheme.applyReadableNavigationBar(to: nav)
        }

        bucksLabel.font = ConstructionTheme.yardHeaderFont()
        bucksLabel.textColor = ConstructionTheme.ink
        bucksLabel.textAlignment = .center
        bucksLabel.adjustsFontForContentSizeCategory = true
        bucksLabel.numberOfLines = 0
        bucksLabel.accessibilityTraits = .header
        bucksLabel.translatesAutoresizingMaskIntoConstraints = false

        let segmentFont = ConstructionTheme.yardMetaFont()
        rebuildSegmentControl(preservingSelection: false)
        applySegmentStyle(segmentedControl, font: segmentFont)
        segmentedControl.selectedSegmentTintColor = ConstructionTheme.hardHat
        segmentedControl.addTarget(self, action: #selector(segmentChanged), for: .valueChanged)
        segmentedControl.translatesAutoresizingMaskIntoConstraints = false

        applySegmentStyle(buyQuantityControl, font: segmentFont)
        buyQuantityControl.selectedSegmentIndex = 0
        buyQuantityControl.selectedSegmentTintColor = ConstructionTheme.safetyOrange
        buyQuantityControl.addTarget(self, action: #selector(buyQuantityChanged), for: .valueChanged)
        buyQuantityControl.translatesAutoresizingMaskIntoConstraints = false
        buyQuantityControl.isHidden = true
        buyQuantityControl.accessibilityLabel = "Helper buy quantity"

        tableView.dataSource = self
        tableView.delegate = self
        tableView.register(YardItemCell.self, forCellReuseIdentifier: YardItemCell.identifier)
        tableView.backgroundColor = .clear
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = 88
        tableView.translatesAutoresizingMaskIntoConstraints = false

        view.addSubview(bucksLabel)
        view.addSubview(segmentedControl)
        view.addSubview(buyQuantityControl)
        view.addSubview(tableView)

        NSLayoutConstraint.activate([
            bucksLabel.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 10),
            bucksLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            bucksLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),

            segmentedControl.topAnchor.constraint(equalTo: bucksLabel.bottomAnchor, constant: 14),
            segmentedControl.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            segmentedControl.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            segmentedControl.heightAnchor.constraint(greaterThanOrEqualToConstant: 36),

            buyQuantityControl.topAnchor.constraint(equalTo: segmentedControl.bottomAnchor, constant: 10),
            buyQuantityControl.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            buyQuantityControl.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            buyQuantityControl.heightAnchor.constraint(greaterThanOrEqualToConstant: 32),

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
        bucksLabel.font = ConstructionTheme.yardHeaderFont()
        let segmentFont = ConstructionTheme.yardMetaFont()
        applySegmentStyle(segmentedControl, font: segmentFont)
        applySegmentStyle(buyQuantityControl, font: segmentFont)
        tableView.reloadData()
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
    }

    @objc private func buyQuantityChanged() {
        let index = buyQuantityControl.selectedSegmentIndex
        buyQuantity = HelperBuyQuantity.allCases[safe: index] ?? .one
        refreshHeader()
    }

    private func applySegmentStyle(_ control: UISegmentedControl, font: UIFont) {
        control.setTitleTextAttributes(
            [.font: font, .foregroundColor: ConstructionTheme.inkSecondary],
            for: .normal
        )
        control.setTitleTextAttributes(
            [.font: font, .foregroundColor: ConstructionTheme.ink],
            for: .selected
        )
    }

    private func refreshHeader() {
        rebuildSegmentControl(preservingSelection: true)
        var lines = ["Builder Bucks: \(ConstructionTheme.formatBucks(gameModel.state.builderBucks))"]
        if gameModel.state.totalBlueprintsEarned > 0 || gameModel.state.blueprints > 0 {
            let pct = Int((gameModel.blueprintMultiplier * 100).rounded())
            lines.append(
                "Blueprints: \(gameModel.state.blueprints) unspent · \(gameModel.state.totalBlueprintsEarned) lifetime (\(pct)% production)"
            )
        }
        bucksLabel.text = lines.joined(separator: "\n")
        updateQuantityControlVisibility()
        tableView.reloadData()
    }

    /// Perks stay hidden until Blueprints / Renovation are meaningful.
    private func rebuildSegmentControl(preservingSelection: Bool) {
        let showPerks = ProgressionReveal.showsPerksTab(
            state: gameModel.state,
            canRenovate: gameModel.canRenovate
        )
        let previous = preservingSelection ? currentSegment : .handles
        let titles = showPerks
            ? ["Handles", "Helpers", "Perks", "Jobs"]
            : ["Handles", "Helpers", "Jobs"]
        guard segmentedControl.numberOfSegments != titles.count
                || (0..<titles.count).contains(where: { segmentedControl.titleForSegment(at: $0) != titles[$0] }) else {
            return
        }
        segmentedControl.removeAllSegments()
        for (index, title) in titles.enumerated() {
            segmentedControl.insertSegment(withTitle: title, at: index, animated: false)
        }
        applySegmentStyle(segmentedControl, font: ConstructionTheme.yardMetaFont())
        let mapped: Segment
        if showPerks {
            mapped = previous
        } else if previous == .perks {
            mapped = .jobs
        } else if previous == .jobs {
            mapped = .jobs
        } else {
            mapped = previous
        }
        segmentedControl.selectedSegmentIndex = segmentControlIndex(for: mapped, showPerks: showPerks)
    }

    private func segmentControlIndex(for segment: Segment, showPerks: Bool) -> Int {
        switch segment {
        case .handles: return 0
        case .helpers: return 1
        case .perks: return showPerks ? 2 : 0
        case .jobs: return showPerks ? 3 : 2
        }
    }

    private var currentSegment: Segment {
        let showPerks = ProgressionReveal.showsPerksTab(
            state: gameModel.state,
            canRenovate: gameModel.canRenovate
        )
        let index = segmentedControl.selectedSegmentIndex
        if showPerks {
            return Segment(rawValue: index) ?? .handles
        }
        switch index {
        case 0: return .handles
        case 1: return .helpers
        default: return .jobs
        }
    }

    /// Jobs tab rows: all main chapters, plus active Work Order when unlocked, plus Renovation when available.
    private var jobsTabRowCount: Int {
        var count = GameCatalog.jobs.count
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
        case .helpers:
            return ProgressionReveal.showsSynergiesSection(state: gameModel.state) ? 2 : 1
        default:
            return 1
        }
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        switch currentSegment {
        case .handles:
            return GameCatalog.handles.count
        case .helpers:
            return section == HelperSection.crew.rawValue
                ? GameCatalog.helpers.count
                : Phase3Catalog.crewSynergies.count
        case .perks:
            return Phase3Catalog.blueprintPerks.count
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
            configureHandle(cell, at: indexPath.row)
        case .helpers:
            if indexPath.section == HelperSection.synergies.rawValue {
                configureSynergy(cell, at: indexPath.row)
            } else {
                configureHelper(cell, at: indexPath.row)
            }
        case .perks:
            configurePerk(cell, at: indexPath.row)
        case .jobs:
            configureJobTab(cell, at: indexPath.row)
        }

        return cell
    }

    func tableView(_ tableView: UITableView, viewForHeaderInSection section: Int) -> UIView? {
        switch currentSegment {
        case .perks:
            let blueprint = Phase3Chrome.blueprintSectionContainer(
                title: "BLUEPRINT PERK TREE\nUnspent Blueprints · kept through Renovation"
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

        let label = UILabel()
        label.font = ConstructionTheme.yardSectionFont()
        label.textColor = ConstructionTheme.ink
        label.adjustsFontForContentSizeCategory = true
        label.numberOfLines = 0
        switch currentSegment {
        case .handles:
            label.text = "JOURNEYMAN HANDLES\nMore nails per tap — buy the next grip in order"
        case .helpers:
            label.text = section == HelperSection.synergies.rawValue
                ? "CREW SYNERGIES\nPermanent pair bonuses once crew sizes match"
                : "IDLE HELPERS\nHire crew that drive nails while you’re away"
        case .perks:
            label.text = "BLUEPRINT PERK TREE"
        case .jobs:
            label.text = "CONTRACTOR JOB BOARD\nFinish chapters to earn Builder Bucks"
        }
        let container = UIView()
        label.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(label)
        NSLayoutConstraint.activate([
            label.topAnchor.constraint(equalTo: container.topAnchor, constant: 8),
            label.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -4),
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
        let icon = UIImage(systemName: "hammer.fill")

        if owned {
            cell.configure(
                title: handle.name,
                detail: "Owned · \(handle.blurb)",
                titleColor: ConstructionTheme.ink,
                accessory: .checkmark,
                leadingImage: icon,
                effect: effect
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
                detailColor: ConstructionTheme.steel,
                accessory: .none,
                leadingImage: icon,
                effect: effect
            )
        }
    }

    private func configureHelper(_ cell: YardItemCell, at row: Int) {
        let helper = GameCatalog.helpers[row]
        let owned = gameModel.state.helperCounts[helper.id] ?? 0
        let unlocked = ProgressionReveal.isHelperUnlocked(id: helper.id, state: gameModel.state)
        let milestone = GameCatalog.crewMilestoneMultiplier(owned: owned)
        let each = helper.nailsPerSecond * milestone
        let total = each * Double(owned)
        let effect = YardRowCopy.helperEffectLine(
            eachPerSecond: each,
            totalPerSecond: total,
            owned: owned,
            milestoneMultiplier: milestone
        )
        let milestoneProgress = YardRowCopy.helperMilestoneProgress(owned: owned)
        let icon = UIImage(systemName: unlocked ? "person.3.fill" : "lock.fill")

        guard unlocked else {
            cell.configure(
                title: helper.name,
                detail: ProgressionReveal.helperLockedDetail(id: helper.id),
                titleColor: ConstructionTheme.inkSecondary,
                detailColor: ConstructionTheme.steel,
                accessory: .none,
                leadingImage: icon,
                effect: effect
            )
            return
        }

        let quote = gameModel.helperBulkQuote(id: helper.id, buyQuantity: buyQuantity)
        let wallet = gameModel.state.builderBucks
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
            leadingImage: icon,
            effect: effect,
            progress: milestoneProgress
        )
    }

    private func configureJobTab(_ cell: YardItemCell, at row: Int) {
        let mainCount = GameCatalog.jobs.count
        if row < mainCount {
            configureJob(cell, at: row)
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
        let done = row < gameModel.state.currentJobIndex

        if isCurrent {
            let progress = job.nailsRequired > 0
                ? Float(gameModel.state.currentJobProgress) / Float(job.nailsRequired)
                : 0
            cell.configure(
                title: "▶ \(job.name)",
                detail: job.blurb,
                titleColor: ConstructionTheme.blueprint,
                accessory: .none,
                leadingImage: UIImage(systemName: "list.clipboard.fill"),
                effect: YardRowCopy.jobCurrentEffect(
                    progress: gameModel.state.currentJobProgress,
                    required: job.nailsRequired,
                    reward: job.builderBucksReward
                ),
                progress: progress
            )
        } else if done {
            cell.configure(
                title: "✓ \(job.name)",
                detail: job.blurb,
                titleColor: UIColor(red: 0.12, green: 0.45, blue: 0.22, alpha: 1),
                accessory: .none,
                leadingImage: UIImage(systemName: "checkmark.seal.fill"),
                effect: YardRowCopy.jobCompletedDetail(reward: job.builderBucksReward),
                progress: 1
            )
        } else if unlocked {
            cell.configure(
                title: job.name,
                detail: job.blurb,
                accessory: .none,
                leadingImage: UIImage(systemName: "list.clipboard"),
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
                detailColor: ConstructionTheme.steel,
                accessory: .none,
                leadingImage: UIImage(systemName: "lock.fill")
            )
        }
    }

    private func configureActiveWorkOrder(_ cell: YardItemCell) {
        guard let job = gameModel.currentJob,
              gameModel.isOnWorkOrder else {
            cell.configure(
                title: "Work Orders",
                detail: "Locked — complete every job chapter, including \(YardRowCopy.renovationUnlockJobName), to unlock repeatable Work Orders.",
                accessory: .none
            )
            return
        }
        let progress = job.nailsRequired > 0
            ? Float(gameModel.state.currentJobProgress) / Float(job.nailsRequired)
            : 0
        cell.configure(
            title: "▶ \(job.name)",
            detail: job.blurb,
            titleColor: ConstructionTheme.blueprint,
            accessory: .none,
            leadingImage: UIImage(systemName: "arrow.triangle.2.circlepath"),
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
                detailColor: ConstructionTheme.steel,
                accessory: .none,
                leadingImage: UIImage(systemName: "scroll.fill")
            )
            return
        }
        // Plain-language pitch on the Yard row; full KEEP/RESET screen opens on tap.
        cell.configure(
            title: "Blueprint Renovation",
            detail: YardRowCopy.renovationYardDetail(summary),
            titleColor: ConstructionTheme.blueprint,
            accessory: .buy(
                title: "Review",
                spokenTitle: "Open Blueprint Renovation. See what you gain, what resets, and what you keep.",
                enabled: true,
                tag: 0,
                target: self,
                action: #selector(renovateTapped)
            ),
            chrome: .blueprint,
            leadingImage: UIImage(systemName: "scroll.fill"),
            effect: YardRowCopy.renovationGainEffect(preview)
        )
        cell.accessibilityIdentifier = "renovationYardRow"
        cell.accessoryView?.accessibilityIdentifier = "renovationReviewButton"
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
                leadingImage: UIImage(systemName: "star.circle.fill"),
                effect: detail,
                progress: 1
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
            leadingImage: UIImage(systemName: "star.circle"),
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
                title: "✓ \(synergy.displayName)",
                detail: detail,
                titleColor: ConstructionTheme.ink,
                accessory: .checkmark,
                chrome: .synergy,
                leadingImage: icon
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
