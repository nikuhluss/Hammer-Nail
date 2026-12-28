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

/// High-contrast yard row with Dynamic Type — avoids washed-out default secondary labels.
final class YardItemCell: UITableViewCell {
    static let identifier = "YardItemCell"

    enum ChromeStyle {
        case standard
        case blueprint
        case synergy
    }

    private let titleLabel = UILabel()
    private let detailLabel = UILabel()
    private let textStack = UIStackView()
    private let leadingIcon = UIImageView()
    private let rowStack = UIStackView()
    private var buyButton: UIButton?
    private var leadingWidth: NSLayoutConstraint?

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        selectionStyle = .none
        backgroundColor = ConstructionTheme.cardFill

        titleLabel.font = ConstructionTheme.yardTitleFont()
        titleLabel.textColor = ConstructionTheme.ink
        titleLabel.numberOfLines = 0
        titleLabel.adjustsFontForContentSizeCategory = true
        titleLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        detailLabel.font = ConstructionTheme.yardBodyFont()
        detailLabel.textColor = ConstructionTheme.inkSecondary
        detailLabel.numberOfLines = 0
        detailLabel.adjustsFontForContentSizeCategory = true
        detailLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        leadingIcon.contentMode = .scaleAspectFit
        leadingIcon.setContentHuggingPriority(.required, for: .horizontal)
        leadingIcon.translatesAutoresizingMaskIntoConstraints = false
        leadingWidth = leadingIcon.widthAnchor.constraint(equalToConstant: 0)

        textStack.axis = .vertical
        textStack.spacing = 4
        textStack.alignment = .fill
        textStack.addArrangedSubview(titleLabel)
        textStack.addArrangedSubview(detailLabel)

        rowStack.axis = .horizontal
        rowStack.spacing = 10
        rowStack.alignment = .center
        rowStack.addArrangedSubview(leadingIcon)
        rowStack.addArrangedSubview(textStack)
        rowStack.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(rowStack)

        NSLayoutConstraint.activate([
            leadingWidth!,
            leadingIcon.heightAnchor.constraint(equalToConstant: 40),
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
        detailLabel.textColor = ConstructionTheme.inkSecondary
        titleLabel.font = ConstructionTheme.yardTitleFont()
        detailLabel.font = ConstructionTheme.yardBodyFont()
    }

    func configure(
        title: String,
        detail: String,
        titleColor: UIColor = ConstructionTheme.ink,
        detailColor: UIColor = ConstructionTheme.inkSecondary,
        accessory: YardAccessory,
        chrome: ChromeStyle = .standard,
        leadingImage: UIImage? = nil
    ) {
        titleLabel.text = title
        detailLabel.text = detail
        titleLabel.textColor = titleColor
        detailLabel.textColor = detailColor

        leadingIcon.image = leadingImage
        leadingWidth?.constant = leadingImage == nil ? 0 : 40

        var bg = UIBackgroundConfiguration.listCell()
        switch chrome {
        case .standard:
            bg.backgroundColor = ConstructionTheme.cardFill
            backgroundConfiguration = bg
        case .blueprint:
            bg.backgroundColor = Phase3Chrome.blueprintNavy
            backgroundConfiguration = bg
            titleLabel.textColor = Phase3Chrome.blueprintInk
            detailLabel.textColor = UIColor(red: 0.78, green: 0.88, blue: 0.98, alpha: 1)
        case .synergy:
            bg.backgroundColor = ConstructionTheme.cardFill
            bg.strokeColor = ConstructionTheme.hardHat.withAlphaComponent(0.65)
            bg.strokeWidth = 1.5
            bg.cornerRadius = 10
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
        button.accessibilityLabel = spokenTitle ?? (enabled ? "Buy for \(title)" : "Cannot afford \(title)")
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
        applySegmentStyle(segmentedControl, font: segmentFont)
        segmentedControl.selectedSegmentIndex = 0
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

    private var currentSegment: Segment {
        Segment(rawValue: segmentedControl.selectedSegmentIndex) ?? .handles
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
        case .helpers: return 2
        default: return 1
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
                title: "BLUEPRINT PERK TREE\nSpend unspent Blueprints · lifetime prestige stays"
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
            label.text = "JOURNEYMAN HANDLES"
        case .helpers:
            label.text = section == HelperSection.synergies.rawValue
                ? "CREW SYNERGIES — JOBSITE PAIRINGS"
                : "IDLE HELPERS — NAILS PER SECOND"
        case .perks:
            label.text = "BLUEPRINT PERK TREE"
        case .jobs:
            label.text = "CONTRACTOR JOB BOARD"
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
        let detail = YardRowCopy.handleDetail(nailsPerHit: handle.nailsPerHit, blurb: handle.blurb)

        if owned {
            cell.configure(
                title: handle.name,
                detail: detail,
                titleColor: ConstructionTheme.ink,
                accessory: .checkmark
            )
        } else if isNext {
            let canAfford = gameModel.state.builderBucks >= handle.cost
            cell.configure(
                title: handle.name,
                detail: detail,
                accessory: .buy(
                    title: YardRowCopy.buyButtonTitle(cost: handle.cost),
                    enabled: canAfford,
                    tag: row,
                    target: self,
                    action: #selector(buyHandleTapped(_:))
                )
            )
        } else {
            cell.configure(
                title: handle.name,
                detail: "Locked — unlock earlier grips first.",
                titleColor: ConstructionTheme.inkSecondary,
                detailColor: ConstructionTheme.steel,
                accessory: .none
            )
        }
    }

    private func configureHelper(_ cell: YardItemCell, at row: Int) {
        let helper = GameCatalog.helpers[row]
        let owned = gameModel.state.helperCounts[helper.id] ?? 0
        let quote = gameModel.helperBulkQuote(id: helper.id, buyQuantity: buyQuantity)
        let milestone = GameCatalog.crewMilestoneMultiplier(owned: owned)
        cell.configure(
            title: YardRowCopy.helperTitle(name: helper.name, owned: owned),
            detail: YardRowCopy.helperDetail(
                baseNailsPerSecond: helper.nailsPerSecond,
                owned: owned,
                milestoneMultiplier: milestone,
                blurb: helper.blurb
            ),
            accessory: .buy(
                title: YardRowCopy.helperBuyButtonTitle(
                    quantity: quote.quantity,
                    totalCost: quote.totalCost,
                    buyQuantity: buyQuantity
                ),
                enabled: quote.affordable,
                tag: row,
                target: self,
                action: #selector(buyHelperTapped(_:))
            )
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
            cell.configure(
                title: "▶ \(job.name)",
                detail: YardRowCopy.jobCurrentDetail(
                    progress: gameModel.state.currentJobProgress,
                    required: job.nailsRequired,
                    reward: job.builderBucksReward
                ),
                titleColor: ConstructionTheme.blueprint,
                accessory: .none
            )
        } else if done {
            cell.configure(
                title: "✓ \(job.name)",
                detail: YardRowCopy.jobCompletedDetail(reward: job.builderBucksReward),
                titleColor: UIColor(red: 0.12, green: 0.45, blue: 0.22, alpha: 1),
                accessory: .none
            )
        } else if unlocked {
            cell.configure(
                title: job.name,
                detail: YardRowCopy.jobUnlockedDetail(
                    required: job.nailsRequired,
                    reward: job.builderBucksReward
                ),
                accessory: .none
            )
        } else {
            cell.configure(
                title: job.name,
                detail: "Finish earlier jobs to unlock",
                titleColor: ConstructionTheme.inkSecondary,
                detailColor: ConstructionTheme.steel,
                accessory: .none
            )
        }
    }

    private func configureActiveWorkOrder(_ cell: YardItemCell) {
        guard let job = gameModel.currentJob,
              gameModel.isOnWorkOrder else {
            cell.configure(title: "Work Orders", detail: "Complete all job chapters to unlock.", accessory: .none)
            return
        }
        cell.configure(
            title: "▶ \(job.name)",
            detail: YardRowCopy.jobCurrentDetail(
                progress: gameModel.state.currentJobProgress,
                required: job.nailsRequired,
                reward: job.builderBucksReward
            ),
            titleColor: ConstructionTheme.blueprint,
            accessory: .none
        )
    }

    private func configureRenovation(_ cell: YardItemCell) {
        guard let preview = gameModel.renovationPreview else {
            cell.configure(title: "Blueprint Renovation", detail: "Locked", accessory: .none)
            return
        }
        cell.configure(
            title: "Blueprint Renovation",
            detail: YardRowCopy.renovationPreviewDetail(
                preview,
                purchasedBuilderBucks: gameModel.state.purchasedBuilderBucks
            ),
            titleColor: ConstructionTheme.blueprint,
            accessory: .buy(
                title: "Renovate",
                spokenTitle: "Start Blueprint Renovation",
                enabled: true,
                tag: 0,
                target: self,
                action: #selector(renovateTapped)
            )
        )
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
        if rank >= perk.maxRank {
            cell.configure(
                title: rankTitle,
                detail: detail,
                accessory: .checkmark,
                chrome: .blueprint
            )
            return
        }
        let cost = Phase3Catalog.perkRankCost(id: perk.id, nextRank: rank + 1) ?? 0
        let canAfford = gameModel.state.blueprints >= cost
        cell.configure(
            title: rankTitle,
            detail: detail,
            accessory: .buy(
                title: "\(cost) BP",
                spokenTitle: "Spend \(cost) Blueprints on \(perk.id.displayName)",
                enabled: canAfford,
                tag: row,
                target: self,
                action: #selector(buyPerkTapped(_:))
            ),
            chrome: .blueprint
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
            let canBuy = prereqsMet && gameModel.state.builderBucks >= synergy.cost
            cell.configure(
                title: synergy.displayName,
                detail: detail,
                titleColor: prereqsMet ? ConstructionTheme.ink : ConstructionTheme.inkSecondary,
                accessory: .buy(
                    title: YardRowCopy.buyButtonTitle(cost: synergy.cost),
                    spokenTitle: "Buy \(synergy.displayName) for \(synergy.cost) Builder Bucks",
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
        showToast(result.message)
        refreshHeader()
        delegate?.yardDidChangeGameState()
    }

    @objc private func buyHelperTapped(_ sender: UIButton) {
        let helper = GameCatalog.helpers[sender.tag]
        let result = gameModel.buyHelper(id: helper.id, quantity: buyQuantity)
        showToast(result.message)
        refreshHeader()
        delegate?.yardDidChangeGameState()
    }

    @objc private func buyPerkTapped(_ sender: UIButton) {
        let perk = Phase3Catalog.blueprintPerks[sender.tag]
        let result = gameModel.buyBlueprintPerkRank(perk.id)
        showToast(result.message)
        refreshHeader()
        delegate?.yardDidChangeGameState()
    }

    @objc private func buySynergyTapped(_ sender: UIButton) {
        let synergy = Phase3Catalog.crewSynergies[sender.tag]
        let result = gameModel.buyCrewSynergy(synergy.id)
        showToast(result.message)
        refreshHeader()
        delegate?.yardDidChangeGameState()
    }

    @objc private func renovateTapped() {
        guard let preview = gameModel.renovationPreview else { return }
        let alert = UIAlertController(
            title: "Blueprint Renovation?",
            message: YardRowCopy.renovationPreviewDetail(
                preview,
                purchasedBuilderBucks: gameModel.state.purchasedBuilderBucks
            ),
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        alert.addAction(UIAlertAction(title: "Renovate", style: .destructive) { [weak self] _ in
            guard let self else { return }
            let result = self.gameModel.performBlueprintRenovation()
            self.showToast(result.message)
            self.refreshHeader()
            self.delegate?.yardDidRequestBlueprintRenovation()
        })
        present(alert, animated: true)
    }

    private func showToast(_ message: String) {
        Phase3Chrome.showToast(message: message, in: view) {
            $0.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -16)
        }
    }
}

private extension Array {
    subscript(safe index: Int) -> Element? {
        guard indices.contains(index) else { return nil }
        return self[index]
    }
}
