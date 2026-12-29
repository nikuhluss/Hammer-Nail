//
//  PrivacyPolicyViewController.swift
//  Hammer + Nail
//

import UIKit

enum AppLegal {
    static let privacyPolicy = """
    Hammer! Privacy Policy

    Last updated: December 28, 2026

    Hammer! is a single-player construction idle game. This policy describes what the app stores and what is shared with Apple services you already use.

    What stays on your device
    Game progress (nails, Builder Bucks, jobs, upgrades, helpers, hammer colors, Workshop trophies, and earnable cosmetics) is saved locally on your iPhone or iPad. We do not run our own servers and we do not create player accounts.

    Apple services
    • In-App Purchases are processed by Apple. Apple may share purchase receipts with the app so we can unlock colors, Pro Hammer, or Builder Bucks crates.
    • Game Center is optional. If you are signed in, Apple receives your leaderboard score (total nails hammered), achievement progress, and your Game Center identity so the leaderboard and achievements can work.
    • iCloud Key-Value Storage is optional. If you are signed in to iCloud on the device, a compact copy of your save can sync between your iPhone and iPad so progress stays aligned. Sync never sends data to our servers.

    What we do not do
    • No ads
    • No third-party analytics or tracking SDKs
    • No sale of personal data
    • No collection of contacts, photos, location, microphone, or camera

    Children
    The game is a general-audience construction toy. It does not knowingly collect personal information from children.

    Your choices
    You can delete local progress by deleting the app. Game Center data is managed in iOS Settings. Purchase history is managed with your Apple ID.

    Contact
    Use the Support link on the Hammer! App Store page to reach the developer.
    """
}

final class PrivacyPolicyViewController: UIViewController {
    private let textView = UITextView()

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = ConstructionTheme.sawdust
        title = "Privacy Policy"

        navigationItem.rightBarButtonItem = UIBarButtonItem(
            barButtonSystemItem: .done,
            target: self,
            action: #selector(closeTapped)
        )
        if let nav = navigationController {
            ConstructionTheme.applyReadableNavigationBar(to: nav)
        }

        textView.text = AppLegal.privacyPolicy
        textView.font = DesignTypography.body()
        textView.adjustsFontForContentSizeCategory = true
        textView.textColor = ConstructionTheme.ink
        textView.backgroundColor = .clear
        textView.isEditable = false
        textView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(textView)

        NSLayoutConstraint.activate([
            textView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 8),
            textView.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            textView.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            textView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
    }

    @objc private func closeTapped() {
        dismiss(animated: true)
    }
}

final class SettingsViewController: UIViewController {
    var storeManager: StoreManager?
    var gameCenter: GameCenterManager = .shared
    var onSyncRequested: (() -> Void)?

    private let gameCenterButton = UIButton(type: .system)
    private let gameCenterDetailLabel = UILabel()
    private let iCloudStatusLabel = UILabel()
    private let iCloudSyncButton = UIButton(type: .system)
    private let soundSwitch = UISwitch()
    private let hapticsSwitch = UISwitch()
    private let hammerSideControl = UISegmentedControl(items: HammerSide.allCases.map(\.displayName))
    private var authObserver: NSObjectProtocol?

    /// Accessibility / UITest markers for section headers in display order.
    static let sectionAccessibilityIDs: [SettingsSectionID: String] = [
        .soundAndHaptics: "settings.section.soundAndHaptics",
        .hammerSide: "settings.section.hammerSide",
        .gameCenter: "settings.section.gameCenter",
        .iCloud: "settings.section.iCloud",
        .purchases: "settings.section.purchases",
        .about: "settings.section.about"
    ]

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = ConstructionTheme.sawdust
        title = "Jobsite Settings"

        navigationItem.rightBarButtonItem = UIBarButtonItem(
            barButtonSystemItem: .done,
            target: self,
            action: #selector(closeTapped)
        )
        if let nav = navigationController {
            ConstructionTheme.applyReadableNavigationBar(to: nav)
        }

        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = DesignSpacing.md
        stack.translatesAutoresizingMaskIntoConstraints = false
        let scrollView = UIScrollView()
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(stack)
        view.addSubview(scrollView)

        // Section order: Sound → Hammer Side → Game Center → iCloud → Purchases → About
        for section in SettingsSectionID.displayOrder {
            switch section {
            case .soundAndHaptics:
                stack.addArrangedSubview(makeSectionHeader(.soundAndHaptics))
                let soundRow = makeToggleRow(
                    title: "Sound",
                    detail: "Wood-strike and job-complete knocks. Mixes with Music and podcasts.",
                    toggle: soundSwitch,
                    accessibilityID: "settings.sound"
                )
                soundSwitch.isOn = PlayerFeedbackPreferences.isSoundEnabled
                soundSwitch.addTarget(self, action: #selector(soundToggled(_:)), for: .valueChanged)
                stack.addArrangedSubview(soundRow)

                let hapticsRow = makeToggleRow(
                    title: "Haptics",
                    detail: "Light taps on hits, heavier buzz when a nail seats, success pulse on job complete.",
                    toggle: hapticsSwitch,
                    accessibilityID: "settings.haptics"
                )
                hapticsSwitch.isOn = PlayerFeedbackPreferences.isHapticsEnabled
                hapticsSwitch.addTarget(self, action: #selector(hapticsToggled(_:)), for: .valueChanged)
                stack.addArrangedSubview(hapticsRow)

            case .hammerSide:
                stack.addArrangedSubview(makeSectionHeader(.hammerSide))
                let hammerSideRow = makeHammerSideRow()
                stack.addArrangedSubview(hammerSideRow)
                stack.setCustomSpacing(DesignSpacing.lg, after: hammerSideRow)

            case .gameCenter:
                stack.addArrangedSubview(makeSectionHeader(.gameCenter))
                DesignChrome.stylePrimaryButton(gameCenterButton)
                gameCenterButton.titleLabel?.numberOfLines = 2
                gameCenterButton.titleLabel?.textAlignment = .center
                gameCenterButton.addTarget(self, action: #selector(gameCenterTapped), for: .touchUpInside)
                gameCenterButton.accessibilityIdentifier = "settings.gameCenter"
                stack.addArrangedSubview(gameCenterButton)
                stack.setCustomSpacing(DesignSpacing.xs, after: gameCenterButton)

                gameCenterDetailLabel.font = DesignTypography.subheadline()
                gameCenterDetailLabel.textColor = ConstructionTheme.inkSecondary
                gameCenterDetailLabel.numberOfLines = 0
                gameCenterDetailLabel.adjustsFontForContentSizeCategory = true
                stack.addArrangedSubview(gameCenterDetailLabel)
                stack.setCustomSpacing(DesignSpacing.lg, after: gameCenterDetailLabel)

            case .iCloud:
                stack.addArrangedSubview(makeSectionHeader(.iCloud))
                stack.addArrangedSubview(makeiCloudCard())
                stack.setCustomSpacing(DesignSpacing.lg, after: stack.arrangedSubviews.last!)

            case .purchases:
                stack.addArrangedSubview(makeSectionHeader(.purchases))
                let restore = makeAboutRowButton(
                    title: SettingsAboutCopy.restoreTitle,
                    style: .secondary,
                    action: #selector(restorePurchases)
                )
                restore.accessibilityIdentifier = "settings.restorePurchases"
                stack.addArrangedSubview(restore)

                let restoreNote = UILabel()
                restoreNote.text = SettingsAboutCopy.restoreNote
                restoreNote.font = DesignTypography.footnote()
                restoreNote.textColor = ConstructionTheme.inkSecondary
                restoreNote.numberOfLines = 0
                restoreNote.adjustsFontForContentSizeCategory = true
                restoreNote.accessibilityIdentifier = "settings.restoreNote"
                stack.addArrangedSubview(restoreNote)
                stack.setCustomSpacing(DesignSpacing.lg, after: restoreNote)

            case .about:
                stack.addArrangedSubview(makeSectionHeader(.about))
                let privacy = makeAboutRowButton(
                    title: SettingsAboutCopy.privacyTitle,
                    style: .blueprint,
                    action: #selector(openPrivacy)
                )
                privacy.accessibilityIdentifier = "settings.privacyPolicy"
                stack.addArrangedSubview(privacy)

                let support = makeAboutRowButton(
                    title: SettingsAboutCopy.supportTitle,
                    style: .outline,
                    action: #selector(openSupport)
                )
                support.accessibilityIdentifier = "settings.support"
                stack.addArrangedSubview(support)

                let version = UILabel()
                version.text = SettingsAboutCopy.versionLine()
                version.font = DesignTypography.footnote()
                version.textColor = ConstructionTheme.inkSecondary
                version.textAlignment = .center
                version.adjustsFontForContentSizeCategory = true
                version.accessibilityIdentifier = "settings.version"
                stack.addArrangedSubview(version)

                let credits = UILabel()
                credits.text = SettingsAboutCopy.creditsBody
                credits.font = DesignTypography.footnote()
                credits.textColor = ConstructionTheme.steel
                credits.textAlignment = .center
                credits.numberOfLines = 0
                credits.adjustsFontForContentSizeCategory = true
                credits.accessibilityIdentifier = "settings.credits"
                stack.addArrangedSubview(credits)
            }
        }

        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),

            stack.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor, constant: DesignSpacing.lg),
            stack.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor, constant: -DesignSpacing.lg),
            stack.leadingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.leadingAnchor, constant: DesignSpacing.lg),
            stack.trailingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.trailingAnchor, constant: -DesignSpacing.lg)
        ])

        refreshGameCenterUI()
        refreshiCloudUI()
        authObserver = NotificationCenter.default.addObserver(
            forName: .gameCenterAuthStatusDidChange,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.refreshGameCenterUI()
        }
    }

    private func makeSectionHeader(_ section: SettingsSectionID) -> UILabel {
        let label = UILabel()
        DesignChrome.styleSectionHeader(label, text: section.title)
        label.accessibilityIdentifier = Self.sectionAccessibilityIDs[section]
        return label
    }

    private enum AboutButtonStyle {
        case secondary
        case blueprint
        case outline
    }

    private func makeAboutRowButton(title: String, style: AboutButtonStyle, action: Selector) -> UIButton {
        let button = UIButton(type: .system)
        button.setTitle(title, for: .normal)
        button.titleLabel?.font = DesignTypography.bodySemibold()
        button.titleLabel?.adjustsFontForContentSizeCategory = true
        DesignChrome.applyContinuousCorners(button, radius: DesignRadius.button)
        button.heightAnchor.constraint(greaterThanOrEqualToConstant: 48).isActive = true
        button.addTarget(self, action: action, for: .touchUpInside)
        DesignMotion.attachPressAnimation(to: button)

        switch style {
        case .secondary:
            button.setTitleColor(ConstructionTheme.ink, for: .normal)
            button.backgroundColor = ConstructionTheme.hardHat
            DesignShadow.softButton(on: button.layer)
        case .blueprint:
            button.setTitleColor(.white, for: .normal)
            button.backgroundColor = ConstructionTheme.blueprint
            DesignShadow.softButton(on: button.layer)
        case .outline:
            button.setTitleColor(ConstructionTheme.ink, for: .normal)
            button.backgroundColor = ConstructionTheme.cardFill
            button.layer.borderWidth = DesignStroke.soft
            button.layer.borderColor = ConstructionTheme.steel.withAlphaComponent(0.35).cgColor
        }
        return button
    }

    private func makeiCloudCard() -> UIView {
        let iCloudCard = UIView()
        DesignChrome.styleCard(iCloudCard, radius: DesignRadius.card)
        iCloudCard.accessibilityIdentifier = "settings.iCloudCard"

        iCloudStatusLabel.font = ConstructionTheme.yardBodyFont()
        iCloudStatusLabel.textColor = ConstructionTheme.inkSecondary
        iCloudStatusLabel.numberOfLines = 0
        iCloudStatusLabel.adjustsFontForContentSizeCategory = true
        iCloudStatusLabel.translatesAutoresizingMaskIntoConstraints = false
        iCloudStatusLabel.accessibilityIdentifier = "settings.iCloudStatus"

        iCloudSyncButton.setTitle("Sync Now", for: .normal)
        iCloudSyncButton.titleLabel?.font = ConstructionTheme.yardBuyFont()
        iCloudSyncButton.titleLabel?.adjustsFontForContentSizeCategory = true
        iCloudSyncButton.setTitleColor(.white, for: .normal)
        iCloudSyncButton.backgroundColor = ConstructionTheme.blueprint
        DesignChrome.applyContinuousCorners(iCloudSyncButton, radius: DesignRadius.pill)
        iCloudSyncButton.translatesAutoresizingMaskIntoConstraints = false
        iCloudSyncButton.accessibilityIdentifier = "settings.iCloudSync"
        iCloudSyncButton.addTarget(self, action: #selector(iCloudSyncTapped), for: .touchUpInside)
        DesignMotion.attachPressAnimation(to: iCloudSyncButton)

        iCloudCard.addSubview(iCloudStatusLabel)
        iCloudCard.addSubview(iCloudSyncButton)
        NSLayoutConstraint.activate([
            iCloudStatusLabel.topAnchor.constraint(equalTo: iCloudCard.topAnchor, constant: 14),
            iCloudStatusLabel.leadingAnchor.constraint(equalTo: iCloudCard.leadingAnchor, constant: 14),
            iCloudStatusLabel.trailingAnchor.constraint(equalTo: iCloudCard.trailingAnchor, constant: -14),

            iCloudSyncButton.topAnchor.constraint(equalTo: iCloudStatusLabel.bottomAnchor, constant: 12),
            iCloudSyncButton.leadingAnchor.constraint(equalTo: iCloudCard.leadingAnchor, constant: 14),
            iCloudSyncButton.trailingAnchor.constraint(equalTo: iCloudCard.trailingAnchor, constant: -14),
            iCloudSyncButton.heightAnchor.constraint(equalToConstant: 44),
            iCloudSyncButton.bottomAnchor.constraint(equalTo: iCloudCard.bottomAnchor, constant: -14)
        ])
        return iCloudCard
    }

    private func makeToggleRow(
        title: String,
        detail: String,
        toggle: UISwitch,
        accessibilityID: String
    ) -> UIView {
        let card = UIView()
        DesignChrome.styleCard(card, radius: DesignRadius.card)

        let titleLabel = UILabel()
        titleLabel.text = title
        titleLabel.font = ConstructionTheme.yardTitleFont()
        titleLabel.textColor = ConstructionTheme.ink
        titleLabel.adjustsFontForContentSizeCategory = true
        titleLabel.translatesAutoresizingMaskIntoConstraints = false

        let detailLabel = UILabel()
        detailLabel.text = detail
        detailLabel.font = DesignTypography.footnote()
        detailLabel.textColor = ConstructionTheme.inkSecondary
        detailLabel.numberOfLines = 0
        detailLabel.adjustsFontForContentSizeCategory = true
        detailLabel.translatesAutoresizingMaskIntoConstraints = false

        toggle.onTintColor = ConstructionTheme.safetyOrange
        toggle.translatesAutoresizingMaskIntoConstraints = false
        toggle.accessibilityIdentifier = accessibilityID
        toggle.accessibilityLabel = title

        card.addSubview(titleLabel)
        card.addSubview(detailLabel)
        card.addSubview(toggle)

        NSLayoutConstraint.activate([
            titleLabel.topAnchor.constraint(equalTo: card.topAnchor, constant: 14),
            titleLabel.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 14),
            titleLabel.trailingAnchor.constraint(lessThanOrEqualTo: toggle.leadingAnchor, constant: -12),

            toggle.centerYAnchor.constraint(equalTo: titleLabel.centerYAnchor),
            toggle.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -14),

            detailLabel.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 6),
            detailLabel.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 14),
            detailLabel.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -14),
            detailLabel.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -14)
        ])

        return card
    }

    private func makeHammerSideRow() -> UIView {
        let card = UIView()
        DesignChrome.styleCard(card, radius: DesignRadius.card)
        card.accessibilityIdentifier = "settings.hammerSideCard"

        let titleLabel = UILabel()
        titleLabel.text = "Hammer Side"
        titleLabel.font = ConstructionTheme.yardTitleFont()
        titleLabel.textColor = ConstructionTheme.ink
        titleLabel.adjustsFontForContentSizeCategory = true
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.accessibilityTraits = .header

        let detailLabel = UILabel()
        detailLabel.text = "Right hand places the hammer on the right of the nail; Left hand mirrors it for left-handed play. Updates the jobsite immediately."
        detailLabel.font = DesignTypography.footnote()
        detailLabel.textColor = ConstructionTheme.inkSecondary
        detailLabel.numberOfLines = 0
        detailLabel.adjustsFontForContentSizeCategory = true
        detailLabel.translatesAutoresizingMaskIntoConstraints = false

        hammerSideControl.selectedSegmentIndex = HammerSide.allCases.firstIndex(
            of: PlayerFeedbackPreferences.hammerSide
        ) ?? 0
        hammerSideControl.selectedSegmentTintColor = ConstructionTheme.safetyOrange
        hammerSideControl.setTitleTextAttributes(
            [.foregroundColor: UIColor.white, .font: DesignTypography.roundedFixed(size: 15, weight: .semibold)],
            for: .selected
        )
        hammerSideControl.setTitleTextAttributes(
            [.foregroundColor: ConstructionTheme.ink, .font: DesignTypography.roundedFixed(size: 15, weight: .medium)],
            for: .normal
        )
        hammerSideControl.backgroundColor = ConstructionTheme.sawdust
        hammerSideControl.translatesAutoresizingMaskIntoConstraints = false
        hammerSideControl.accessibilityIdentifier = "settings.hammerSide"
        hammerSideControl.accessibilityLabel = "Hammer Side"
        hammerSideControl.accessibilityHint = "Choose Right-Handed or Left-Handed hammer placement"
        hammerSideControl.addTarget(self, action: #selector(hammerSideChanged(_:)), for: .valueChanged)

        card.addSubview(titleLabel)
        card.addSubview(detailLabel)
        card.addSubview(hammerSideControl)

        NSLayoutConstraint.activate([
            titleLabel.topAnchor.constraint(equalTo: card.topAnchor, constant: 14),
            titleLabel.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 14),
            titleLabel.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -14),

            detailLabel.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 6),
            detailLabel.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 14),
            detailLabel.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -14),

            hammerSideControl.topAnchor.constraint(equalTo: detailLabel.bottomAnchor, constant: 12),
            hammerSideControl.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 14),
            hammerSideControl.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -14),
            hammerSideControl.heightAnchor.constraint(equalToConstant: 36),
            hammerSideControl.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -14)
        ])

        return card
    }

    @objc private func soundToggled(_ sender: UISwitch) {
        PlayerFeedbackPreferences.isSoundEnabled = sender.isOn
    }

    @objc private func hapticsToggled(_ sender: UISwitch) {
        PlayerFeedbackPreferences.isHapticsEnabled = sender.isOn
    }

    @objc private func hammerSideChanged(_ sender: UISegmentedControl) {
        let sides = HammerSide.allCases
        guard sender.selectedSegmentIndex >= 0, sender.selectedSegmentIndex < sides.count else { return }
        PlayerFeedbackPreferences.hammerSide = sides[sender.selectedSegmentIndex]
    }

    deinit {
        if let authObserver {
            NotificationCenter.default.removeObserver(authObserver)
        }
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        gameCenter.refreshStatus()
        refreshGameCenterUI()
        refreshiCloudUI()
    }

    private func refreshGameCenterUI() {
        let status = gameCenter.status
        gameCenterButton.setTitle(status.settingsActionTitle, for: .normal)
        gameCenterDetailLabel.text = status.settingsStatusDetail
    }

    private func refreshiCloudUI() {
        let status = GamePersistence.iCloudSyncStatus()
        iCloudStatusLabel.text = "\(status.title)\n\(status.detail)"
        iCloudStatusLabel.textColor = ConstructionTheme.inkSecondary
        let canSync: Bool
        switch status {
        case .synced: canSync = true
        case .localOnly, .unavailable: canSync = false
        }
        iCloudSyncButton.isEnabled = canSync
        if canSync {
            iCloudSyncButton.backgroundColor = ConstructionTheme.blueprint
            iCloudSyncButton.setTitleColor(.white, for: .normal)
            iCloudSyncButton.layer.borderWidth = 0
            iCloudSyncButton.alpha = 1
        } else {
            iCloudSyncButton.backgroundColor = ConstructionTheme.sawdust
            iCloudSyncButton.setTitleColor(ConstructionTheme.inkSecondary, for: .normal)
            iCloudSyncButton.layer.borderWidth = 1
            iCloudSyncButton.layer.borderColor = ConstructionTheme.steel.withAlphaComponent(0.4).cgColor
            iCloudSyncButton.alpha = 1
        }
    }

    @objc private func iCloudSyncTapped() {
        onSyncRequested?()
        refreshiCloudUI()
        let alert = UIAlertController(
            title: "iCloud Sync",
            message: "Save sync requested. Progress merges safely so higher lifetime nails and purchased Builder Bucks are never lost.",
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        present(alert, animated: true)
    }

    @objc private func gameCenterTapped() {
        gameCenter.signIn(from: self)
    }

    @objc private func openPrivacy() {
        let privacy = PrivacyPolicyViewController()
        navigationController?.pushViewController(privacy, animated: true)
    }

    @objc private func openSupport() {
        UIApplication.shared.open(SettingsAboutCopy.supportURL)
    }

    @objc private func restorePurchases() {
        guard let storeManager else { return }
        Task {
            await storeManager.restorePurchases()
            await MainActor.run {
                let alert = UIAlertController(
                    title: "Restore Complete",
                    message: ShopRowCopy.restoreCompleteMessage(),
                    preferredStyle: .alert
                )
                alert.addAction(UIAlertAction(title: "OK", style: .default))
                self.present(alert, animated: true)
            }
        }
    }

    @objc private func closeTapped() {
        let host = navigationController?.presentingViewController as? GameViewController
        dismiss(animated: true) {
            host?.restoreJobsiteChrome()
        }
    }
}
