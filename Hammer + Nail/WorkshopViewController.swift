//
//  WorkshopViewController.swift
//  Hammer + Nail
//
//  Workshop Trophy Shelf + in-app achievement progress.
//  Lasting competence display that survives Blueprint Renovation.
//

import UIKit

protocol WorkshopViewControllerDelegate: AnyObject {
    func workshopDidRequestClose(_ controller: WorkshopViewController)
}

final class WorkshopViewController: UIViewController {
    weak var delegate: WorkshopViewControllerDelegate?
    private let gameModel: GameModel

    private let scrollView = UIScrollView()
    private let contentStack = UIStackView()
    private var trophyButtons: [UIButton] = []

    init(gameModel: GameModel) {
        self.gameModel = gameModel
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = ConstructionTheme.sawdust
        title = "Workshop Trophy Shelf"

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

        contentStack.axis = .vertical
        contentStack.spacing = 18
        contentStack.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(contentStack)

        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            contentStack.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor, constant: 20),
            contentStack.leadingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.leadingAnchor, constant: 20),
            contentStack.trailingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.trailingAnchor, constant: -20),
            contentStack.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor, constant: -28)
        ])

        rebuildContent()
    }

    private func rebuildContent() {
        contentStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        trophyButtons.removeAll()

        let shelfHeader = makeSectionHeader(
            title: "Trophy Shelf",
            detail: "Finished builds stay on this shelf forever — even after Blueprint Renovation."
        )
        contentStack.addArrangedSubview(shelfHeader)

        let shelf = makeTrophyShelf()
        contentStack.addArrangedSubview(shelf)
        contentStack.setCustomSpacing(28, after: shelf)

        let achieveHeader = makeSectionHeader(
            title: "Craftsmanship Marks",
            detail: "Milestones toward lasting mastery. Progress syncs with Game Center when signed in."
        )
        contentStack.addArrangedSubview(achieveHeader)

        for progress in AchievementEvaluator.evaluate(state: gameModel.state) {
            contentStack.addArrangedSubview(makeAchievementRow(progress))
        }
    }

    private func makeSectionHeader(title: String, detail: String) -> UIView {
        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = 6

        let titleLabel = UILabel()
        titleLabel.text = title
        titleLabel.font = ConstructionTheme.yardHeaderFont()
        titleLabel.textColor = ConstructionTheme.ink
        titleLabel.adjustsFontForContentSizeCategory = true
        titleLabel.accessibilityTraits = .header

        let detailLabel = UILabel()
        detailLabel.text = detail
        detailLabel.font = ConstructionTheme.yardBodyFont()
        detailLabel.textColor = ConstructionTheme.inkSecondary
        detailLabel.numberOfLines = 0
        detailLabel.adjustsFontForContentSizeCategory = true

        stack.addArrangedSubview(titleLabel)
        stack.addArrangedSubview(detailLabel)
        return stack
    }

    private func makeTrophyShelf() -> UIView {
        let card = UIView()
        card.backgroundColor = UIColor(red: 0.42, green: 0.26, blue: 0.14, alpha: 1)
        card.layer.cornerRadius = 16
        card.layer.borderWidth = 2
        card.layer.borderColor = UIColor(red: 0.28, green: 0.16, blue: 0.08, alpha: 1).cgColor
        card.accessibilityIdentifier = "workshop.trophyShelf"

        let grain = UIView()
        grain.backgroundColor = UIColor(red: 0.55, green: 0.36, blue: 0.20, alpha: 0.35)
        grain.layer.cornerRadius = 12
        grain.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(grain)

        let grid = UIStackView()
        grid.axis = .vertical
        grid.spacing = 10
        grid.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(grid)

        let plaques = WorkshopTrophyCatalog.plaques
        let columns = 3
        var row = UIStackView()
        row.axis = .horizontal
        row.spacing = 10
        row.distribution = .fillEqually

        for (index, trophy) in plaques.enumerated() {
            if index > 0 && index % columns == 0 {
                grid.addArrangedSubview(row)
                row = UIStackView()
                row.axis = .horizontal
                row.spacing = 10
                row.distribution = .fillEqually
            }
            let button = makeTrophyTile(trophy)
            row.addArrangedSubview(button)
            trophyButtons.append(button)
        }
        // Pad final row
        let remainder = plaques.count % columns
        if remainder != 0 {
            for _ in remainder..<columns {
                let spacer = UIView()
                spacer.isUserInteractionEnabled = false
                row.addArrangedSubview(spacer)
            }
        }
        grid.addArrangedSubview(row)

        NSLayoutConstraint.activate([
            grain.topAnchor.constraint(equalTo: card.topAnchor, constant: 10),
            grain.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 10),
            grain.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -10),
            grain.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -10),

            grid.topAnchor.constraint(equalTo: grain.topAnchor, constant: 12),
            grid.leadingAnchor.constraint(equalTo: grain.leadingAnchor, constant: 10),
            grid.trailingAnchor.constraint(equalTo: grain.trailingAnchor, constant: -10),
            grid.bottomAnchor.constraint(equalTo: grain.bottomAnchor, constant: -12)
        ])

        return card
    }

    private func makeTrophyTile(_ trophy: TrophyDefinition) -> UIButton {
        let unlocked = WorkshopTrophyCatalog.isUnlocked(trophy, state: gameModel.state)
        let button = UIButton(type: .system)
        button.tag = WorkshopTrophyCatalog.plaques.firstIndex(where: { $0.id == trophy.id }) ?? 0
        button.addTarget(self, action: #selector(trophyTapped(_:)), for: .touchUpInside)
        button.accessibilityIdentifier = "workshop.trophy.\(trophy.id)"
        button.accessibilityLabel = unlocked
            ? "\(trophy.title), unlocked"
            : "\(trophy.title), locked blueprint outline"
        button.accessibilityHint = unlocked
            ? "Shows finished-build details"
            : "Finish this job to unlock the trophy"
        button.layer.cornerRadius = 12
        button.clipsToBounds = true
        button.heightAnchor.constraint(equalToConstant: 92).isActive = true

        if unlocked {
            button.backgroundColor = ConstructionTheme.cardFill
            button.layer.borderWidth = 1.5
            button.layer.borderColor = Phase3Chrome.brassDark.cgColor
        } else {
            // Navy silhouette on the dark shelf — high contrast blueprint outline.
            button.backgroundColor = ConstructionTheme.blueprint.withAlphaComponent(0.55)
            button.layer.borderWidth = 1.5
            button.layer.borderColor = UIColor(red: 0.70, green: 0.82, blue: 0.94, alpha: 0.85).cgColor
        }

        let icon = UIImageView()
        icon.translatesAutoresizingMaskIntoConstraints = false
        icon.contentMode = .scaleAspectFit
        if unlocked {
            icon.image = UIImage(systemName: trophy.jobIndex == nil ? "scroll.fill" : "house.fill")
            icon.tintColor = Phase3Chrome.brassDark
        } else {
            icon.image = UIImage(systemName: "square.dashed")
            icon.tintColor = UIColor(red: 0.86, green: 0.92, blue: 0.98, alpha: 0.95)
        }

        let label = UILabel()
        label.translatesAutoresizingMaskIntoConstraints = false
        label.text = shortTitle(trophy.title)
        label.font = DesignTypography.rounded(.caption2, weight: .medium)
        label.textAlignment = .center
        label.numberOfLines = 2
        label.adjustsFontForContentSizeCategory = true
        label.textColor = unlocked ? ConstructionTheme.ink : UIColor(red: 0.94, green: 0.96, blue: 0.99, alpha: 1)

        button.addSubview(icon)
        button.addSubview(label)
        NSLayoutConstraint.activate([
            icon.topAnchor.constraint(equalTo: button.topAnchor, constant: 12),
            icon.centerXAnchor.constraint(equalTo: button.centerXAnchor),
            icon.widthAnchor.constraint(equalToConstant: 28),
            icon.heightAnchor.constraint(equalToConstant: 28),

            label.topAnchor.constraint(equalTo: icon.bottomAnchor, constant: 6),
            label.leadingAnchor.constraint(equalTo: button.leadingAnchor, constant: 4),
            label.trailingAnchor.constraint(equalTo: button.trailingAnchor, constant: -4),
            label.bottomAnchor.constraint(lessThanOrEqualTo: button.bottomAnchor, constant: -8)
        ])

        return button
    }

    private func shortTitle(_ title: String) -> String {
        title
            .replacingOccurrences(of: "Hang a ", with: "")
            .replacingOccurrences(of: "Fix a ", with: "")
            .replacingOccurrences(of: "Build a ", with: "")
            .replacingOccurrences(of: "Repair a ", with: "")
            .replacingOccurrences(of: "Frame a ", with: "")
            .replacingOccurrences(of: "Renovate a ", with: "")
            .replacingOccurrences(of: "Raise a ", with: "")
            .replacingOccurrences(of: "Finish a ", with: "")
            .replacingOccurrences(of: "Work Orders & Renovations", with: "Orders")
    }

    private func makeAchievementRow(_ progress: AchievementProgress) -> UIView {
        let card = UIView()
        card.backgroundColor = ConstructionTheme.cardFill
        card.layer.cornerRadius = 12
        card.layer.borderWidth = 1
        card.layer.borderColor = ConstructionTheme.steel.withAlphaComponent(0.28).cgColor
        card.accessibilityIdentifier = "workshop.achievement.\(progress.id.rawValue)"

        let title = UILabel()
        title.text = progress.id.title
        title.font = ConstructionTheme.yardTitleFont()
        title.textColor = ConstructionTheme.ink
        title.adjustsFontForContentSizeCategory = true
        title.translatesAutoresizingMaskIntoConstraints = false

        let detail = UILabel()
        detail.text = progress.id.blurb
        detail.font = ConstructionTheme.yardBodyFont()
        detail.textColor = ConstructionTheme.inkSecondary
        detail.numberOfLines = 0
        detail.adjustsFontForContentSizeCategory = true
        detail.translatesAutoresizingMaskIntoConstraints = false

        let bar = UIProgressView(progressViewStyle: .default)
        bar.progressTintColor = progress.isComplete ? ConstructionTheme.ownedBadgeFill : ConstructionTheme.safetyOrange
        // Darker empty track so 0% progress is still visible on parchment cards.
        bar.trackTintColor = ConstructionTheme.steel.withAlphaComponent(0.38)
        bar.progress = Float(progress.percentComplete / 100)
        // Ensure a hairline fill at 0 so the track reads as a bar, not a blank line.
        if !progress.isComplete, progress.percentComplete <= 0 {
            bar.progress = 0.02
            bar.progressTintColor = ConstructionTheme.steel.withAlphaComponent(0.45)
        }
        bar.translatesAutoresizingMaskIntoConstraints = false

        let percent = UILabel()
        if progress.isComplete {
            percent.text = "Complete"
            percent.textColor = ConstructionTheme.ownedBadgeFill
        } else {
            let current = Int(progress.current.rounded())
            let target = Int(progress.target.rounded())
            percent.text = "\(current)/\(target)"
            percent.textColor = ConstructionTheme.inkSecondary
        }
        percent.font = ConstructionTheme.yardMetaFont()
        percent.adjustsFontForContentSizeCategory = true
        percent.translatesAutoresizingMaskIntoConstraints = false

        card.isAccessibilityElement = true
        let progressSpoken = progress.isComplete
            ? "Complete"
            : "\(Int(progress.current.rounded())) of \(Int(progress.target.rounded()))"
        card.accessibilityLabel = "\(progress.id.title). \(progressSpoken). \(progress.id.blurb)"

        card.addSubview(title)
        card.addSubview(detail)
        card.addSubview(bar)
        card.addSubview(percent)

        NSLayoutConstraint.activate([
            title.topAnchor.constraint(equalTo: card.topAnchor, constant: 12),
            title.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 14),
            title.trailingAnchor.constraint(lessThanOrEqualTo: percent.leadingAnchor, constant: -8),

            percent.centerYAnchor.constraint(equalTo: title.centerYAnchor),
            percent.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -14),

            detail.topAnchor.constraint(equalTo: title.bottomAnchor, constant: 4),
            detail.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 14),
            detail.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -14),

            bar.topAnchor.constraint(equalTo: detail.bottomAnchor, constant: 10),
            bar.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 14),
            bar.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -14),
            bar.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -14),
            bar.heightAnchor.constraint(equalToConstant: 6)
        ])

        return card
    }

    @objc private func trophyTapped(_ sender: UIButton) {
        let plaques = WorkshopTrophyCatalog.plaques
        guard sender.tag >= 0, sender.tag < plaques.count else { return }
        let trophy = plaques[sender.tag]
        let lines = WorkshopTrophyCatalog.detailLines(for: trophy, state: gameModel.state)
        let alert = UIAlertController(
            title: trophy.title,
            message: "\(lines.status)\n\n\(lines.body)",
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "Nice", style: .default))
        present(alert, animated: true)
    }

    @objc private func closeTapped() {
        delegate?.workshopDidRequestClose(self)
        let host = navigationController?.presentingViewController as? GameViewController
        dismiss(animated: true) {
            host?.restoreJobsiteChrome()
        }
    }
}
