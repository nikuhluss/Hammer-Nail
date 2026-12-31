//
//  StatsViewController.swift
//  Hammer + Nail
//
//  Stats, opened from the More tab. Reads the game, never changes it.
//

import UIKit

/// The numbers on the Stats screen, grouped. No views, so it can be tested on its own.
enum StatsReport {
    struct Row: Equatable {
        let label: String
        let value: String
    }

    static func general(model: GameModel, now: Date = Date()) -> [Row] {
        let state = model.state
        func number(_ value: Int) -> String { ShortNumberFormatter.string(value) }
        var rows = [
            Row(label: "Builder Bucks in hand", value: number(state.builderBucks)),
            Row(label: "Nails this run", value: number(state.runNailsHammered)),
            Row(label: "Nails all time", value: number(state.totalNailsHammered)),
            Row(label: "Nails per second", value: ShortNumberFormatter.rate(model.nailsPerSecond)),
            Row(label: "Nails per swing", value: number(model.nailsPerHit)),
            Row(label: "Swings", value: number(state.lifetimeTaps)),
            Row(label: "Nails driven by hand", value: number(state.lifetimeHandNails)),
            Row(label: "Golden Nails caught", value: number(state.lifetimeGoldenNailsCaught)),
            Row(label: "Helpers on the crew", value: number(state.totalCrewOwned)),
            Row(label: "Work Orders finished", value: number(state.lifetimeWorkOrdersCompleted)),
            Row(label: "This run started", value: ago(state.runStartedAt, now: now)),
            Row(label: "Workshop opened", value: ago(state.gameStartedAt, now: now)),
        ]
        if ProgressionReveal.isVeteran(state) {
            rows.append(Row(label: "Houses finished", value: number(state.housesBuilt)))
        }
        return rows
    }

    /// What the short units stand for, as far as counts can go.
    static let bigNumbers: [Row] = {
        let units = ShortNumberFormatter.units.prefix(6)
        return zip(units, [nil] + units.map(Optional.some)).map { unit, smaller in
            Row(label: "1\(unit.short)", value: "1 \(unit.name) = 1,000\(smaller?.short ?? "")")
        }
    }()

    /// Every multiplier on all nails, then the product.
    static func multipliers(model: GameModel) -> [Row] {
        var rows = model.modifiers.productionLines.map { Row(label: $0.label, value: times($0.multiplier)) }
        if model.foremanRushMultiplier > 1 {
            rows.append(Row(label: "Foreman Rush", value: times(model.foremanRushMultiplier)))
        }
        rows.append(Row(label: "Total", value: times(model.productionMultiplier)))
        return rows
    }

    static func times(_ value: Double) -> String {
        "×" + (value < 100 ? String(format: "%.2f", value) : ShortNumberFormatter.string(value))
    }

    static func ago(_ date: Date, now: Date) -> String {
        let seconds = max(0, now.timeIntervalSince(date))
        if seconds < 60 { return "just now" }
        if seconds >= 86_400 {
            let days = Int(seconds / 86_400)
            return "\(days) day\(days == 1 ? "" : "s") ago"
        }
        let minutes = Int(seconds / 60)
        return minutes < 60 ? "\(minutes)m ago" : "\(minutes / 60)h \(minutes % 60)m ago"
    }
}

/// Label and value pairs that update without rebuilding.
private final class StatsTable: UIStackView {
    private var values: [UILabel] = []
    private var labels: [String] = []

    override init(frame: CGRect) {
        super.init(frame: frame)
        axis = .vertical
        spacing = 6
    }

    required init(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func show(_ rows: [StatsReport.Row]) {
        if rows.map(\.label) != labels {
            arrangedSubviews.forEach { $0.removeFromSuperview() }
            labels = rows.map(\.label)
            values = rows.map { row in
                let left = DesignChrome.makeLabel(row.label, font: DesignTypography.subheadline(), color: DesignPalette.walnutSoft)
                left.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
                let right = DesignChrome.makeLabel(font: DesignTypography.subheadlineBold().withMonospacedDigits, alignment: .right)
                right.numberOfLines = 1
                right.setContentHuggingPriority(.required, for: .horizontal)
                let line = UIStackView(arrangedSubviews: [left, right])
                line.alignment = .firstBaseline
                line.spacing = DesignSpacing.xs
                addArrangedSubview(line)
                return right
            }
        }
        for (label, row) in zip(values, rows) where label.text != row.value { label.text = row.value }
    }
}

final class StatsViewController: PageViewController {
    private let general = StatsTable()
    private let multipliers = StatsTable()
    private let upgradesLabel = DesignChrome.makeLabel(font: DesignTypography.headline())
    private let upgradesBar = UIProgressView(progressViewStyle: .default)
    private let marksLabel = DesignChrome.makeLabel(font: DesignTypography.headline())
    private let marksBar = UIProgressView(progressViewStyle: .default)
    private let sawdustLabel = DesignChrome.makeLabel(font: DesignTypography.footnote(), color: DesignPalette.walnutSoft)

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Stats"
        navigationItem.rightBarButtonItem = UIBarButtonItem(systemItem: .done, primaryAction: UIAction { [weak self] _ in
            self?.dismiss(animated: true)
        })
        let column = installPageColumn(in: view, spacing: DesignSpacing.sm)

        let numbers = PageCard(title: "Numbers")
        numbers.add(general)
        let key = PageCard(title: "Big numbers", detail: "Each one is a thousand of the one before.")
        let units = StatsTable()
        units.show(StatsReport.bigNumbers)
        key.add(units)
        let boosts = PageCard(title: "Multipliers", detail: "What every nail is multiplied by.")
        boosts.add(multipliers)

        let upgrades = PageCard(title: "Upgrades", art: .yardPurchase(.handle))
        let showUpgrades = DesignChrome.makeButton(.secondary, title: "View upgrades")
        showUpgrades.accessibilityIdentifier = "stats.upgrades"
        showUpgrades.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            self.navigationController?.pushViewController(OwnedUpgradesViewController(host: self.host), animated: true)
        }, for: .touchUpInside)
        upgrades.add(upgradesLabel, upgradesBar, showUpgrades)

        let marks = PageCard(title: "Craftsmanship Marks", art: .achievement)
        let showMarks = DesignChrome.makeButton(.secondary, title: "View marks and trophies")
        showMarks.accessibilityIdentifier = "stats.marks"
        showMarks.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            self.navigationController?.pushViewController(WorkshopViewController(gameModel: self.model), animated: true)
        }, for: .touchUpInside)
        marks.add(marksLabel, marksBar, sawdustLabel, showMarks)

        for bar in [upgradesBar, marksBar] {
            DesignChrome.styleProgressBar(bar)
            bar.heightAnchor.constraint(equalToConstant: 8).isActive = true
        }
        [numbers, key, boosts, upgrades, marks].forEach(column.addArrangedSubview)
        refresh()
    }

    override func refresh() {
        guard isViewLoaded else { return }
        let state = model.state
        general.show(StatsReport.general(model: model))
        multipliers.show(StatsReport.multipliers(model: model))

        let owned = state.ownedUpgradeIDs.count
        let total = UpgradeCatalog.all.count
        upgradesLabel.text = "\(owned) of \(total) owned"
        upgradesBar.progress = Float(owned) / Float(max(1, total))

        let marks = state.unlockedAchievementIDs.count
        marksLabel.text = "\(marks) of \(AchievementID.allCases.count) earned"
        marksBar.progress = Float(marks) / Float(max(1, AchievementID.allCases.count))
        sawdustLabel.text = "\(Sawdust.rankTitle(marks: marks)). Each mark piles it higher on the Build screen."
    }
}
