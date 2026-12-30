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

    struct Section {
        let title: String
        let body: String
    }

    /// Splits the policy text into its heading blocks for display.
    static var privacySections: [Section] {
        let blocks = privacyPolicy.components(separatedBy: "\n\n")
        // The first three blocks are the document title, date, and introduction.
        let intro = Section(title: blocks[0], body: blocks[1...2].joined(separator: "\n\n"))
        return [intro] + blocks.dropFirst(3).map { block in
            let parts = block.split(separator: "\n", maxSplits: 1).map(String.init)
            return Section(title: parts[0], body: parts.count > 1 ? parts[1] : "")
        }
    }
}

/// Scrolling column shared by the tab screens and Settings, width-capped on iPad.
func installPageColumn(in view: UIView, spacing: CGFloat) -> UIStackView {
    view.backgroundColor = DesignArt.paperBackground
    let scrollView = UIScrollView()
    scrollView.alwaysBounceVertical = true
    scrollView.translatesAutoresizingMaskIntoConstraints = false
    let stack = UIStackView()
    stack.axis = .vertical
    stack.spacing = spacing
    stack.translatesAutoresizingMaskIntoConstraints = false
    scrollView.addSubview(stack)
    view.addSubview(scrollView)

    let fill = stack.widthAnchor.constraint(equalTo: scrollView.frameLayoutGuide.widthAnchor, constant: -2 * DesignSpacing.md)
    fill.priority = .init(999)
    NSLayoutConstraint.activate([
        scrollView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
        scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
        scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
        stack.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor, constant: DesignSpacing.md),
        stack.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor, constant: -DesignSpacing.xl),
        stack.centerXAnchor.constraint(equalTo: scrollView.frameLayoutGuide.centerXAnchor),
        stack.widthAnchor.constraint(lessThanOrEqualToConstant: 620),
        fill
    ])
    return stack
}

class SettingsInfoViewController: UIViewController {
    private let pageTitle: String
    private let art: CelebrationArtKind
    private let sections: [AppLegal.Section]

    init(title: String, art: CelebrationArtKind, sections: [AppLegal.Section]) {
        self.pageTitle = title
        self.art = art
        self.sections = sections
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = pageTitle
        navigationItem.rightBarButtonItem = UIBarButtonItem(barButtonSystemItem: .done, target: self, action: #selector(closeTapped))
        if let nav = navigationController {
            DesignChrome.applyReadableNavigationBar(to: nav)
        }
        let stack = installPageColumn(in: view, spacing: DesignSpacing.sm)
        let artRow = UIStackView(arrangedSubviews: [DesignArt.imageView(art, height: 84)])
        artRow.axis = .vertical
        artRow.alignment = .center
        stack.addArrangedSubview(artRow)

        for section in sections {
            let heading = DesignChrome.makeLabel(section.title, font: DesignTypography.headline())
            heading.accessibilityTraits = .header
            let body = DesignChrome.makeLabel(section.body, font: DesignTypography.subheadline(), color: DesignPalette.walnutSoft)
            let content = UIStackView(arrangedSubviews: [heading, body])
            content.axis = .vertical
            content.spacing = DesignSpacing.xxs
            content.isLayoutMarginsRelativeArrangement = true
            content.directionalLayoutMargins = NSDirectionalEdgeInsets(top: 14, leading: 16, bottom: 14, trailing: 16)
            DesignChrome.styleCard(content)
            stack.addArrangedSubview(content)
        }
    }

    @objc private func closeTapped() {
        let host = navigationController?.presentingViewController as? GameViewController
        dismiss(animated: true) {
            host?.restoreJobsiteChrome()
        }
    }
}

final class PrivacyPolicyViewController: SettingsInfoViewController {
    init() {
        super.init(title: SettingsAboutCopy.privacyTitle, art: .subtle, sections: AppLegal.privacySections)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
}

/// One row in a grouped Settings card.
final class SettingsRow: UIControl {
    enum Accessory {
        case none, chevron, control(UIView), value(String)
    }

    let titleLabel = DesignChrome.makeLabel(font: DesignTypography.bodySemibold())
    let detailLabel = DesignChrome.makeLabel(font: DesignTypography.footnote(), color: DesignPalette.walnutSoft)
    private let spinner = UIActivityIndicatorView(style: .medium)
    private let isAction: Bool
    private var actionTitleColor = DesignPalette.walnut

    init(icon: DesignDoodle, title: String, detail: String? = nil, accessory: Accessory, action: (() -> Void)? = nil) {
        isAction = action != nil
        super.init(frame: .zero)
        titleLabel.text = title
        setDetail(detail)

        let text = UIStackView(arrangedSubviews: [titleLabel, detailLabel])
        text.axis = .vertical
        text.spacing = 2
        let row = UIStackView(arrangedSubviews: [DesignArt.imageView(icon, size: 30), text])
        row.alignment = .center
        row.spacing = DesignSpacing.sm
        row.isLayoutMarginsRelativeArrangement = true
        row.directionalLayoutMargins = NSDirectionalEdgeInsets(top: 12, leading: 14, bottom: 12, trailing: 14)
        row.translatesAutoresizingMaskIntoConstraints = false
        addSubview(row)

        switch accessory {
        case .none:
            if action != nil {
                actionTitleColor = DesignPalette.orangeInk
                spinner.hidesWhenStopped = true
                spinner.color = DesignPalette.walnutSoft
                row.addArrangedSubview(spinner)
            }
        case .chevron:
            let chevron = UIImageView(image: UIImage(systemName: "chevron.right", withConfiguration: UIImage.SymbolConfiguration(pointSize: 14, weight: .bold)))
            chevron.tintColor = DesignPalette.walnutMuted
            chevron.setContentHuggingPriority(.required, for: .horizontal)
            chevron.setContentCompressionResistancePriority(.required, for: .horizontal)
            row.addArrangedSubview(chevron)
        case .control(let control):
            control.setContentHuggingPriority(.required, for: .horizontal)
            control.setContentCompressionResistancePriority(.required, for: .horizontal)
            text.accessibilityElementsHidden = true
            row.addArrangedSubview(control)
        case .value(let value):
            let label = DesignChrome.makeLabel(value, font: DesignTypography.body(), color: DesignPalette.walnutSoft, alignment: .right)
            label.setContentHuggingPriority(.required, for: .horizontal)
            label.setContentCompressionResistancePriority(.required, for: .horizontal)
            row.addArrangedSubview(label)
            isAccessibilityElement = true
            accessibilityLabel = title
            accessibilityValue = value
        }

        if let action {
            row.isUserInteractionEnabled = false
            isAccessibilityElement = true
            accessibilityTraits = .button
            addAction(UIAction { _ in action() }, for: .touchUpInside)
        }
        titleLabel.textColor = actionTitleColor
        refreshAccessibility()

        NSLayoutConstraint.activate([
            heightAnchor.constraint(greaterThanOrEqualToConstant: 54),
            row.topAnchor.constraint(equalTo: topAnchor),
            row.bottomAnchor.constraint(equalTo: bottomAnchor),
            row.leadingAnchor.constraint(equalTo: leadingAnchor),
            row.trailingAnchor.constraint(equalTo: trailingAnchor)
        ])
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func setTitle(_ title: String) {
        titleLabel.text = title
        refreshAccessibility()
    }

    func setDetail(_ detail: String?) {
        detailLabel.text = detail
        detailLabel.isHidden = (detail ?? "").isEmpty
        refreshAccessibility()
    }

    func setBusy(_ busy: Bool) {
        isUserInteractionEnabled = !busy
        busy ? spinner.startAnimating() : spinner.stopAnimating()
    }

    private func refreshAccessibility() {
        guard isAction else { return }
        accessibilityLabel = titleLabel.text
        accessibilityValue = detailLabel.text
    }

    override var isHighlighted: Bool {
        didSet { backgroundColor = isHighlighted && isAction ? DesignPalette.parchment : .clear }
    }

    override var isEnabled: Bool {
        didSet {
            titleLabel.textColor = isEnabled ? actionTitleColor : DesignPalette.walnutMuted
            subviews.first?.alpha = isEnabled ? 1 : 0.6
        }
    }

    override func accessibilityActivate() -> Bool {
        guard isAction, isEnabled else { return false }
        sendActions(for: .touchUpInside)
        return true
    }
}

final class SettingsViewController: UIViewController {
    var storeManager: StoreManager?
    var gameCenter: GameCenterManager = .shared
    var onSyncRequested: (() -> Void)?
    /// Settings and About share this screen and show different sections.
    var sections = SettingsSectionID.displayOrder
    var screenTitle = "Jobsite Settings"

    private lazy var gameCenterRow = SettingsRow(icon: .controller, title: "", accessory: .chevron) { [weak self] in
        guard let self else { return }
        self.gameCenter.signIn(from: self)
    }
    private let iCloudStatusRow = SettingsRow(icon: .cloud, title: "", accessory: .none)
    private lazy var iCloudSyncRow = SettingsRow(icon: .clock, title: "Sync Now", accessory: .none) { [weak self] in
        self?.iCloudSyncTapped()
    }
    private lazy var restoreRow = SettingsRow(icon: .restore, title: SettingsAboutCopy.restoreTitle, accessory: .none) { [weak self] in
        self?.restorePurchases()
    }
    private let soundSwitch = UISwitch()
    private let hapticsSwitch = UISwitch()
    private let hammerSideControl = UISegmentedControl(items: HammerSide.allCases.map(\.displayName))
    private var authObserver: NSObjectProtocol?

    /// Section groups in the order they were laid out.
    private(set) var renderedSections: [SettingsSectionID] = []

    override func viewDidLoad() {
        super.viewDidLoad()
        title = screenTitle
        navigationItem.rightBarButtonItem = UIBarButtonItem(barButtonSystemItem: .done, target: self, action: #selector(closeTapped))
        if let nav = navigationController {
            DesignChrome.applyReadableNavigationBar(to: nav)
        }

        let stack = installPageColumn(in: view, spacing: DesignSpacing.lg)
        renderedSections = sections
        for section in renderedSections {
            stack.addArrangedSubview(makeSection(section))
        }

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

    // MARK: Sections

    private func makeSection(_ section: SettingsSectionID) -> UIView {
        var rows: [UIView] = []
        var footer: String?
        switch section {
        case .soundAndHaptics:
            rows = [
                makeToggleRow(icon: .sound, title: "Sound", detail: "Wood strikes and knocks. Mixes with your music.", toggle: soundSwitch, id: "settings.sound", isOn: PlayerFeedbackPreferences.isSoundEnabled, action: #selector(soundToggled(_:))),
                makeToggleRow(icon: .haptics, title: "Haptics", detail: "Gentle taps on hits and finished jobs.", toggle: hapticsSwitch, id: "settings.haptics", isOn: PlayerFeedbackPreferences.isHapticsEnabled, action: #selector(hapticsToggled(_:)))
            ]
        case .hammerSide:
            rows = [makeHammerSideRow()]
            footer = "Choose which side of the nail your hammer sits on."
        case .gameCenter:
            gameCenterRow.accessibilityIdentifier = "settings.gameCenter"
            rows = [gameCenterRow]
        case .iCloud:
            iCloudStatusRow.isAccessibilityElement = false
            iCloudStatusRow.titleLabel.accessibilityIdentifier = "settings.iCloudStatus"
            iCloudSyncRow.accessibilityIdentifier = "settings.iCloudSync"
            rows = [iCloudStatusRow, iCloudSyncRow]
        case .purchases:
            restoreRow.accessibilityIdentifier = "settings.restorePurchases"
            rows = [restoreRow]
            footer = SettingsAboutCopy.restoreNote
        case .about:
            let privacy = SettingsRow(icon: .shield, title: SettingsAboutCopy.privacyTitle, accessory: .chevron) { [weak self] in
                self?.navigationController?.pushViewController(PrivacyPolicyViewController(), animated: true)
            }
            privacy.accessibilityIdentifier = "settings.privacyPolicy"
            let support = SettingsRow(icon: .help, title: SettingsAboutCopy.supportTitle, accessory: .chevron) { [weak self] in
                self?.pushInfo(SettingsAboutCopy.supportTitle, art: .yardPurchase(.helper(id: "apprentice")), sections: SettingsAboutCopy.supportSections)
            }
            support.accessibilityIdentifier = "settings.support"
            let credits = SettingsRow(icon: .heart, title: SettingsAboutCopy.creditsTitle, accessory: .chevron) { [weak self] in
                self?.pushInfo(SettingsAboutCopy.creditsTitle, art: .workshop, sections: SettingsAboutCopy.creditsSections)
            }
            credits.accessibilityIdentifier = "settings.credits"
            let version = SettingsRow(icon: .info, title: SettingsAboutCopy.versionTitle, accessory: .value(SettingsAboutCopy.versionValue()))
            version.accessibilityIdentifier = "settings.version"
            let news = SettingsRow(icon: .star, title: VersionHistory.title, accessory: .chevron) { [weak self] in
                self?.navigationController?.pushViewController(VersionHistory.makeScreen(), animated: true)
            }
            rows = [privacy, support, credits, news, version]
        }

        let header = UILabel()
        DesignChrome.styleSectionHeader(header, text: section.title)
        header.accessibilityIdentifier = section.accessibilityID

        let group = UIStackView()
        group.axis = .vertical
        DesignChrome.styleCard(group)
        group.clipsToBounds = true
        if section == .iCloud { group.accessibilityIdentifier = "settings.iCloudCard" }
        for (index, row) in rows.enumerated() {
            if index > 0 { group.addArrangedSubview(makeSeparator()) }
            group.addArrangedSubview(row)
        }

        let container = UIStackView(arrangedSubviews: [inset(header), group])
        container.axis = .vertical
        container.spacing = DesignSpacing.xs
        if let footer {
            let note = DesignChrome.makeLabel(footer, font: DesignTypography.footnote(), color: DesignPalette.walnutSoft)
            container.addArrangedSubview(inset(note))
        }
        return container
    }

    private func inset(_ view: UIView) -> UIView {
        let wrapper = UIStackView(arrangedSubviews: [view])
        wrapper.isLayoutMarginsRelativeArrangement = true
        wrapper.directionalLayoutMargins = NSDirectionalEdgeInsets(top: 0, leading: DesignSpacing.sm, bottom: 0, trailing: DesignSpacing.sm)
        return wrapper
    }

    private func makeSeparator() -> UIView {
        let wrapper = UIView()
        let line = UIView()
        line.backgroundColor = DesignPalette.border
        line.translatesAutoresizingMaskIntoConstraints = false
        wrapper.addSubview(line)
        NSLayoutConstraint.activate([
            wrapper.heightAnchor.constraint(equalToConstant: DesignStroke.hairline),
            line.topAnchor.constraint(equalTo: wrapper.topAnchor),
            line.bottomAnchor.constraint(equalTo: wrapper.bottomAnchor),
            line.leadingAnchor.constraint(equalTo: wrapper.leadingAnchor, constant: 56),
            line.trailingAnchor.constraint(equalTo: wrapper.trailingAnchor)
        ])
        return wrapper
    }

    private func makeToggleRow(icon: DesignDoodle, title: String, detail: String, toggle: UISwitch, id: String, isOn: Bool, action: Selector) -> UIView {
        toggle.onTintColor = DesignPalette.sage
        toggle.isOn = isOn
        toggle.accessibilityIdentifier = id
        toggle.accessibilityLabel = title
        toggle.accessibilityHint = detail
        toggle.addTarget(self, action: action, for: .valueChanged)
        return SettingsRow(icon: icon, title: title, detail: detail, accessory: .control(toggle))
    }

    private func makeHammerSideRow() -> UIView {
        hammerSideControl.selectedSegmentIndex = HammerSide.allCases.firstIndex(of: PlayerFeedbackPreferences.hammerSide) ?? 0
        DesignChrome.styleSegmentedControl(hammerSideControl, fontSize: 15)
        hammerSideControl.accessibilityIdentifier = "settings.hammerSide"
        hammerSideControl.accessibilityLabel = "Hammer Side"
        hammerSideControl.accessibilityHint = "Choose Right-Handed or Left-Handed hammer placement"
        hammerSideControl.addTarget(self, action: #selector(hammerSideChanged(_:)), for: .valueChanged)
        hammerSideControl.heightAnchor.constraint(greaterThanOrEqualToConstant: 40).isActive = true

        let row = UIStackView(arrangedSubviews: [DesignArt.imageView(.hammer, size: 30), hammerSideControl])
        row.alignment = .center
        row.spacing = DesignSpacing.sm
        row.isLayoutMarginsRelativeArrangement = true
        row.directionalLayoutMargins = NSDirectionalEdgeInsets(top: 12, leading: 14, bottom: 12, trailing: 14)
        row.accessibilityIdentifier = "settings.hammerSideCard"
        return row
    }

    // MARK: State

    private func refreshGameCenterUI() {
        let status = gameCenter.status
        gameCenterRow.setTitle(status.settingsActionTitle)
        gameCenterRow.setDetail(status.settingsStatusDetail)
    }

    private func refreshiCloudUI() {
        let status = GamePersistence.iCloudSyncStatus()
        iCloudStatusRow.setTitle(status.title)
        iCloudStatusRow.setDetail(status.detail)
        switch status {
        case .synced: iCloudSyncRow.isEnabled = true
        case .localOnly, .unavailable: iCloudSyncRow.isEnabled = false
        }
    }

    // MARK: Actions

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

    private func iCloudSyncTapped() {
        onSyncRequested?()
        refreshiCloudUI()
        showAlert(title: "iCloud Sync", message: "Save sync requested. Progress merges safely so higher lifetime nails and purchased Builder Bucks are never lost.")
    }

    private func pushInfo(_ title: String, art: CelebrationArtKind, sections: [(title: String, body: String)]) {
        let page = SettingsInfoViewController(title: title, art: art, sections: sections.map { AppLegal.Section(title: $0.title, body: $0.body) })
        navigationController?.pushViewController(page, animated: true)
    }

    private func restorePurchases() {
        guard let storeManager else { return }
        restoreRow.setBusy(true)
        var failure: String?
        let observer = NotificationCenter.default.addObserver(forName: .purchasesUpdated, object: nil, queue: nil) { note in
            if let error = note.userInfo?["restoreError"] as? String { failure = error }
        }
        Task { @MainActor in
            await storeManager.restorePurchases()
            NotificationCenter.default.removeObserver(observer)
            self.restoreRow.setBusy(false)
            if let failure {
                self.showAlert(title: "Couldn't Restore Purchases", message: failure)
            } else {
                self.showAlert(title: "Restore Complete", message: ShopRowCopy.restoreCompleteMessage())
            }
        }
    }

    private func showAlert(title: String, message: String) {
        let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        present(alert, animated: true)
    }

    @objc private func closeTapped() {
        let host = navigationController?.presentingViewController as? GameViewController
        dismiss(animated: true) {
            host?.restoreJobsiteChrome()
        }
    }
}
