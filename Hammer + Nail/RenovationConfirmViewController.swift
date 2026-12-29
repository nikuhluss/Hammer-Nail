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
        view.backgroundColor = UIColor.black.withAlphaComponent(0.5)
        view.accessibilityViewIsModal = true
        view.accessibilityIdentifier = "renovationConfirmScreen"

        card.backgroundColor = ConstructionTheme.cardFill
        card.layer.cornerRadius = 18
        card.layer.cornerCurve = .continuous
        card.layer.borderWidth = 2
        card.layer.borderColor = Phase3Chrome.blueprintNavy.cgColor
        card.layer.shadowColor = UIColor.black.cgColor
        card.layer.shadowOpacity = 0.22
        card.layer.shadowRadius = 16
        card.layer.shadowOffset = CGSize(width: 0, height: 8)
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
                font: DesignTypography.roundedFixed(size: 20, weight: .bold),
                color: ConstructionTheme.ink
            ),
            comparison,
            timing,
            makeListSection(
                title: "You reset",
                tint: ConstructionTheme.safetyOrange,
                items: summary.resets
            ),
            makeListSection(
                title: "You keep",
                tint: ConstructionTheme.ownedBadgeFill,
                items: summary.keeps
            ),
            makeConfirmButton(),
            makeCancelButton()
        ])
        content.axis = .vertical
        content.spacing = 14
        content.alignment = .fill
        content.distribution = .fill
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
        header.backgroundColor = Phase3Chrome.blueprintNavy
        header.layer.cornerRadius = 10
        header.layer.cornerCurve = .continuous
        header.layer.borderWidth = 1
        header.layer.borderColor = Phase3Chrome.blueprintLine.cgColor
        header.accessibilityIdentifier = "renovationConfirmHeader"

        let grid = BlueprintGridView()
        grid.backgroundColor = .clear
        grid.isOpaque = false
        grid.isUserInteractionEnabled = false
        grid.translatesAutoresizingMaskIntoConstraints = false
        header.addSubview(grid)

        let label = UILabel()
        label.text = "BLUEPRINT RENOVATION"
        label.font = DesignTypography.roundedFixed(size: 14, weight: .heavy)
        label.textColor = .white
        label.textAlignment = .center
        label.numberOfLines = 1
        label.translatesAutoresizingMaskIntoConstraints = false
        header.addSubview(label)
        header.bringSubviewToFront(label)

        NSLayoutConstraint.activate([
            grid.topAnchor.constraint(equalTo: header.topAnchor),
            grid.bottomAnchor.constraint(equalTo: header.bottomAnchor),
            grid.leadingAnchor.constraint(equalTo: header.leadingAnchor),
            grid.trailingAnchor.constraint(equalTo: header.trailingAnchor),
            label.topAnchor.constraint(equalTo: header.topAnchor, constant: 12),
            label.bottomAnchor.constraint(equalTo: header.bottomAnchor, constant: -12),
            label.leadingAnchor.constraint(equalTo: header.leadingAnchor, constant: 12),
            label.trailingAnchor.constraint(equalTo: header.trailingAnchor, constant: -12),
            header.heightAnchor.constraint(greaterThanOrEqualToConstant: 44),
        ])
        return header
    }

    private func makeComparisonBlock() -> UIView {
        let wrap = UIView()
        wrap.backgroundColor = Phase3Chrome.clipboard
        wrap.layer.cornerRadius = 12
        wrap.layer.cornerCurve = .continuous
        wrap.layer.borderWidth = 1.5
        wrap.layer.borderColor = Phase3Chrome.brassDark.withAlphaComponent(0.55).cgColor
        wrap.accessibilityIdentifier = "renovationComparison"

        let gain = makeCenteredLabel(
            summary.blueprintsGainLine,
            font: DesignTypography.roundedFixed(size: 16, weight: .semibold),
            color: ConstructionTheme.ink
        )
        let arrow = makeCenteredLabel(
            summary.beforeAfterHeadline,
            font: DesignTypography.roundedFixed(size: 26, weight: .bold),
            color: Phase3Chrome.blueprintNavy
        )
        arrow.accessibilityLabel = "Production \(summary.currentMultiplierPercent) percent to \(summary.resultingMultiplierPercent) percent"
        let faster = makeCenteredLabel(
            summary.productionFasterDescription,
            font: DesignTypography.roundedFixed(size: 14, weight: .regular),
            color: ConstructionTheme.inkSecondary
        )
        let each = makeCenteredLabel(
            "+\(summary.bonusPerBlueprintPercent)% production per lifetime Blueprint",
            font: DesignTypography.roundedFixed(size: 12, weight: .medium),
            color: ConstructionTheme.inkSecondary
        )
        let stack = UIStackView(arrangedSubviews: [gain, arrow, faster, each])
        stack.axis = .vertical
        stack.spacing = 6
        stack.alignment = .fill
        stack.translatesAutoresizingMaskIntoConstraints = false
        wrap.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: wrap.topAnchor, constant: 14),
            stack.leadingAnchor.constraint(equalTo: wrap.leadingAnchor, constant: 12),
            stack.trailingAnchor.constraint(equalTo: wrap.trailingAnchor, constant: -12),
            stack.bottomAnchor.constraint(equalTo: wrap.bottomAnchor, constant: -14),
        ])
        return wrap
    }

    private func makeTimingChip() -> UIView {
        let chip = UIView()
        chip.layer.cornerRadius = 10
        chip.layer.cornerCurve = .continuous
        chip.layer.borderWidth = 1.2
        chip.accessibilityIdentifier = "renovationTimingHint"
        switch summary.timingHint.kind {
        case .strong:
            chip.backgroundColor = UIColor(red: 0.88, green: 0.95, blue: 0.90, alpha: 1)
            chip.layer.borderColor = ConstructionTheme.ownedBadgeFill.cgColor
        case .fair:
            chip.backgroundColor = Phase3Chrome.brass.withAlphaComponent(0.28)
            chip.layer.borderColor = Phase3Chrome.brassDark.cgColor
        case .early:
            chip.backgroundColor = ConstructionTheme.sawdust
            chip.layer.borderColor = ConstructionTheme.steel.withAlphaComponent(0.45).cgColor
        }

        let iconName: String
        switch summary.timingHint.kind {
        case .strong: iconName = "hand.thumbsup.fill"
        case .fair: iconName = "checkmark.circle.fill"
        case .early: iconName = "clock.fill"
        }
        let icon = UIImageView(image: UIImage(systemName: iconName))
        icon.tintColor = ConstructionTheme.ink
        icon.contentMode = .scaleAspectFit
        icon.setContentHuggingPriority(.required, for: .horizontal)
        icon.setContentCompressionResistancePriority(.required, for: .horizontal)
        NSLayoutConstraint.activate([
            icon.widthAnchor.constraint(equalToConstant: 20),
            icon.heightAnchor.constraint(equalToConstant: 20),
        ])

        let text = UILabel()
        text.numberOfLines = 0
        text.setContentHuggingPriority(.required, for: .vertical)
        text.attributedText = {
            let titleAttrs: [NSAttributedString.Key: Any] = [
                .font: DesignTypography.roundedFixed(size: 16, weight: .semibold),
                .foregroundColor: ConstructionTheme.ink
            ]
            let bodyAttrs: [NSAttributedString.Key: Any] = [
                .font: DesignTypography.roundedFixed(size: 14, weight: .regular),
                .foregroundColor: ConstructionTheme.inkSecondary
            ]
            let result = NSMutableAttributedString(string: "Is now a good time?\n", attributes: titleAttrs)
            result.append(NSAttributedString(string: summary.timingHint.text, attributes: bodyAttrs))
            return result
        }()

        let row = UIStackView(arrangedSubviews: [icon, text])
        row.axis = .horizontal
        row.alignment = .top
        row.spacing = 10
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

    private func makeListSection(title: String, tint: UIColor, items: [RenovationListItem]) -> UIView {
        let header = UILabel()
        header.text = title.uppercased()
        header.font = DesignTypography.roundedFixed(size: 13, weight: .heavy)
        header.textColor = tint
        header.numberOfLines = 1
        header.setContentHuggingPriority(.required, for: .vertical)
        header.setContentCompressionResistancePriority(.required, for: .vertical)

        let rows = UIStackView()
        rows.axis = .vertical
        rows.spacing = 8
        for item in items {
            rows.addArrangedSubview(makeListRow(item: item, tint: tint))
        }

        let stack = UIStackView(arrangedSubviews: [header, rows])
        stack.axis = .vertical
        stack.spacing = 8
        stack.alignment = .fill
        stack.setContentHuggingPriority(.required, for: .vertical)
        stack.accessibilityLabel = "\(title). " + items.map(\.title).joined(separator: ". ")
        return stack
    }

    private func makeListRow(item: RenovationListItem, tint: UIColor) -> UIView {
        let badge = UIImageView(image: UIImage(systemName: item.symbolName))
        badge.tintColor = tint
        badge.contentMode = .scaleAspectFit
        badge.translatesAutoresizingMaskIntoConstraints = false
        badge.widthAnchor.constraint(equalToConstant: 22).isActive = true
        badge.heightAnchor.constraint(equalToConstant: 22).isActive = true
        badge.setContentHuggingPriority(.required, for: .horizontal)

        let label = UILabel()
        label.text = item.title
        label.font = DesignTypography.roundedFixed(size: 15, weight: .regular)
        label.textColor = ConstructionTheme.ink
        label.numberOfLines = 0
        label.lineBreakMode = .byWordWrapping
        label.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        label.setContentHuggingPriority(.defaultLow, for: .horizontal)

        let row = UIStackView(arrangedSubviews: [badge, label])
        row.axis = .horizontal
        row.spacing = 10
        row.alignment = .top
        return row
    }

    private func makeConfirmButton() -> UIButton {
        var config = UIButton.Configuration.filled()
        config.title = summary.confirmButtonTitle
        config.baseBackgroundColor = Phase3Chrome.blueprintNavy
        config.baseForegroundColor = Phase3Chrome.brassLight
        config.cornerStyle = .large
        config.contentInsets = NSDirectionalEdgeInsets(top: 14, leading: 18, bottom: 14, trailing: 18)
        config.image = UIImage(systemName: "arrow.triangle.2.circlepath")
        config.imagePadding = 8
        config.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { incoming in
            var outgoing = incoming
            outgoing.font = ConstructionTheme.yardBuyFont()
            return outgoing
        }
        let button = UIButton(configuration: config)
        DesignChrome.applyContinuousCorners(button, radius: DesignRadius.button)
        DesignMotion.attachPressAnimation(to: button)
        button.accessibilityIdentifier = "renovationConfirmButton"
        button.accessibilityLabel = summary.confirmButtonTitle
        button.accessibilityHint = "Shows a second confirmation, then starts a fresh job site with permanent Blueprint bonus"
        button.addTarget(self, action: #selector(confirmTapped), for: .touchUpInside)
        return button
    }

    private func makeCancelButton() -> UIButton {
        var config = UIButton.Configuration.bordered()
        config.title = "Not yet"
        config.baseForegroundColor = ConstructionTheme.darkWood
        config.background.strokeColor = Phase3Chrome.clipboardEdge
        config.background.strokeWidth = DesignStroke.soft
        config.cornerStyle = .large
        config.contentInsets = NSDirectionalEdgeInsets(top: 12, leading: 16, bottom: 12, trailing: 16)
        let button = UIButton(configuration: config)
        DesignChrome.applyContinuousCorners(button, radius: DesignRadius.button)
        DesignMotion.attachPressAnimation(to: button)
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
        // Fixed system fonts here — Dynamic Type scaling on nested stretched stack
        // views was producing empty chrome boxes during layout.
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
