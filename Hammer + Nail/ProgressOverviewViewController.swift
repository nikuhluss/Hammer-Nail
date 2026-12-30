//
//  ProgressOverviewViewController.swift
//  Hammer + Nail
//
//  Single pane of glass for the whole game state — icons + numbers, few words.
//

import UIKit

/// Glanceable progress: job, next goal, totals, crew, Blueprints, achievements.
final class ProgressOverviewViewController: UIViewController {
    private let gameModel: GameModel
    private let scrollView = UIScrollView()
    private let stack = UIStackView()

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
        title = "Progress"
        navigationItem.rightBarButtonItem = UIBarButtonItem(
            barButtonSystemItem: .done,
            target: self,
            action: #selector(closeTapped)
        )
        if let nav = navigationController {
            ConstructionTheme.applyReadableNavigationBar(to: nav)
        }

        scrollView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.alwaysBounceVertical = true
        view.addSubview(scrollView)

        stack.axis = .vertical
        stack.spacing = DesignSpacing.md
        stack.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(stack)

        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            stack.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor, constant: 16),
            stack.leadingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.leadingAnchor, constant: 16),
            stack.trailingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.trailingAnchor, constant: -16),
            stack.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor, constant: -24),
            stack.widthAnchor.constraint(equalTo: scrollView.frameLayoutGuide.widthAnchor, constant: -32)
        ])

        rebuild()
    }

    @objc private func closeTapped() {
        let host = navigationController?.presentingViewController as? GameViewController
        dismiss(animated: true) {
            host?.restoreJobsiteChrome()
        }
    }

    private func rebuild() {
        stack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        let state = gameModel.state

        // Current job
        if let job = gameModel.currentJob {
            let pct = ShortNumberFormatter.progress(
                current: state.currentJobProgress,
                total: job.nailsRequired,
                asPercent: true
            )
            let nails = ShortNumberFormatter.progress(
                current: state.currentJobProgress,
                total: job.nailsRequired
            )
            stack.addArrangedSubview(sectionCard(
                title: "Job",
                icon: .house,
                rows: [
                    ("\(job.name)", pct),
                    (nails, "+\(ShortNumberFormatter.string(job.builderBucksReward))")
                ],
                accessibility: "Current job \(job.name), \(pct) complete, pays \(ShortNumberFormatter.spoken(job.builderBucksReward)) Builder Bucks"
            ))
        } else {
            stack.addArrangedSubview(sectionCard(
                title: "Job",
                icon: .house,
                rows: [("All jobs done", "✓")],
                accessibility: "All contractor jobs complete"
            ))
        }

        // Next goal
        let cue = NextGoalAdvisor.cue(for: gameModel)
        let goalName: String
        switch cue.kind {
        case .handle(let name, _), .helper(let name, _), .synergy(let name, _), .blueprintPerk(let name, _), .milestone(let name, _, _):
            goalName = name
        case .renovation:
            goalName = "Renovate"
        case .none:
            goalName = "Keep hammering"
        }
        let shortGoal = cue.progress.map { "\(Int($0 * 100))%" }
            ?? (cue.detail.contains("Ready") || cue.detail.contains("Open") ? "Ready" : "—")
        stack.addArrangedSubview(sectionCard(
            title: "Next",
            icon: .star,
            rows: [(goalName, shortGoal)],
            accessibility: "Next goal \(goalName). \(cue.detail)"
        ))

        // Totals
        let hit = gameModel.nailsPerHit
        let rate = gameModel.nailsPerSecond
        stack.addArrangedSubview(sectionCard(
            title: "Totals",
            icon: .coin,
            rows: [
                ("Builder Bucks", ShortNumberFormatter.string(state.builderBucks)),
                ("Nails", ShortNumberFormatter.string(state.totalNailsHammered)),
                ("Per tap", ShortNumberFormatter.string(hit)),
                ("Per sec", ShortNumberFormatter.rate(rate))
            ],
            accessibility: "\(ShortNumberFormatter.spoken(state.builderBucks)) Builder Bucks. \(ShortNumberFormatter.spoken(state.totalNailsHammered)) nails. \(hit) per tap. \(ShortNumberFormatter.rate(rate)) idle."
        ))

        // Crew
        let crewCount = state.helperCounts.values.reduce(0, +)
        let ownedHelpers = GameCatalog.helpers.filter { (state.helperCounts[$0.id] ?? 0) > 0 }.count
        stack.addArrangedSubview(sectionCard(
            title: "Crew",
            icon: .hammer,
            rows: [
                ("Helpers", "\(ownedHelpers)"),
                ("Hired", ShortNumberFormatter.string(crewCount)),
                ("Handle", GameCatalog.handle(at: state.handleTier).name)
            ],
            accessibility: "\(ownedHelpers) helper types, \(crewCount) hired. Handle \(GameCatalog.handle(at: state.handleTier).name)."
        ))

        // Blueprints — icon + numbers, boost as +% above base
        let mult = gameModel.blueprintMultiplier
        var blueprintRows: [(String, String)] = [
            ("Boost", BlueprintCopy.ownedChip(lifetime: state.totalBlueprintsEarned, multiplier: mult))
        ]
        if let preview = gameModel.renovationPreview {
            blueprintRows.append((
                "Renovate",
                "+\(preview.blueprintsToEarn) → \(BlueprintCopy.boostLabel(multiplier: preview.resultingMultiplier))"
            ))
        }
        if ProgressionReveal.showsPerksTab(state: state), state.blueprints > 0 {
            blueprintRows.append(("Perks", "\(state.blueprints)"))
        }
        stack.addArrangedSubview(sectionCard(
            title: "Blueprints",
            icon: .sparkle,
            rows: blueprintRows,
            tint: DesignPalette.blueprint,
            accessibility: BlueprintCopy.progressAccessibility(
                state: state,
                multiplier: mult,
                preview: gameModel.renovationPreview
            )
        ))

        // Achievements
        let marks = AchievementID.allCases
        let earned = marks.filter { state.unlockedAchievementIDs.contains($0.rawValue) }.count
        stack.addArrangedSubview(sectionCard(
            title: "Marks",
            icon: .check,
            rows: [("Craftsmanship", "\(earned)/\(marks.count)")],
            accessibility: "\(earned) of \(marks.count) Craftsmanship Marks earned"
        ))
    }

    private func sectionCard(
        title: String,
        icon: DesignDoodle,
        rows: [(String, String)],
        tint: UIColor = DesignPalette.walnut,
        accessibility: String
    ) -> UIView {
        let card = UIView()
        DesignChrome.styleCard(card, shadowed: true)
        card.translatesAutoresizingMaskIntoConstraints = false

        let headerIcon = DesignArt.imageView(icon, size: 28)
        let titleLabel = UILabel()
        titleLabel.text = title
        titleLabel.font = DesignTypography.headline()
        titleLabel.textColor = tint
        titleLabel.adjustsFontForContentSizeCategory = true

        let header = UIStackView(arrangedSubviews: [headerIcon, titleLabel])
        header.spacing = DesignSpacing.xs
        header.alignment = .center

        let rowsStack = UIStackView()
        rowsStack.axis = .vertical
        rowsStack.spacing = 6
        for (label, value) in rows {
            let left = UILabel()
            left.text = label
            left.font = DesignTypography.subheadline()
            left.textColor = DesignPalette.walnutSoft
            left.adjustsFontForContentSizeCategory = true
            left.numberOfLines = 2
            left.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

            let right = UILabel()
            right.text = value
            right.font = DesignTypography.subheadlineBold().withMonospacedDigits
            right.textColor = DesignPalette.walnut
            right.textAlignment = .right
            right.adjustsFontForContentSizeCategory = true
            right.adjustsFontSizeToFitWidth = true
            right.minimumScaleFactor = 0.7
            right.setContentCompressionResistancePriority(.required, for: .horizontal)

            let row = UIStackView(arrangedSubviews: [left, right])
            row.axis = .horizontal
            row.spacing = 8
            row.alignment = .firstBaseline
            rowsStack.addArrangedSubview(row)
        }

        let content = UIStackView(arrangedSubviews: [header, rowsStack])
        content.axis = .vertical
        content.spacing = DesignSpacing.sm
        content.translatesAutoresizingMaskIntoConstraints = false
        content.isLayoutMarginsRelativeArrangement = true
        content.directionalLayoutMargins = NSDirectionalEdgeInsets(top: 14, leading: 14, bottom: 14, trailing: 14)
        card.addSubview(content)
        NSLayoutConstraint.activate([
            content.topAnchor.constraint(equalTo: card.topAnchor),
            content.bottomAnchor.constraint(equalTo: card.bottomAnchor),
            content.leadingAnchor.constraint(equalTo: card.leadingAnchor),
            content.trailingAnchor.constraint(equalTo: card.trailingAnchor)
        ])
        card.isAccessibilityElement = true
        card.accessibilityLabel = accessibility
        return card
    }
}

/// Plain Blueprint copy shared by Progress, Yard wallet, HUD, and renovation.
/// Boost is always shown as a percent above base earnings: +0%, +140%, …
enum BlueprintCopy {
    static let oneLiner = "Blueprints = permanent boost. Renovate to cash them in."
    static let tipTitle = "Blueprints"
    static let tipBody = "Each Blueprint makes every nail count more. Renovate to earn them."
    static let tipSkip = "Got it"

    /// Multiplier 1.0 → `+0%`, 2.4 → `+140%`.
    static func boostPercent(multiplier: Double) -> Int {
        Int(((multiplier - 1.0) * 100).rounded())
    }

    static func boostLabel(multiplier: Double) -> String {
        "+\(boostPercent(multiplier: multiplier))%"
    }

    /// Lifetime Blueprints chip, e.g. `14 (+140%)`.
    static func ownedChip(lifetime: Int, multiplier: Double) -> String {
        "\(lifetime) (\(boostLabel(multiplier: multiplier)))"
    }

    /// Big renovation comparison: `Boost  +140% → +250%`.
    static func boostRange(from: Double, to: Double) -> String {
        "Boost  \(boostLabel(multiplier: from)) → \(boostLabel(multiplier: to))"
    }

    /// Compact gain chip on renovation, e.g. `+11`.
    static func gainChip(count: Int) -> String {
        "+\(count)"
    }

    static func progressAccessibility(state: GameState, multiplier: Double, preview: BlueprintRenovationPreview?) -> String {
        var parts = [
            "Blueprints. You have \(state.totalBlueprintsEarned), \(boostLabel(multiplier: multiplier)) boost."
        ]
        if let preview {
            parts.append("Renovate now for \(preview.blueprintsToEarn) more.")
        }
        if state.blueprints > 0 {
            parts.append("\(state.blueprints) ready for perks.")
        }
        return parts.joined(separator: " ")
    }
}
