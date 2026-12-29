//
//  RenovationConfirmViewController.swift
//  Hammer + Nail
//
//  Plain-language Blueprint Renovation screen: pitch, before→after,
//  timing hint, KEEP / RESET lists, themed confirm + second confirmation.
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
        let timing = makeTimingChip()
        // Stop vertical UIStackView `.fill` from stretching empty chrome boxes.
        comparison.setContentHuggingPriority(.required, for: .vertical)
        timing.setContentHuggingPriority(.required, for: .vertical)
        comparison.setContentCompressionResistancePriority(.required, for: .vertical)
        timing.setContentCompressionResistancePriority(.required, for: .vertical)

        let content = UIStackView(arrangedSubviews: [
            makeBlueprintHeader(),
            makeCenteredLabel(
                summary.pitch,
                font: DesignTypography.scaled(size: 20, weight: .bold),
                color: ConstructionTheme.ink
            ),
            comparison,
            timing,
            makeListSection(
                title: "You reset",
                tint: DesignPalette.orangeInk,
                wash: DesignPalette.orangeWash,
                items: summary.resets
            ),
            makeListSection(
                title: "You keep",
                tint: DesignPalette.sageInk,
                wash: DesignPalette.sageWash,
                items: summary.keeps
            ),
            makeConfirmButton(),
            makeCancelButton()
        ])
        content.axis = .vertical
        content.spacing = 14
        content.alignment = .fill
        content.distribution = .fill
        content.isLayoutMarginsRelativeArrangement = true
        content.directionalLayoutMargins = NSDirectionalEdgeInsets(top: 2, leading: 4, bottom: 8, trailing: 4)
        content.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(content)
        card.addSubview(scrollView)
        view.addSubview(card)

        let fillWidth = card.widthAnchor.constraint(equalTo: view.widthAnchor, constant: -36)
        fillWidth.priority = .defaultHigh
        let hugHeight = scrollView.heightAnchor.constraint(equalTo: content.heightAnchor)
        hugHeight.priority = .defaultHigh
        let maxCardHeight = card.heightAnchor.constraint(
            lessThanOrEqualTo: view.safeAreaLayoutGuide.heightAnchor,
            constant: -20
        )
        NSLayoutConstraint.activate([
            fillWidth,
            maxCardHeight,
            card.leadingAnchor.constraint(greaterThanOrEqualTo: view.leadingAnchor, constant: 18),
            card.widthAnchor.constraint(lessThanOrEqualToConstant: 520),
            card.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            card.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            card.topAnchor.constraint(greaterThanOrEqualTo: view.safeAreaLayoutGuide.topAnchor, constant: 10),
            card.bottomAnchor.constraint(lessThanOrEqualTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -10),

            hugHeight,
            scrollView.topAnchor.constraint(equalTo: card.topAnchor, constant: 14),
            scrollView.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 14),
            scrollView.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -14),
            scrollView.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -14),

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
            summary.blueprintsGainLine,
            summary.beforeAfterHeadline,
            summary.timingHint.text,
            "Review what you reset and what you keep."
        ].joined(separator: " ")
        UIAccessibility.post(notification: .announcement, argument: announcement)
        guard !UIAccessibility.isReduceMotionEnabled else { return }
        card.transform = CGAffineTransform(translationX: 0, y: 22).scaledBy(x: 0.96, y: 0.96)
        card.alpha = 0.9
        UIView.animate(withDuration: 0.4, delay: 0, usingSpringWithDamping: 0.82, initialSpringVelocity: 0.55) {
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

        let ribbon = CelebrationRibbonView(
            text: "BLUEPRINT RENOVATION",
            fill: CelebrationTheme.blueprint.ribbonFill,
            shade: CelebrationTheme.blueprint.ribbonShade,
            ink: CelebrationTheme.blueprint.ribbonInk,
            fontSize: 13
        )
        ribbon.label.accessibilityTraits = .header
        let stack = UIStackView(arrangedSubviews: [ribbon, DesignArt.imageView(.renovated, height: 96)])
        stack.axis = .vertical
        stack.alignment = .center
        stack.spacing = 2
        stack.translatesAutoresizingMaskIntoConstraints = false
        header.addSubview(stack)

        NSLayoutConstraint.activate([
            grid.topAnchor.constraint(equalTo: header.topAnchor),
            grid.bottomAnchor.constraint(equalTo: header.bottomAnchor),
            grid.leadingAnchor.constraint(equalTo: header.leadingAnchor),
            grid.trailingAnchor.constraint(equalTo: header.trailingAnchor),
            ribbon.widthAnchor.constraint(lessThanOrEqualTo: stack.widthAnchor),
            stack.topAnchor.constraint(equalTo: header.topAnchor, constant: 14),
            stack.bottomAnchor.constraint(equalTo: header.bottomAnchor, constant: -8),
            stack.leadingAnchor.constraint(equalTo: header.leadingAnchor, constant: 8),
            stack.trailingAnchor.constraint(equalTo: header.trailingAnchor, constant: -8),
        ])
        return header
    }

    private func makeComparisonBlock() -> UIView {
        let wrap = UIView()
        DesignChrome.styleCard(wrap, fill: DesignPalette.blueprintWash, borderColor: DesignPalette.blueprintSoft)
        DesignChrome.addStitchBorder(to: wrap, color: DesignPalette.blueprint.withAlphaComponent(0.3))
        wrap.accessibilityIdentifier = "renovationComparison"

        let gain = makeCenteredLabel(
            summary.blueprintsGainLine,
            font: DesignTypography.scaled(size: 16, weight: .semibold),
            color: ConstructionTheme.ink
        )
        let arrow = makeCenteredLabel(
            summary.beforeAfterHeadline,
            font: DesignTypography.scaled(size: 28, weight: .heavy),
            color: Phase3Chrome.blueprintNavy
        )
        arrow.accessibilityLabel = "Production \(summary.currentMultiplierPercent) percent to \(summary.resultingMultiplierPercent) percent"
        let faster = makeCenteredLabel(
            summary.productionFasterDescription,
            font: DesignTypography.scaled(size: 14, weight: .regular),
            color: ConstructionTheme.inkSecondary
        )
        let each = makeCenteredLabel(
            "+\(summary.bonusPerBlueprintPercent)% production per lifetime Blueprint",
            font: DesignTypography.scaled(size: 12, weight: .medium),
            color: ConstructionTheme.inkSecondary
        )
        let stack = UIStackView(arrangedSubviews: [gain, arrow, faster, each])
        stack.axis = .vertical
        stack.spacing = 6
        stack.alignment = .fill
        stack.translatesAutoresizingMaskIntoConstraints = false
        wrap.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: wrap.topAnchor, constant: 16),
            stack.leadingAnchor.constraint(equalTo: wrap.leadingAnchor, constant: 16),
            stack.trailingAnchor.constraint(equalTo: wrap.trailingAnchor, constant: -16),
            stack.bottomAnchor.constraint(equalTo: wrap.bottomAnchor, constant: -16),
        ])
        return wrap
    }

    private func makeTimingChip() -> UIView {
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
        let icon = DesignArt.imageView(doodle, size: 32)

        let text = UILabel()
        text.numberOfLines = 0
        text.setContentHuggingPriority(.required, for: .vertical)
        text.attributedText = {
            let titleAttrs: [NSAttributedString.Key: Any] = [
                .font: DesignTypography.scaled(size: 16, weight: .semibold),
                .foregroundColor: ConstructionTheme.ink
            ]
            let bodyAttrs: [NSAttributedString.Key: Any] = [
                .font: DesignTypography.scaled(size: 14, weight: .regular),
                .foregroundColor: ConstructionTheme.inkSecondary
            ]
            let result = NSMutableAttributedString(string: "Is now a good time?\n", attributes: titleAttrs)
            result.append(NSAttributedString(string: summary.timingHint.text, attributes: bodyAttrs))
            return result
        }()

        let row = UIStackView(arrangedSubviews: [icon, text])
        row.axis = .horizontal
        row.alignment = .center
        row.spacing = 12
        row.isLayoutMarginsRelativeArrangement = true
        row.layoutMargins = UIEdgeInsets(top: 10, left: 12, bottom: 10, right: 12)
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

    private func makeListSection(title: String, tint: UIColor, wash: UIColor, items: [RenovationListItem]) -> UIView {
        let header = makeCenteredLabel(title, font: DesignTypography.headline(), color: tint)
        header.textAlignment = .natural
        header.accessibilityTraits = .header

        let stack = UIStackView(arrangedSubviews: [header] + items.map(makeListRow))
        stack.axis = .vertical
        stack.spacing = 8
        stack.alignment = .fill
        stack.isLayoutMarginsRelativeArrangement = true
        stack.directionalLayoutMargins = NSDirectionalEdgeInsets(top: 12, leading: 14, bottom: 14, trailing: 14)
        DesignChrome.styleCard(stack, fill: wash, borderColor: tint.withAlphaComponent(0.25))
        stack.setContentHuggingPriority(.required, for: .vertical)
        return stack
    }

    private func makeListRow(item: RenovationListItem) -> UIView {
        let badge = UIImageView(image: Self.icon(for: item.symbolName))
        badge.contentMode = .scaleAspectFit
        badge.translatesAutoresizingMaskIntoConstraints = false
        badge.widthAnchor.constraint(equalToConstant: 28).isActive = true
        badge.heightAnchor.constraint(equalToConstant: 28).isActive = true

        let label = UILabel()
        label.text = item.title
        label.font = DesignTypography.scaled(size: 15, weight: .medium)
        label.textColor = ConstructionTheme.ink
        label.numberOfLines = 0
        label.lineBreakMode = .byWordWrapping
        label.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        label.setContentHuggingPriority(.defaultLow, for: .horizontal)

        let row = UIStackView(arrangedSubviews: [badge, label])
        row.axis = .horizontal
        row.spacing = 10
        row.alignment = .center
        return row
    }

    private static func icon(for symbol: String) -> UIImage {
        func art(_ kind: CelebrationArtKind) -> UIImage { DesignArt.tile(kind, size: 28, wash: nil) }
        switch symbol {
        case "list.bullet.clipboard": return art(.job(jobID: nil))
        case "person.3": return art(.yardPurchase(.helper(id: "apprentice")))
        case "dollarsign.circle": return DesignArt.icon(.coin)
        case "hammer": return DesignArt.icon(.hammer)
        case "hand.raised.fill": return art(.yardPurchase(.handle))
        case "star.circle.fill": return art(.yardPurchase(.perk))
        case "person.line.dotted.person.fill": return art(.yardPurchase(.synergy))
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
        // Fonts are scaled once when built. Live adjustment inside these nested
        // stacks was producing empty chrome boxes during layout.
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
        dismiss(animated: true) { [weak self] in
            guard let self else { return }
            self.delegate?.renovationConfirmDidComplete(self, result: result)
        }
    }
}
