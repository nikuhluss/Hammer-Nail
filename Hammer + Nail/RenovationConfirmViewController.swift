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
        card.layer.borderWidth = 2
        card.layer.borderColor = Phase3Chrome.blueprintNavy.cgColor
        card.layer.shadowColor = UIColor.black.cgColor
        card.layer.shadowOpacity = 0.22
        card.layer.shadowRadius = 16
        card.layer.shadowOffset = CGSize(width: 0, height: 8)
        card.translatesAutoresizingMaskIntoConstraints = false
        card.accessibilityIdentifier = "renovationConfirmCard"

        scrollView.alwaysBounceVertical = true
        scrollView.translatesAutoresizingMaskIntoConstraints = false

        let header = makeBlueprintHeader()
        let pitch = makeLabel(summary.pitch, font: ConstructionTheme.yardHeaderFont(), color: ConstructionTheme.ink, align: .center)
        pitch.accessibilityTraits = .header

        let comparison = makeComparisonBlock()
        let timing = makeTimingChip()
        let resets = makeListSection(
            title: "You reset",
            tint: ConstructionTheme.safetyOrange,
            items: summary.resets,
            accessibilityPrefix: "Resets"
        )
        let keeps = makeListSection(
            title: "You keep",
            tint: ConstructionTheme.ownedBadgeFill,
            items: summary.keeps,
            accessibilityPrefix: "Keeps"
        )

        var confirmConfig = UIButton.Configuration.filled()
        confirmConfig.title = summary.confirmButtonTitle
        confirmConfig.baseBackgroundColor = Phase3Chrome.blueprintNavy
        confirmConfig.baseForegroundColor = Phase3Chrome.brassLight
        confirmConfig.cornerStyle = .medium
        confirmConfig.contentInsets = NSDirectionalEdgeInsets(top: 14, leading: 18, bottom: 14, trailing: 18)
        confirmConfig.image = UIImage(systemName: "arrow.triangle.2.circlepath")
        confirmConfig.imagePadding = 8
        confirmConfig.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { incoming in
            var outgoing = incoming
            outgoing.font = ConstructionTheme.yardBuyFont()
            return outgoing
        }
        let confirm = UIButton(configuration: confirmConfig)
        confirm.accessibilityIdentifier = "renovationConfirmButton"
        confirm.accessibilityLabel = summary.confirmButtonTitle
        confirm.accessibilityHint = "Shows a second confirmation, then starts a fresh job site with permanent Blueprint bonus"
        confirm.addTarget(self, action: #selector(confirmTapped), for: .touchUpInside)
        confirm.translatesAutoresizingMaskIntoConstraints = false

        var cancelConfig = UIButton.Configuration.bordered()
        cancelConfig.title = "Not yet"
        cancelConfig.baseForegroundColor = ConstructionTheme.darkWood
        cancelConfig.background.strokeColor = Phase3Chrome.clipboardEdge
        cancelConfig.background.strokeWidth = 1.5
        cancelConfig.cornerStyle = .medium
        cancelConfig.contentInsets = NSDirectionalEdgeInsets(top: 12, leading: 16, bottom: 12, trailing: 16)
        let cancel = UIButton(configuration: cancelConfig)
        cancel.accessibilityLabel = "Not yet"
        cancel.accessibilityHint = "Dismiss without renovating"
        cancel.addTarget(self, action: #selector(cancelTapped), for: .touchUpInside)
        cancel.translatesAutoresizingMaskIntoConstraints = false

        let stack = UIStackView(arrangedSubviews: [
            header, pitch, comparison, timing, resets, keeps, confirm, cancel
        ])
        stack.axis = .vertical
        stack.spacing = 14
        stack.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(stack)
        card.addSubview(scrollView)
        view.addSubview(card)

        let fillWidth = card.widthAnchor.constraint(equalTo: view.widthAnchor, constant: -36)
        fillWidth.priority = .defaultHigh
        NSLayoutConstraint.activate([
            fillWidth,
            card.leadingAnchor.constraint(greaterThanOrEqualTo: view.leadingAnchor, constant: 18),
            card.widthAnchor.constraint(lessThanOrEqualToConstant: 520),
            card.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            card.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            card.topAnchor.constraint(greaterThanOrEqualTo: view.safeAreaLayoutGuide.topAnchor, constant: 10),
            card.bottomAnchor.constraint(lessThanOrEqualTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -10),

            scrollView.topAnchor.constraint(equalTo: card.topAnchor, constant: 14),
            scrollView.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 14),
            scrollView.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -14),
            scrollView.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -14),

            stack.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor),
            stack.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor),
            stack.leadingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.trailingAnchor),
            stack.widthAnchor.constraint(equalTo: scrollView.frameLayoutGuide.widthAnchor),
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
        let header = Phase3Chrome.blueprintSectionContainer(title: "BLUEPRINT RENOVATION")
        header.accessibilityIdentifier = "renovationConfirmHeader"
        return header
    }

    private func makeComparisonBlock() -> UIView {
        let wrap = UIView()
        wrap.backgroundColor = Phase3Chrome.clipboard
        wrap.layer.cornerRadius = 12
        wrap.layer.borderWidth = 1.5
        wrap.layer.borderColor = Phase3Chrome.brassDark.withAlphaComponent(0.55).cgColor
        wrap.translatesAutoresizingMaskIntoConstraints = false
        wrap.accessibilityIdentifier = "renovationComparison"

        let gain = makeLabel(
            summary.blueprintsGainLine,
            font: ConstructionTheme.yardTitleFont(),
            color: ConstructionTheme.ink,
            align: .center
        )
        let arrow = makeLabel(
            summary.beforeAfterHeadline,
            font: ConstructionTheme.menuTitleFont(),
            color: Phase3Chrome.blueprintNavy,
            align: .center
        )
        arrow.accessibilityLabel = "Production \(summary.currentMultiplierPercent) percent to \(summary.resultingMultiplierPercent) percent"
        let faster = makeLabel(
            summary.productionFasterDescription,
            font: ConstructionTheme.yardBodyFont(),
            color: ConstructionTheme.inkSecondary,
            align: .center
        )
        let each = makeLabel(
            "+\(summary.bonusPerBlueprintPercent)% production per lifetime Blueprint",
            font: ConstructionTheme.yardMetaFont(),
            color: ConstructionTheme.inkSecondary,
            align: .center
        )

        let stack = UIStackView(arrangedSubviews: [gain, arrow, faster, each])
        stack.axis = .vertical
        stack.spacing = 6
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
        chip.translatesAutoresizingMaskIntoConstraints = false
        chip.accessibilityIdentifier = "renovationTimingHint"
        switch summary.timingHint.kind {
        case .strong:
            chip.backgroundColor = ConstructionTheme.ownedBadgeFill.withAlphaComponent(0.14)
            chip.layer.borderColor = ConstructionTheme.ownedBadgeFill.cgColor
        case .fair:
            chip.backgroundColor = Phase3Chrome.brass.withAlphaComponent(0.22)
            chip.layer.borderColor = Phase3Chrome.brassDark.cgColor
        case .early:
            chip.backgroundColor = ConstructionTheme.sawdust
            chip.layer.borderColor = ConstructionTheme.steel.withAlphaComponent(0.45).cgColor
        }
        chip.layer.borderWidth = 1.2

        let iconName: String
        switch summary.timingHint.kind {
        case .strong: iconName = "hand.thumbsup.fill"
        case .fair: iconName = "checkmark.circle.fill"
        case .early: iconName = "clock.fill"
        }
        let icon = UIImageView(image: UIImage(systemName: iconName))
        icon.tintColor = ConstructionTheme.ink
        icon.translatesAutoresizingMaskIntoConstraints = false

        let label = makeLabel(
            "Is now a good time?\n\(summary.timingHint.text)",
            font: ConstructionTheme.yardBodyFont(),
            color: ConstructionTheme.ink,
            align: .left
        )
        label.translatesAutoresizingMaskIntoConstraints = false

        chip.addSubview(icon)
        chip.addSubview(label)
        NSLayoutConstraint.activate([
            icon.leadingAnchor.constraint(equalTo: chip.leadingAnchor, constant: 12),
            icon.topAnchor.constraint(equalTo: chip.topAnchor, constant: 12),
            icon.widthAnchor.constraint(equalToConstant: 20),
            icon.heightAnchor.constraint(equalToConstant: 20),
            label.leadingAnchor.constraint(equalTo: icon.trailingAnchor, constant: 10),
            label.trailingAnchor.constraint(equalTo: chip.trailingAnchor, constant: -12),
            label.topAnchor.constraint(equalTo: chip.topAnchor, constant: 10),
            label.bottomAnchor.constraint(equalTo: chip.bottomAnchor, constant: -10),
        ])
        return chip
    }

    private func makeListSection(
        title: String,
        tint: UIColor,
        items: [RenovationListItem],
        accessibilityPrefix: String
    ) -> UIView {
        let wrap = UIView()
        wrap.translatesAutoresizingMaskIntoConstraints = false

        let header = makeLabel(title.uppercased(), font: ConstructionTheme.yardSectionFont(), color: tint, align: .left)
        header.translatesAutoresizingMaskIntoConstraints = false

        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = 8
        stack.translatesAutoresizingMaskIntoConstraints = false
        for item in items {
            stack.addArrangedSubview(makeListRow(item: item, tint: tint))
        }

        wrap.addSubview(header)
        wrap.addSubview(stack)
        NSLayoutConstraint.activate([
            header.topAnchor.constraint(equalTo: wrap.topAnchor),
            header.leadingAnchor.constraint(equalTo: wrap.leadingAnchor),
            header.trailingAnchor.constraint(equalTo: wrap.trailingAnchor),
            stack.topAnchor.constraint(equalTo: header.bottomAnchor, constant: 8),
            stack.leadingAnchor.constraint(equalTo: wrap.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: wrap.trailingAnchor),
            stack.bottomAnchor.constraint(equalTo: wrap.bottomAnchor),
        ])
        wrap.accessibilityLabel = "\(accessibilityPrefix). " + items.map(\.title).joined(separator: ". ")
        return wrap
    }

    private func makeListRow(item: RenovationListItem, tint: UIColor) -> UIView {
        let row = UIStackView()
        row.axis = .horizontal
        row.spacing = 10
        row.alignment = .top

        let badge = UIImageView(image: UIImage(systemName: item.symbolName))
        badge.tintColor = tint
        badge.contentMode = .scaleAspectFit
        badge.translatesAutoresizingMaskIntoConstraints = false
        badge.widthAnchor.constraint(equalToConstant: 22).isActive = true
        badge.heightAnchor.constraint(equalToConstant: 22).isActive = true

        let label = makeLabel(item.title, font: ConstructionTheme.yardBodyFont(), color: ConstructionTheme.ink, align: .left)
        row.addArrangedSubview(badge)
        row.addArrangedSubview(label)
        return row
    }

    private func makeLabel(_ text: String, font: UIFont, color: UIColor, align: NSTextAlignment) -> UILabel {
        let label = UILabel()
        label.text = text
        label.font = font
        label.textColor = color
        label.textAlignment = align
        label.numberOfLines = 0
        label.adjustsFontForContentSizeCategory = true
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
