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

        bucksLabel.font = UIFont.systemFont(ofSize: 16, weight: .semibold)
        bucksLabel.textColor = ConstructionTheme.darkWood
        bucksLabel.textAlignment = .center
        bucksLabel.translatesAutoresizingMaskIntoConstraints = false

        segmentedControl.selectedSegmentIndex = 0
        segmentedControl.selectedSegmentTintColor = ConstructionTheme.hardHat
        segmentedControl.addTarget(self, action: #selector(segmentChanged), for: .valueChanged)
        segmentedControl.translatesAutoresizingMaskIntoConstraints = false

        tableView.dataSource = self
        tableView.delegate = self
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: "cell")
        tableView.backgroundColor = .clear
        tableView.translatesAutoresizingMaskIntoConstraints = false

        view.addSubview(bucksLabel)
        view.addSubview(segmentedControl)
        view.addSubview(tableView)

        NSLayoutConstraint.activate([
            bucksLabel.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 8),
            bucksLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            bucksLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),

            segmentedControl.topAnchor.constraint(equalTo: bucksLabel.bottomAnchor, constant: 12),
            segmentedControl.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            segmentedControl.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),

            tableView.topAnchor.constraint(equalTo: segmentedControl.bottomAnchor, constant: 8),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])

        refreshHeader()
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
        let cell = tableView.dequeueReusableCell(withIdentifier: "cell", for: indexPath)
        var content = cell.defaultContentConfiguration()
        cell.accessoryView = nil
        cell.selectionStyle = .none

        switch currentSegment {
        case .handles:
            let handle = GameCatalog.handles[indexPath.row]
            let owned = indexPath.row <= gameModel.state.handleTier
            let isNext = indexPath.row == gameModel.state.handleTier + 1
            content.text = handle.name
            content.secondaryText = "\(handle.nailsPerHit) nails/hit — \(handle.blurb)"
            content.secondaryTextProperties.numberOfLines = 2
            if owned {
                cell.accessoryType = .checkmark
                content.textProperties.color = ConstructionTheme.darkWood
            } else if isNext {
                cell.accessoryType = .none
                let button = makeBuyButton(title: "\(handle.cost) BB", enabled: gameModel.state.builderBucks >= handle.cost)
                button.tag = indexPath.row
                button.addTarget(self, action: #selector(buyHandleTapped(_:)), for: .touchUpInside)
                cell.accessoryView = button
            } else {
                cell.accessoryType = .none
                content.textProperties.color = .secondaryLabel
                content.secondaryText = "Locked — unlock earlier grips first."
            }

        case .helpers:
            let helper = GameCatalog.helpers[indexPath.row]
            let owned = gameModel.state.helperCounts[helper.id] ?? 0
            let cost = gameModel.helperCost(id: helper.id)
            content.text = "\(helper.name)  ×\(owned)"
            content.secondaryText = "+\(ConstructionTheme.formatNailsPerSecond(helper.nailsPerSecond))/s each — \(helper.blurb)"
            content.secondaryTextProperties.numberOfLines = 2
            let button = makeBuyButton(title: "\(cost) BB", enabled: gameModel.state.builderBucks >= cost)
            button.tag = indexPath.row
            button.addTarget(self, action: #selector(buyHelperTapped(_:)), for: .touchUpInside)
            cell.accessoryView = button

        case .jobs:
            let job = GameCatalog.jobs[indexPath.row]
            let unlocked = indexPath.row <= gameModel.state.currentJobIndex
            let isCurrent = indexPath.row == gameModel.state.currentJobIndex && !gameModel.isAllJobsComplete
            let done = indexPath.row < gameModel.state.currentJobIndex || gameModel.isAllJobsComplete && indexPath.row < GameCatalog.jobs.count

            if isCurrent {
                content.text = "▶ \(job.name)"
                content.secondaryText = "\(gameModel.state.currentJobProgress)/\(job.nailsRequired) nails · Pays \(job.builderBucksReward) Builder Bucks"
                content.textProperties.color = ConstructionTheme.blueprint
            } else if done || (gameModel.isAllJobsComplete && unlocked) {
                content.text = "✓ \(job.name)"
                content.secondaryText = "Completed · +\(job.builderBucksReward) Builder Bucks"
                content.textProperties.color = .systemGreen
            } else if unlocked {
                content.text = job.name
                content.secondaryText = "\(job.nailsRequired) nails · \(job.builderBucksReward) Builder Bucks"
            } else {
                content.text = "🔒 \(job.name)"
                content.secondaryText = "Finish earlier jobs to unlock"
                content.textProperties.color = .secondaryLabel
            }
            content.secondaryTextProperties.numberOfLines = 2
            cell.accessoryType = .none
        }

        cell.contentConfiguration = content
        cell.backgroundColor = UIColor.white.withAlphaComponent(0.9)
        return cell
    }

    func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        switch currentSegment {
        case .handles:
            return "Journeyman Handles"
        case .helpers:
            return "Idle Helpers — nails per second"
        case .jobs:
            return "Contractor Job Board"
        }
    }

    private func makeBuyButton(title: String, enabled: Bool) -> UIButton {
        let button = UIButton(type: .system)
        var config = UIButton.Configuration.filled()
        config.title = title
        config.baseForegroundColor = .white
        config.baseBackgroundColor = enabled ? ConstructionTheme.safetyOrange : .systemGray
        config.contentInsets = NSDirectionalEdgeInsets(top: 8, leading: 12, bottom: 8, trailing: 12)
        config.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { incoming in
            var outgoing = incoming
            outgoing.font = UIFont.systemFont(ofSize: 14, weight: .bold)
            return outgoing
        }
        button.configuration = config
        button.isEnabled = enabled
        button.layer.cornerRadius = 8
        button.sizeToFit()
        return button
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
