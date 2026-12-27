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
    private let clipBar = UIView()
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
        view.backgroundColor = UIColor.black.withAlphaComponent(0.42)
        view.accessibilityViewIsModal = true

        clipboard.backgroundColor = Phase3Chrome.clipboard
        clipboard.layer.cornerRadius = 16
        clipboard.layer.borderWidth = 1.5
        clipboard.layer.borderColor = Phase3Chrome.clipboardEdge.cgColor
        clipboard.layer.shadowColor = UIColor.black.cgColor
        clipboard.layer.shadowOpacity = 0.18
        clipboard.layer.shadowRadius = 14
        clipboard.layer.shadowOffset = CGSize(width: 0, height: 6)
        clipboard.translatesAutoresizingMaskIntoConstraints = false
        clipboard.accessibilityIdentifier = "welcomeBackCard"

        clipBar.backgroundColor = Phase3Chrome.clipboardClip
        clipBar.layer.cornerRadius = 5
        clipBar.translatesAutoresizingMaskIntoConstraints = false

        titleLabel.text = "Foreman's Shift Report"
        titleLabel.font = ConstructionTheme.yardHeaderFont()
        titleLabel.textColor = ConstructionTheme.ink
        titleLabel.textAlignment = .center
        titleLabel.adjustsFontForContentSizeCategory = true
        titleLabel.numberOfLines = 0
        titleLabel.translatesAutoresizingMaskIntoConstraints = false

        subtitleLabel.text = "Welcome back, contractor — here's what the crew finished."
        subtitleLabel.font = ConstructionTheme.yardBodyFont()
        subtitleLabel.textColor = ConstructionTheme.inkSecondary
        subtitleLabel.textAlignment = .center
        subtitleLabel.numberOfLines = 0
        subtitleLabel.adjustsFontForContentSizeCategory = true
        subtitleLabel.translatesAutoresizingMaskIntoConstraints = false

        let away = ConstructionTheme.formatDuration(summary.secondsAway)
        let worked = ConstructionTheme.formatDuration(summary.cappedSeconds)
        let tiles = UIStackView(arrangedSubviews: [
            Phase3Chrome.makeStatTile(title: "Away", value: away),
            Phase3Chrome.makeStatTile(title: "Crew Worked", value: worked),
            Phase3Chrome.makeStatTile(
                title: "Nails",
                value: "+\(ConstructionTheme.formatBucks(summary.nailsEarned))"
            ),
            Phase3Chrome.makeStatTile(
                title: "Builder Bucks",
                value: summary.builderBucksEarned > 0
                    ? "+\(ConstructionTheme.formatBucks(summary.builderBucksEarned))"
                    : "—"
            ),
        ])
        tiles.axis = .horizontal
        tiles.spacing = 8
        tiles.distribution = .fillEqually
        tiles.translatesAutoresizingMaskIntoConstraints = false

        let jobsLabel = UILabel()
        jobsLabel.font = ConstructionTheme.yardBodyFont()
        jobsLabel.textColor = ConstructionTheme.ink
        jobsLabel.textAlignment = .center
        jobsLabel.numberOfLines = 0
        jobsLabel.adjustsFontForContentSizeCategory = true
        jobsLabel.translatesAutoresizingMaskIntoConstraints = false
        if summary.jobsCompleted > 0 {
            var text = "\(summary.jobsCompleted) job\(summary.jobsCompleted == 1 ? "" : "s") / Work Order\(summary.jobsCompleted == 1 ? "" : "s") finished"
            if !summary.completedJobNames.isEmpty {
                let listed = summary.completedJobNames.prefix(3).joined(separator: " · ")
                let more = summary.completedJobNames.count > 3 ? " · …" : ""
                text += "\n\(listed)\(more)"
            }
            jobsLabel.text = text
        } else {
            jobsLabel.text = "No jobs wrapped yet — nails still stacked up."
            jobsLabel.textColor = ConstructionTheme.inkSecondary
        }

        var continueConfig = UIButton.Configuration.filled()
        continueConfig.title = "Back to the Board"
        continueConfig.baseBackgroundColor = ConstructionTheme.safetyOrange
        continueConfig.baseForegroundColor = .white
        continueConfig.cornerStyle = .medium
        continueConfig.contentInsets = NSDirectionalEdgeInsets(top: 12, leading: 16, bottom: 12, trailing: 16)
        continueConfig.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { incoming in
            var outgoing = incoming
            outgoing.font = ConstructionTheme.yardBuyFont()
            return outgoing
        }
        continueButton.configuration = continueConfig
        continueButton.addTarget(self, action: #selector(continueTapped), for: .touchUpInside)
        continueButton.translatesAutoresizingMaskIntoConstraints = false

        var yardConfig = UIButton.Configuration.bordered()
        yardConfig.title = "Open Yard"
        yardConfig.baseForegroundColor = ConstructionTheme.darkWood
        yardConfig.background.backgroundColor = ConstructionTheme.hardHat.withAlphaComponent(0.35)
        yardConfig.background.strokeColor = Phase3Chrome.clipboardEdge
        yardConfig.background.strokeWidth = 1.5
        yardConfig.cornerStyle = .medium
        yardConfig.contentInsets = NSDirectionalEdgeInsets(top: 12, leading: 16, bottom: 12, trailing: 16)
        yardConfig.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { incoming in
            var outgoing = incoming
            outgoing.font = ConstructionTheme.yardBuyFont()
            return outgoing
        }
        yardButton.configuration = yardConfig
        yardButton.addTarget(self, action: #selector(yardTapped), for: .touchUpInside)
        yardButton.translatesAutoresizingMaskIntoConstraints = false

        let stack = UIStackView(arrangedSubviews: [
            titleLabel, subtitleLabel, tiles, jobsLabel, continueButton, yardButton
        ])
        stack.axis = .vertical
        stack.spacing = 12
        stack.translatesAutoresizingMaskIntoConstraints = false
        clipboard.addSubview(clipBar)
        clipboard.addSubview(stack)
        view.addSubview(clipboard)

        NSLayoutConstraint.activate([
            clipboard.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 24),
            clipboard.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -24),
            clipboard.centerYAnchor.constraint(equalTo: view.centerYAnchor),

            clipBar.topAnchor.constraint(equalTo: clipboard.topAnchor, constant: -6),
            clipBar.centerXAnchor.constraint(equalTo: clipboard.centerXAnchor),
            clipBar.widthAnchor.constraint(equalToConstant: 54),
            clipBar.heightAnchor.constraint(equalToConstant: 14),

            stack.topAnchor.constraint(equalTo: clipboard.topAnchor, constant: 22),
            stack.leadingAnchor.constraint(equalTo: clipboard.leadingAnchor, constant: 16),
            stack.trailingAnchor.constraint(equalTo: clipboard.trailingAnchor, constant: -16),
            stack.bottomAnchor.constraint(equalTo: clipboard.bottomAnchor, constant: -18),

            tiles.heightAnchor.constraint(greaterThanOrEqualToConstant: 64),
        ])
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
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

    /// Kept for unit tests that assert scannable offline copy.
    static func bodyText(for summary: OfflineProgressSummary) -> String {
        let away = ConstructionTheme.formatDuration(summary.secondsAway)
        let capped = ConstructionTheme.formatDuration(summary.cappedSeconds)
        var lines = [
            "Away \(away) · crew worked \(capped)",
            "+\(ConstructionTheme.formatBucks(summary.nailsEarned)) nails driven",
        ]
        if summary.builderBucksEarned > 0 {
            lines.append("+\(ConstructionTheme.formatBucks(summary.builderBucksEarned)) Builder Bucks")
        }
        if summary.jobsCompleted > 0 {
            lines.append("\(summary.jobsCompleted) job\(summary.jobsCompleted == 1 ? "" : "s") / Work Order\(summary.jobsCompleted == 1 ? "" : "s") finished")
            if !summary.completedJobNames.isEmpty {
                let listed = summary.completedJobNames.prefix(4).joined(separator: " · ")
                let more = summary.completedJobNames.count > 4 ? " · …" : ""
                lines.append(listed + more)
            }
        }
        return lines.joined(separator: "\n")
    }
}
