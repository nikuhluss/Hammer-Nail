//
//  RenovationConfirmViewController.swift
//  Hammer + Nail
//
//  Compact Blueprint Renovation screen: illustration, one-liner,
//  Boost +% → +%, readiness badge, side-by-side Reset/Keep, Renovate.
//

import UIKit

protocol RenovationConfirmViewControllerDelegate: AnyObject {
    func renovationConfirmDidCancel(_ controller: RenovationConfirmViewController)
    func renovationConfirmDidComplete(_ controller: RenovationConfirmViewController, result: RenovationResult)
}

final class RenovationConfirmViewController: UIViewController {
    weak var delegate: RenovationConfirmViewControllerDelegate?

    private let gameModel: GameModel
    private let summary: RenovationSummary
    private let scrollView = UIScrollView()
    private let card = UIView()

    init(gameModel: GameModel, summary: RenovationSummary) {
        self.gameModel = gameModel
        self.summary = summary
        super.init(nibName: nil, bundle: nil)
        modalPresentationStyle = .overFullScreen
        modalTransitionStyle = .crossDissolve
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = DesignPalette.scrim
        view.accessibilityViewIsModal = true
        view.accessibilityIdentifier = "renovationConfirmScreen"

        DesignChrome.styleCard(card, radius: DesignRadius.sheet, borderColor: DesignPalette.blueprintSoft, borderWidth: DesignStroke.bold, shadowed: true)
        card.translatesAutoresizingMaskIntoConstraints = false
        card.accessibilityIdentifier = "renovationConfirmCard"
        card.clipsToBounds = false

        scrollView.alwaysBounceVertical = true
        scrollView.translatesAutoresizingMaskIntoConstraints = false

        let comparison = makeComparisonBlock()
        let timing = makeReadinessBadge()
        let columns = makeResetKeepColumns()
        comparison.setContentHuggingPriority(.required, for: .vertical)
        timing.setContentHuggingPriority(.required, for: .vertical)
        columns.setContentHuggingPriority(.required, for: .vertical)

        let content = UIStackView(arrangedSubviews: [
            makeBlueprintHeader(),
            makeCenteredLabel(
                summary.pitch,
                font: DesignTypography.scaled(size: 15, weight: .semibold),
                color: ConstructionTheme.ink
            ),
            comparison,
            timing,
            columns,
            makeConfirmButton(),
            makeCancelButton()
        ])
        content.axis = .vertical
        content.spacing = 10
        content.alignment = .fill
        content.isLayoutMarginsRelativeArrangement = true
        content.directionalLayoutMargins = NSDirectionalEdgeInsets(top: 2, leading: 2, bottom: 4, trailing: 2)
        content.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(content)
        card.addSubview(scrollView)
        view.addSubview(card)

        let fillWidth = card.widthAnchor.constraint(equalTo: view.widthAnchor, constant: -28)
        fillWidth.priority = .defaultHigh
        let hugHeight = scrollView.heightAnchor.constraint(equalTo: content.heightAnchor)
        hugHeight.priority = .defaultHigh
        let maxCardHeight = card.heightAnchor.constraint(
            lessThanOrEqualTo: view.safeAreaLayoutGuide.heightAnchor,
            constant: -12
        )
        NSLayoutConstraint.activate([
            fillWidth,
            maxCardHeight,
            card.leadingAnchor.constraint(greaterThanOrEqualTo: view.leadingAnchor, constant: 14),
            card.widthAnchor.constraint(lessThanOrEqualToConstant: 520),
            card.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            card.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            card.topAnchor.constraint(greaterThanOrEqualTo: view.safeAreaLayoutGuide.topAnchor, constant: 6),
            card.bottomAnchor.constraint(lessThanOrEqualTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -6),

            hugHeight,
            scrollView.topAnchor.constraint(equalTo: card.topAnchor, constant: 10),
            scrollView.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 12),
            scrollView.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -12),
            scrollView.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -10),

            content.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor),
            content.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor),
            content.leadingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.leadingAnchor),
            content.trailingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.trailingAnchor),
            content.widthAnchor.constraint(equalTo: scrollView.frameLayoutGuide.widthAnchor),
        ])
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        let announcement = [
            "Blueprint Renovation.",
            summary.pitch,
            summary.beforeAfterHeadline,
            "\(summary.blueprintsToEarn) blueprints.",
            summary.timingHint.text,
        ].joined(separator: " ")
        UIAccessibility.post(notification: .announcement, argument: announcement)
        guard !UIAccessibility.isReduceMotionEnabled else { return }
        card.transform = CGAffineTransform(translationX: 0, y: 18).scaledBy(x: 0.97, y: 0.97)
        card.alpha = 0.9
        UIView.animate(withDuration: 0.36, delay: 0, usingSpringWithDamping: 0.84, initialSpringVelocity: 0.5) {
            self.card.transform = .identity
            self.card.alpha = 1
        }
    }

    // MARK: - Sections

    private func makeBlueprintHeader() -> UIView {
        let header = UIView()
        DesignChrome.styleCard(header, fill: Phase3Chrome.blueprintNavy, borderColor: Phase3Chrome.blueprintLine)
        header.clipsToBounds = true
        header.accessibilityIdentifier = "renovationConfirmHeader"

        let grid = BlueprintGridView()
        grid.isUserInteractionEnabled = false
        grid.contentMode = .redraw
        grid.translatesAutoresizingMaskIntoConstraints = false
        header.addSubview(grid)

        let art = DesignArt.imageView(.renovated, height: 72)
        art.translatesAutoresizingMaskIntoConstraints = false
        header.addSubview(art)

        NSLayoutConstraint.activate([
            grid.topAnchor.constraint(equalTo: header.topAnchor),
            grid.bottomAnchor.constraint(equalTo: header.bottomAnchor),
            grid.leadingAnchor.constraint(equalTo: header.leadingAnchor),
            grid.trailingAnchor.constraint(equalTo: header.trailingAnchor),
            art.topAnchor.constraint(equalTo: header.topAnchor, constant: 8),
            art.bottomAnchor.constraint(equalTo: header.bottomAnchor, constant: -8),
            art.centerXAnchor.constraint(equalTo: header.centerXAnchor),
        ])
        return header
    }

    private func makeComparisonBlock() -> UIView {
        let wrap = UIView()
        DesignChrome.styleCard(wrap, fill: DesignPalette.blueprintWash, borderColor: DesignPalette.blueprintSoft)
        wrap.accessibilityIdentifier = "renovationComparison"

        let icon = DesignArt.imageView(.sparkle, size: 28)
        let boost = makeCenteredLabel(
            summary.beforeAfterHeadline,
            font: DesignTypography.scaled(size: 20, weight: .heavy),
            color: Phase3Chrome.blueprintNavy
        )
        boost.textAlignment = .natural
        boost.accessibilityLabel = summary.beforeAfterHeadline
        boost.adjustsFontSizeToFitWidth = true
        boost.minimumScaleFactor = 0.75
        boost.numberOfLines = 1

        let chipPad = UIView()
        chipPad.backgroundColor = DesignPalette.blueprint
        chipPad.layer.cornerRadius = 11
        chipPad.clipsToBounds = true
        chipPad.setContentHuggingPriority(.required, for: .horizontal)
        chipPad.translatesAutoresizingMaskIntoConstraints = false
        let chipLabel = UILabel()
        chipLabel.text = summary.blueprintsGainLine
        chipLabel.font = DesignTypography.rounded(.footnote, weight: .heavy, maximumPointSize: 18).withMonospacedDigits
        chipLabel.textColor = .white
        chipLabel.translatesAutoresizingMaskIntoConstraints = false
        chipPad.addSubview(chipLabel)
        chipLabel.setContentHuggingPriority(.required, for: .horizontal)
        chipLabel.setContentCompressionResistancePriority(.required, for: .horizontal)
        NSLayoutConstraint.activate([
            chipLabel.topAnchor.constraint(equalTo: chipPad.topAnchor, constant: 3),
            chipLabel.bottomAnchor.constraint(equalTo: chipPad.bottomAnchor, constant: -3),
            chipLabel.leadingAnchor.constraint(equalTo: chipPad.leadingAnchor, constant: 8),
            chipLabel.trailingAnchor.constraint(equalTo: chipPad.trailingAnchor, constant: -8),
        ])
        chipPad.accessibilityLabel = "\(summary.blueprintsToEarn) blueprints"

        let row = UIStackView(arrangedSubviews: [icon, boost, chipPad])
        row.axis = .horizontal
        row.alignment = .center
        row.spacing = 8
        row.isLayoutMarginsRelativeArrangement = true
        row.directionalLayoutMargins = NSDirectionalEdgeInsets(top: 10, leading: 12, bottom: 10, trailing: 12)
        row.translatesAutoresizingMaskIntoConstraints = false
        wrap.addSubview(row)
        NSLayoutConstraint.activate([
            row.topAnchor.constraint(equalTo: wrap.topAnchor),
            row.bottomAnchor.constraint(equalTo: wrap.bottomAnchor),
            row.leadingAnchor.constraint(equalTo: wrap.leadingAnchor),
            row.trailingAnchor.constraint(equalTo: wrap.trailingAnchor),
        ])
        return wrap
    }

    private func makeReadinessBadge() -> UIView {
        let chip = UIView()
        chip.accessibilityIdentifier = "renovationTimingHint"
        let doodle: DesignDoodle
        switch summary.timingHint.kind {
        case .strong:
            DesignChrome.styleCard(chip, radius: DesignRadius.pill, fill: DesignPalette.sageWash, borderColor: DesignPalette.sageSoft)
            doodle = .star
        case .fair:
            DesignChrome.styleCard(chip, radius: DesignRadius.pill, fill: DesignPalette.honeyWash, borderColor: DesignPalette.honeyShade)
            doodle = .check
        case .early:
            DesignChrome.styleCard(chip, radius: DesignRadius.pill, fill: DesignPalette.cream, borderColor: DesignPalette.borderStrong)
            doodle = .clock
        }
        let icon = DesignArt.imageView(doodle, size: 26)
        let label = makeCenteredLabel(
            summary.timingHint.text,
            font: DesignTypography.scaled(size: 15, weight: .bold),
            color: ConstructionTheme.ink
        )
        label.textAlignment = .natural
        let row = UIStackView(arrangedSubviews: [icon, label])
        row.axis = .horizontal
        row.alignment = .center
        row.spacing = 8
        row.isLayoutMarginsRelativeArrangement = true
        row.directionalLayoutMargins = NSDirectionalEdgeInsets(top: 8, leading: 12, bottom: 8, trailing: 12)
        row.translatesAutoresizingMaskIntoConstraints = false
        chip.addSubview(row)
        NSLayoutConstraint.activate([
            row.topAnchor.constraint(equalTo: chip.topAnchor),
            row.bottomAnchor.constraint(equalTo: chip.bottomAnchor),
            row.leadingAnchor.constraint(equalTo: chip.leadingAnchor),
            row.trailingAnchor.constraint(equalTo: chip.trailingAnchor),
        ])
        return chip
    }

    private func makeResetKeepColumns() -> UIView {
        let resetCol = makeCompactList(
            title: "Reset",
            tint: DesignPalette.orangeInk,
            wash: DesignPalette.orangeWash,
            items: summary.resets
        )
        let keepCol = makeCompactList(
            title: "Keep",
            tint: DesignPalette.sageInk,
            wash: DesignPalette.sageWash,
            items: summary.keeps
        )
        let row = UIStackView(arrangedSubviews: [resetCol, keepCol])
        row.axis = .horizontal
        row.alignment = .top
        row.spacing = 8
        row.distribution = .fillEqually
        return row
    }

    private func makeCompactList(title: String, tint: UIColor, wash: UIColor, items: [RenovationListItem]) -> UIView {
        let header = makeCenteredLabel(title, font: DesignTypography.scaled(size: 13, weight: .bold), color: tint)
        header.textAlignment = .natural
        header.accessibilityTraits = .header

        let stack = UIStackView(arrangedSubviews: [header] + items.map(makeCompactRow))
        stack.axis = .vertical
        stack.spacing = 4
        stack.alignment = .fill
        stack.isLayoutMarginsRelativeArrangement = true
        stack.directionalLayoutMargins = NSDirectionalEdgeInsets(top: 8, leading: 8, bottom: 8, trailing: 8)
        DesignChrome.styleCard(stack, fill: wash, borderColor: tint.withAlphaComponent(0.25))
        stack.setContentHuggingPriority(.required, for: .vertical)
        return stack
    }

    private func makeCompactRow(item: RenovationListItem) -> UIView {
        let badge = UIImageView(image: Self.icon(for: item.symbolName))
        badge.contentMode = .scaleAspectFit
        badge.translatesAutoresizingMaskIntoConstraints = false
        badge.widthAnchor.constraint(equalToConstant: 20).isActive = true
        badge.heightAnchor.constraint(equalToConstant: 20).isActive = true

        let label = UILabel()
        label.text = item.title
        label.font = DesignTypography.scaled(size: 12, weight: .medium)
        label.textColor = ConstructionTheme.ink
        label.numberOfLines = 1
        label.lineBreakMode = .byTruncatingTail
        label.adjustsFontSizeToFitWidth = true
        label.minimumScaleFactor = 0.8

        let row = UIStackView(arrangedSubviews: [badge, label])
        row.axis = .horizontal
        row.spacing = 6
        row.alignment = .center
        return row
    }

    private static func icon(for symbol: String) -> UIImage {
        func art(_ kind: CelebrationArtKind) -> UIImage { DesignArt.tile(kind, size: 20, wash: nil) }
        switch symbol {
        case "list.bullet.clipboard": return art(.job(jobID: nil))
        case "person.3": return art(.yardPurchase(.helper(id: "apprentice")))
        case "dollarsign.circle": return DesignArt.icon(.coin)
        case "hammer": return DesignArt.icon(.hammer)
        case "hand.raised.fill": return art(.yardPurchase(.handle))
        case "star.circle.fill": return art(.yardPurchase(.perk))
        case "paintpalette.fill": return DesignArt.icon(.palette)
        case "trophy.fill": return art(.achievement)
        case "bolt.badge.checkmark.fill": return art(.foremanRush)
        case "sum": return art(.goldenNail)
        case "shippingbox.fill": return art(.supplyCrate)
        case "toolbox.fill": return art(.toolboxStamp)
        default: return DesignArt.icon(.sparkle)
        }
    }

    private func makeConfirmButton() -> UIButton {
        let button = UIButton(type: .system)
        DesignChrome.styleButton(button, .blueprint, title: summary.confirmButtonTitle, image: DesignArt.icon(.restore, size: 26), font: DesignTypography.buttonPrimary())
        button.accessibilityIdentifier = "renovationConfirmButton"
        button.accessibilityLabel = summary.confirmButtonTitle
        button.accessibilityHint = "Shows a second confirmation, then starts a fresh job site with permanent Blueprint bonus"
        button.addTarget(self, action: #selector(confirmTapped), for: .touchUpInside)
        return button
    }

    private func makeCancelButton() -> UIButton {
        let button = DesignChrome.makeButton(.quiet, title: "Not yet")
        button.accessibilityLabel = "Not yet"
        button.accessibilityHint = "Dismiss without renovating"
        button.addTarget(self, action: #selector(cancelTapped), for: .touchUpInside)
        return button
    }

    private func makeCenteredLabel(_ text: String, font: UIFont, color: UIColor) -> UILabel {
        let label = UILabel()
        label.text = text
        label.font = font
        label.textColor = color
        label.textAlignment = .center
        label.numberOfLines = 0
        label.adjustsFontForContentSizeCategory = false
        label.setContentHuggingPriority(.required, for: .vertical)
        label.setContentCompressionResistancePriority(.required, for: .vertical)
        return label
    }

    // MARK: - Actions

    @objc private func cancelTapped() {
        dismiss(animated: true) { [weak self] in
            guard let self else { return }
            self.delegate?.renovationConfirmDidCancel(self)
        }
    }

    @objc private func confirmTapped() {
        let alert = UIAlertController(
            title: summary.secondConfirmTitle,
            message: summary.secondConfirmMessage,
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        alert.addAction(UIAlertAction(title: summary.confirmButtonTitle, style: .destructive) { [weak self] _ in
            self?.performRenovation()
        })
        present(alert, animated: true)
    }

    private func performRenovation() {
        let result = gameModel.performBlueprintRenovation()
        // Holds on to both, so the celebration can't be lost while this screen closes.
        dismiss(animated: true) { [self, delegate] in
            delegate?.renovationConfirmDidComplete(self, result: result)
        }
    }
}
