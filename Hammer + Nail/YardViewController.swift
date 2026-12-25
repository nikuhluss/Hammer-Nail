//
//  YardViewController.swift
//  Hammer + Nail
//
//  Spend Builder Bucks on handle upgrades and idle helpers.
//

import UIKit

protocol YardViewControllerDelegate: AnyObject {
    func yardDidChangeGameState()
}

/// High-contrast yard row with Dynamic Type — avoids washed-out default secondary labels.
final class YardItemCell: UITableViewCell {
    static let identifier = "YardItemCell"

    private let titleLabel = UILabel()
    private let detailLabel = UILabel()
    private let textStack = UIStackView()
    private var buyButton: UIButton?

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

        textStack.axis = .vertical
        textStack.spacing = 4
        textStack.alignment = .fill
        textStack.addArrangedSubview(titleLabel)
        textStack.addArrangedSubview(detailLabel)
        textStack.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(textStack)

        NSLayoutConstraint.activate([
            textStack.topAnchor.constraint(equalTo: contentView.layoutMarginsGuide.topAnchor),
            textStack.bottomAnchor.constraint(equalTo: contentView.layoutMarginsGuide.bottomAnchor),
            textStack.leadingAnchor.constraint(equalTo: contentView.layoutMarginsGuide.leadingAnchor),
            textStack.trailingAnchor.constraint(equalTo: contentView.layoutMarginsGuide.trailingAnchor)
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
        accessory: YardAccessory
    ) {
        titleLabel.text = title
        detailLabel.text = detail
        titleLabel.textColor = titleColor
        detailLabel.textColor = detailColor

        switch accessory {
        case .none:
            accessoryType = .none
            accessoryView = nil
        case .checkmark:
            accessoryType = .checkmark
            accessoryView = nil
            tintColor = ConstructionTheme.safetyOrange
        case .buy(let title, let enabled, let tag, let target, let action):
            accessoryType = .none
            let button = makeBuyButton(title: title, enabled: enabled)
            button.tag = tag
            button.addTarget(target, action: action, for: .touchUpInside)
            accessoryView = button
            buyButton = button
        }
    }

    private func makeBuyButton(title: String, enabled: Bool) -> UIButton {
        let button = UIButton(type: .system)
        var config = UIButton.Configuration.filled()
        config.title = title
        config.baseForegroundColor = .white
        config.baseBackgroundColor = enabled ? ConstructionTheme.safetyOrange : .systemGray
        config.contentInsets = NSDirectionalEdgeInsets(top: 10, leading: 14, bottom: 10, trailing: 14)
        config.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { incoming in
            var outgoing = incoming
            outgoing.font = ConstructionTheme.yardBuyFont()
            return outgoing
        }
        button.configuration = config
        button.isEnabled = enabled
        button.accessibilityLabel = enabled ? "Buy for \(title)" : "Cannot afford \(title)"
        button.sizeToFit()
        return button
    }
}

enum YardAccessory {
    case none
    case checkmark
    case buy(title: String, enabled: Bool, tag: Int, target: Any?, action: Selector)
}

final class YardViewController: UIViewController {

    weak var delegate: YardViewControllerDelegate?
    private let gameModel: GameModel
    private let segmentedControl = UISegmentedControl(items: ["Handles", "Helpers", "Jobs"])
    private let tableView = UITableView(frame: .zero, style: .insetGrouped)
    private let bucksLabel = UILabel()

    private enum Segment: Int {
        case handles = 0
        case helpers = 1
        case jobs = 2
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
        segmentedControl.setTitleTextAttributes(
            [.font: segmentFont, .foregroundColor: ConstructionTheme.inkSecondary],
            for: .normal
        )
        segmentedControl.setTitleTextAttributes(
            [.font: segmentFont, .foregroundColor: ConstructionTheme.ink],
            for: .selected
        )
        segmentedControl.selectedSegmentIndex = 0
        segmentedControl.selectedSegmentTintColor = ConstructionTheme.hardHat
        segmentedControl.addTarget(self, action: #selector(segmentChanged), for: .valueChanged)
        segmentedControl.translatesAutoresizingMaskIntoConstraints = false

        tableView.dataSource = self
        tableView.delegate = self
        tableView.register(YardItemCell.self, forCellReuseIdentifier: YardItemCell.identifier)
        tableView.backgroundColor = .clear
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = 88
        tableView.translatesAutoresizingMaskIntoConstraints = false

        view.addSubview(bucksLabel)
        view.addSubview(segmentedControl)
        view.addSubview(tableView)

        NSLayoutConstraint.activate([
            bucksLabel.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 10),
            bucksLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            bucksLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),

            segmentedControl.topAnchor.constraint(equalTo: bucksLabel.bottomAnchor, constant: 14),
            segmentedControl.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            segmentedControl.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            segmentedControl.heightAnchor.constraint(greaterThanOrEqualToConstant: 36),

            tableView.topAnchor.constraint(equalTo: segmentedControl.bottomAnchor, constant: 10),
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
        segmentedControl.setTitleTextAttributes(
            [.font: segmentFont, .foregroundColor: ConstructionTheme.inkSecondary],
            for: .normal
        )
        segmentedControl.setTitleTextAttributes(
            [.font: segmentFont, .foregroundColor: ConstructionTheme.ink],
            for: .selected
        )
        tableView.reloadData()
    }

    @objc private func closeTapped() {
        dismiss(animated: true)
    }

    @objc private func segmentChanged() {
        tableView.reloadData()
    }

    private func refreshHeader() {
        bucksLabel.text = "Builder Bucks: \(ConstructionTheme.formatBucks(gameModel.state.builderBucks))"
        tableView.reloadData()
    }

    private var currentSegment: Segment {
        Segment(rawValue: segmentedControl.selectedSegmentIndex) ?? .handles
    }
}

extension YardViewController: UITableViewDataSource, UITableViewDelegate {
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        switch currentSegment {
        case .handles:
            return GameCatalog.handles.count
        case .helpers:
            return GameCatalog.helpers.count
        case .jobs:
            return GameCatalog.jobs.count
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
            configureHelper(cell, at: indexPath.row)
        case .jobs:
            configureJob(cell, at: indexPath.row)
        }

        return cell
    }

    func tableView(_ tableView: UITableView, viewForHeaderInSection section: Int) -> UIView? {
        let label = UILabel()
        label.font = ConstructionTheme.yardSectionFont()
        label.textColor = ConstructionTheme.ink
        label.adjustsFontForContentSizeCategory = true
        label.numberOfLines = 0
        switch currentSegment {
        case .handles:
            label.text = "JOURNEYMAN HANDLES"
        case .helpers:
            label.text = "IDLE HELPERS — NAILS PER SECOND"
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
        let cost = gameModel.helperCost(id: helper.id)
        let canAfford = gameModel.state.builderBucks >= cost
        cell.configure(
            title: YardRowCopy.helperTitle(name: helper.name, owned: owned),
            detail: YardRowCopy.helperDetail(nailsPerSecond: helper.nailsPerSecond, blurb: helper.blurb),
            accessory: .buy(
                title: YardRowCopy.buyButtonTitle(cost: cost),
                enabled: canAfford,
                tag: row,
                target: self,
                action: #selector(buyHelperTapped(_:))
            )
        )
    }

    private func configureJob(_ cell: YardItemCell, at row: Int) {
        let job = GameCatalog.jobs[row]
        let unlocked = row <= gameModel.state.currentJobIndex
        let isCurrent = row == gameModel.state.currentJobIndex && !gameModel.isAllJobsComplete
        let done = row < gameModel.state.currentJobIndex
            || (gameModel.isAllJobsComplete && row < GameCatalog.jobs.count)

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
        } else if done || (gameModel.isAllJobsComplete && unlocked) {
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

    @objc private func buyHandleTapped(_ sender: UIButton) {
        let result = gameModel.buyNextHandle()
        showToast(result.message)
        refreshHeader()
        delegate?.yardDidChangeGameState()
    }

    @objc private func buyHelperTapped(_ sender: UIButton) {
        let helper = GameCatalog.helpers[sender.tag]
        let result = gameModel.buyHelper(id: helper.id)
        showToast(result.message)
        refreshHeader()
        delegate?.yardDidChangeGameState()
    }

    private func showToast(_ message: String) {
        let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
        present(alert, animated: true)
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.1) {
            alert.dismiss(animated: true)
        }
    }
}
