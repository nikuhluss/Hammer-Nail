//
//  WelcomeBackViewController.swift
//  Hammer + Nail
//
//  Foreman's Shift Report — warm clipboard reunion card (not a system alert).
//

import UIKit

protocol WelcomeBackViewControllerDelegate: AnyObject {
    func welcomeBackDidDismiss()
    func welcomeBackDidRequestOpenYard()
}

final class WelcomeBackViewController: UIViewController {
    weak var delegate: WelcomeBackViewControllerDelegate?

    private let summary: OfflineProgressSummary
    private let clipboard = UIView()
    private let titleLabel = UILabel()
    private let subtitleLabel = UILabel()
    private let continueButton = UIButton(type: .system)
    private let yardButton = UIButton(type: .system)

    init(summary: OfflineProgressSummary) {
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

        DesignChrome.styleCard(
            clipboard,
            radius: DesignRadius.sheet,
            fill: Phase3Chrome.clipboard,
            borderColor: Phase3Chrome.clipboardEdge,
            borderWidth: DesignStroke.bold,
            shadowed: true
        )
        clipboard.translatesAutoresizingMaskIntoConstraints = false
        clipboard.accessibilityIdentifier = "welcomeBackCard"

        DesignChrome.addStitchBorder(to: clipboard)

        let stampRibbon = CelebrationRibbonView(
            text: "SHIFT REPORT",
            fill: CelebrationTheme.kraft.ribbonFill,
            shade: CelebrationTheme.kraft.ribbonShade,
            ink: CelebrationTheme.kraft.ribbonInk
        )
        let shiftArt = CelebrationIllustrationView(artKind: .welcomeBack)
        shiftArt.heightAnchor.constraint(equalToConstant: 120).isActive = true

        titleLabel.text = "While You Were Away"
        titleLabel.font = ConstructionTheme.menuTitleFont()
        titleLabel.textColor = ConstructionTheme.ink
        titleLabel.textAlignment = .center
        titleLabel.adjustsFontForContentSizeCategory = true
        titleLabel.numberOfLines = 0
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.accessibilityTraits = .header

        subtitleLabel.text = "Your crew kept busy while you were gone."
        subtitleLabel.font = ConstructionTheme.yardBodyFont()
        subtitleLabel.textColor = ConstructionTheme.inkSecondary
        subtitleLabel.textAlignment = .center
        subtitleLabel.numberOfLines = 0
        subtitleLabel.adjustsFontForContentSizeCategory = true
        subtitleLabel.translatesAutoresizingMaskIntoConstraints = false

        func tileRow(_ tiles: [UIView]) -> UIStackView {
            let row = UIStackView(arrangedSubviews: tiles)
            row.spacing = 8
            row.distribution = .fillEqually
            return row
        }
        let tiles = UIStackView(arrangedSubviews: [
            tileRow([
                Phase3Chrome.makeStatTile(
                    title: "Shift Time",
                    value: ConstructionTheme.formatDuration(summary.secondsAway)
                ),
                Phase3Chrome.makeStatTile(
                    title: "Nails Driven",
                    value: "+\(ConstructionTheme.formatBucks(summary.nailsEarned))"
                ),
            ]),
            tileRow([
                Phase3Chrome.makeStatTile(title: "Jobs Finished", value: "\(summary.jobsCompleted)"),
                Phase3Chrome.makeStatTile(
                    title: "Builder Bucks",
                    value: "+\(ConstructionTheme.formatBucks(summary.builderBucksEarned))"
                ),
            ]),
        ])
        tiles.axis = .vertical
        tiles.spacing = 8

        let jobsLabel = UILabel()
        jobsLabel.font = ConstructionTheme.yardMetaFont()
        jobsLabel.textColor = ConstructionTheme.inkSecondary
        jobsLabel.textAlignment = .center
        jobsLabel.numberOfLines = 0
        jobsLabel.adjustsFontForContentSizeCategory = true
        jobsLabel.translatesAutoresizingMaskIntoConstraints = false
        let notes = Self.notes(for: summary)
        jobsLabel.text = notes.joined(separator: "\n")
        jobsLabel.isHidden = notes.isEmpty

        DesignChrome.styleButton(continueButton, .primary, title: "Back to the Board")
        continueButton.accessibilityLabel = "Back to the Board"
        continueButton.accessibilityHint = "Dismiss the offline report and return to hammering"
        continueButton.addTarget(self, action: #selector(continueTapped), for: .touchUpInside)
        continueButton.translatesAutoresizingMaskIntoConstraints = false

        DesignChrome.styleButton(yardButton, .secondary, title: "Open Contractor Yard")
        yardButton.accessibilityLabel = "Open Contractor Yard"
        yardButton.accessibilityHint = "Spend Builder Bucks on handles, helpers, and upgrades"
        yardButton.addTarget(self, action: #selector(yardTapped), for: .touchUpInside)
        yardButton.translatesAutoresizingMaskIntoConstraints = false

        let stack = UIStackView(arrangedSubviews: [
            stampRibbon, shiftArt, titleLabel, subtitleLabel, tiles, jobsLabel, continueButton, yardButton
        ])
        stack.axis = .vertical
        stack.spacing = 12
        stack.translatesAutoresizingMaskIntoConstraints = false
        let scroll = UIScrollView()
        scroll.alwaysBounceVertical = false
        scroll.translatesAutoresizingMaskIntoConstraints = false
        scroll.addSubview(stack)
        clipboard.addSubview(scroll)
        stack.isLayoutMarginsRelativeArrangement = true
        stack.directionalLayoutMargins = NSDirectionalEdgeInsets(top: 0, leading: 6, bottom: 8, trailing: 6)
        view.addSubview(clipboard)

        let fillWidth = clipboard.widthAnchor.constraint(equalTo: view.widthAnchor, constant: -48)
        fillWidth.priority = .defaultHigh
        // Hug the report, but scroll once large text makes it taller than the screen.
        let hugHeight = scroll.heightAnchor.constraint(equalTo: stack.heightAnchor)
        hugHeight.priority = .defaultHigh
        NSLayoutConstraint.activate([
            fillWidth,
            clipboard.leadingAnchor.constraint(greaterThanOrEqualTo: view.leadingAnchor, constant: 24),
            clipboard.widthAnchor.constraint(lessThanOrEqualToConstant: 440),
            clipboard.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            clipboard.centerYAnchor.constraint(equalTo: view.centerYAnchor),

            hugHeight,
            clipboard.topAnchor.constraint(greaterThanOrEqualTo: view.safeAreaLayoutGuide.topAnchor, constant: 12),
            scroll.topAnchor.constraint(equalTo: clipboard.topAnchor, constant: 22),
            scroll.leadingAnchor.constraint(equalTo: clipboard.leadingAnchor, constant: 14),
            scroll.trailingAnchor.constraint(equalTo: clipboard.trailingAnchor, constant: -14),
            scroll.bottomAnchor.constraint(equalTo: clipboard.bottomAnchor, constant: -14),
            stack.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor),
            stack.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor),
            stack.leadingAnchor.constraint(equalTo: scroll.contentLayoutGuide.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: scroll.contentLayoutGuide.trailingAnchor),
            stack.widthAnchor.constraint(equalTo: scroll.frameLayoutGuide.widthAnchor),
        ])
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        let announcement = [
            "While you were away.",
            "Shift time \(ConstructionTheme.formatDuration(summary.secondsAway)).",
            "Plus \(ConstructionTheme.formatBucks(summary.nailsEarned)) nails.",
            "Plus \(ConstructionTheme.formatBucks(summary.builderBucksEarned)) Builder Bucks.",
            "\(summary.jobsCompleted) jobs finished."
        ].joined(separator: " ")
        UIAccessibility.post(notification: .announcement, argument: announcement)
        guard !UIAccessibility.isReduceMotionEnabled else { return }
        clipboard.transform = CGAffineTransform(translationX: 0, y: 18).scaledBy(x: 0.97, y: 0.97)
        clipboard.alpha = 0.88
        UIView.animate(withDuration: 0.34, delay: 0, usingSpringWithDamping: 0.84, initialSpringVelocity: 0.55) {
            self.clipboard.transform = .identity
            self.clipboard.alpha = 1
        }
    }

    @objc private func continueTapped() {
        dismiss(animated: true) { [weak self] in
            self?.delegate?.welcomeBackDidDismiss()
        }
    }

    @objc private func yardTapped() {
        dismiss(animated: true) { [weak self] in
            self?.delegate?.welcomeBackDidRequestOpenYard()
        }
    }

    /// Detail lines under the stat tiles: the offline limit, then what was finished.
    static func notes(for summary: OfflineProgressSummary) -> [String] {
        var notes: [String] = []
        if summary.cappedSeconds < summary.secondsAway {
            notes.append(
                "Offline cap applied: crew worked \(ConstructionTheme.formatDuration(summary.cappedSeconds)) of \(ConstructionTheme.formatDuration(summary.secondsAway)) away. Raise the cap with Pro Hammer or Offline Crew perks."
            )
        } else {
            notes.append("Full offline shift counted — no cap truncated this report.")
        }
        if summary.jobsCompleted > 0 {
            let listed = summary.completedJobNames.prefix(3)
            let more = summary.jobsCompleted - listed.count
            notes.append("Finished: " + listed.joined(separator: ", ") + (more > 0 ? " and \(more) more" : ""))
        }
        return notes
    }
}
