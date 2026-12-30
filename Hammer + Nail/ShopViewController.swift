//
//  ShopViewController.swift
//  Hammer + Nail
//

import UIKit
import StoreKit

/// `UILabel` ignores trailing spaces when centering, so the price pill needs real insets.
final class PillLabel: UILabel {
    private let insets = UIEdgeInsets(top: 6, left: 12, bottom: 6, right: 12)

    override func drawText(in rect: CGRect) {
        super.drawText(in: rect.inset(by: insets))
    }

    override var intrinsicContentSize: CGSize {
        let size = super.intrinsicContentSize
        return CGSize(width: size.width + insets.left + insets.right,
                      height: size.height + insets.top + insets.bottom)
    }
}

/// High-contrast shop row — wood-framed card, product artwork, Dynamic Type.
final class ProductCell: UITableViewCell {
    static let identifier = "ProductCell"

    let iconView = UIImageView()
    let nameLabel = UILabel()
    let descriptionLabel = UILabel()
    let priceLabel = PillLabel()
    let buyButton = UIButton(type: .system)
    var purchaseAction: (() -> Void)?

    private let cardView = UIView()
    private let textStack = UIStackView()
    private let actionStack = UIStackView()
    private let contentStack = UIStackView()
    private let mainStack = UIStackView()
    private var controlStyle: ShopRowCopy.PurchaseControlStyle = .buy
    private var isFeatured = false
    private var iconSizeConstraint: NSLayoutConstraint?
    private var iconHeightConstraint: NSLayoutConstraint?

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        setupCellUI()
        buyButton.addTarget(self, action: #selector(buyButtonTapped), for: .touchUpInside)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        purchaseAction = nil
        controlStyle = .buy
        isFeatured = false
        iconView.image = nil
        nameLabel.textColor = ConstructionTheme.ink
        descriptionLabel.textColor = ConstructionTheme.inkSecondary
        priceLabel.textColor = ConstructionTheme.ink
        priceLabel.isHidden = false
        priceLabel.alpha = 1
        applyCardChrome(featured: false)
        refreshFonts()
    }

    private func setupCellUI() {
        selectionStyle = .none
        backgroundColor = .clear
        contentView.backgroundColor = .clear
        contentView.layoutMargins = UIEdgeInsets(top: 6, left: 4, bottom: 6, right: 4)

        cardView.translatesAutoresizingMaskIntoConstraints = false
        DesignChrome.styleCard(cardView)
        DesignShadow.softPill(on: cardView.layer)
        contentView.addSubview(cardView)

        iconView.translatesAutoresizingMaskIntoConstraints = false
        iconView.contentMode = .scaleAspectFit
        iconView.clipsToBounds = true
        iconView.layer.cornerRadius = DesignRadius.card
        iconView.layer.cornerCurve = .continuous
        iconView.accessibilityIgnoresInvertColors = true
        iconView.setContentHuggingPriority(.required, for: .horizontal)
        iconView.setContentCompressionResistancePriority(.required, for: .horizontal)

        nameLabel.textColor = ConstructionTheme.ink
        nameLabel.numberOfLines = 0
        nameLabel.adjustsFontForContentSizeCategory = true
        nameLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        descriptionLabel.textColor = ConstructionTheme.inkSecondary
        descriptionLabel.numberOfLines = 0
        descriptionLabel.adjustsFontForContentSizeCategory = true
        descriptionLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        priceLabel.textColor = ConstructionTheme.ink
        priceLabel.textAlignment = .center
        priceLabel.adjustsFontForContentSizeCategory = true
        priceLabel.setContentHuggingPriority(.required, for: .horizontal)
        priceLabel.setContentCompressionResistancePriority(.required, for: .horizontal)
        priceLabel.backgroundColor = DesignPalette.parchment
        priceLabel.layer.cornerRadius = DesignRadius.button
        priceLabel.layer.cornerCurve = .continuous
        priceLabel.clipsToBounds = true

        buyButton.setContentHuggingPriority(.required, for: .horizontal)
        buyButton.setContentCompressionResistancePriority(.required, for: .horizontal)
        applyControlStyle(.buy)

        textStack.axis = .vertical
        textStack.spacing = 4
        textStack.alignment = .fill
        textStack.addArrangedSubview(nameLabel)
        textStack.addArrangedSubview(descriptionLabel)

        contentStack.axis = .horizontal
        contentStack.alignment = .top
        contentStack.spacing = 14
        contentStack.addArrangedSubview(iconView)
        contentStack.addArrangedSubview(textStack)

        actionStack.axis = .horizontal
        actionStack.alignment = .center
        actionStack.spacing = 12
        actionStack.distribution = .fill
        actionStack.addArrangedSubview(priceLabel)
        actionStack.addArrangedSubview(UIView()) // spacer
        actionStack.addArrangedSubview(buyButton)

        mainStack.axis = .vertical
        mainStack.spacing = 12
        mainStack.alignment = .fill
        mainStack.addArrangedSubview(contentStack)
        mainStack.addArrangedSubview(actionStack)
        mainStack.translatesAutoresizingMaskIntoConstraints = false
        cardView.addSubview(mainStack)

        let iconSide: CGFloat = 72
        iconSizeConstraint = iconView.widthAnchor.constraint(equalToConstant: iconSide)
        iconHeightConstraint = iconView.heightAnchor.constraint(equalToConstant: iconSide)

        NSLayoutConstraint.activate([
            cardView.topAnchor.constraint(equalTo: contentView.layoutMarginsGuide.topAnchor),
            cardView.bottomAnchor.constraint(equalTo: contentView.layoutMarginsGuide.bottomAnchor),
            cardView.leadingAnchor.constraint(equalTo: contentView.layoutMarginsGuide.leadingAnchor),
            cardView.trailingAnchor.constraint(equalTo: contentView.layoutMarginsGuide.trailingAnchor),

            mainStack.topAnchor.constraint(equalTo: cardView.topAnchor, constant: 14),
            mainStack.bottomAnchor.constraint(equalTo: cardView.bottomAnchor, constant: -14),
            mainStack.leadingAnchor.constraint(equalTo: cardView.leadingAnchor, constant: 14),
            mainStack.trailingAnchor.constraint(equalTo: cardView.trailingAnchor, constant: -14),

            iconSizeConstraint!,
            iconHeightConstraint!,
            buyButton.widthAnchor.constraint(greaterThanOrEqualToConstant: 88),
            priceLabel.heightAnchor.constraint(greaterThanOrEqualToConstant: 36)
        ])

        refreshFonts()
    }

    func refreshFonts() {
        nameLabel.font = ConstructionTheme.yardTitleFont()
        descriptionLabel.font = ConstructionTheme.yardBodyFont()
        priceLabel.font = ConstructionTheme.shopPriceFont()
        applyControlStyle(controlStyle)
        // Scale icon a bit with Dynamic Type without blowing the row.
        let category = traitCollection.preferredContentSizeCategory
        let side: CGFloat
        if category >= .accessibilityMedium {
            side = 88
        } else if category >= .extraExtraLarge {
            side = 80
        } else {
            side = 72
        }
        iconSizeConstraint?.constant = side
        iconHeightConstraint?.constant = side
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if traitCollection.preferredContentSizeCategory != previousTraitCollection?.preferredContentSizeCategory {
            refreshFonts()
        }
        // Border colors backed by cgColor need a refresh when appearance changes.
        applyCardChrome(featured: isFeatured)
    }

    @objc private func buyButtonTapped() {
        purchaseAction?()
    }

    func configure(
        product: Product,
        isPurchased: Bool,
        isConsumable: Bool,
        featured: Bool,
        purchaseHandler: @escaping () -> Void
    ) {
        isFeatured = featured
        nameLabel.text = product.displayName
        // Prefer in-app numeric copy over vague StoreKit / App Store Connect descriptions.
        descriptionLabel.text = ShopProductCopy.shopDescription(
            forProductID: product.id,
            storeKitFallback: product.description
        )
        priceLabel.text = product.displayPrice
        priceLabel.accessibilityLabel = "Price \(product.displayPrice)"
        purchaseAction = purchaseHandler

        iconView.image = Self.artwork(forProductID: product.id)
        iconView.accessibilityLabel = "\(product.displayName) icon"
        iconView.isAccessibilityElement = true

        applyCardChrome(featured: featured)

        let style = ShopRowCopy.purchaseControlStyle(
            isPurchased: isPurchased,
            isConsumable: isConsumable,
            processing: false
        )
        applyControlStyle(style)
        refreshFonts()
    }

    func showProcessing() {
        applyControlStyle(.processing)
    }

    /// Illustrated art for tools and crates. Color packs keep their painted swatch.
    static func artwork(forProductID id: String) -> UIImage {
        let side: CGFloat = 88
        switch ShopProductArtwork.kind(forProductID: id) {
        case .proHammer:
            return DesignArt.tile(.foremanRush, size: side, wash: DesignPalette.honeyWash)
        case .crate(let tier):
            return UIGraphicsImageRenderer(size: CGSize(width: side, height: side)).image { _ in
                DesignArt.tile(.supplyCrate, size: side, wash: DesignPalette.orangeWash).draw(at: .zero)
                let coin = DesignArt.icon(.coin, size: 20)
                for index in 0...min(max(tier, 0), 3) {
                    coin.draw(at: CGPoint(x: side - 24 - CGFloat(index) * 13, y: side - 24))
                }
            }
        case .colorPack, .unknown:
            return ShopProductArtwork.image(forProductID: id, pointSize: side)
        }
    }

    private func applyCardChrome(featured: Bool) {
        if featured {
            DesignChrome.styleCard(cardView, fill: DesignPalette.hex(0xFFF3D6), borderColor: DesignPalette.honeyShade, borderWidth: DesignStroke.bold)
        } else {
            DesignChrome.styleCard(cardView)
        }
    }

    private func applyControlStyle(_ style: ShopRowCopy.PurchaseControlStyle) {
        controlStyle = style

        let title = ShopRowCopy.buyButtonTitle(
            isPurchased: style == .owned,
            isConsumable: false,
            processing: style == .processing
        )

        DesignChrome.styleButton(buyButton, style == .owned ? .pillSuccess : .pill, title: title)
        // Keep `isEnabled == true` for Owned so UIButton.Configuration does not grey-wash
        // the high-contrast badge; block taps with userInteractionEnabled instead.
        buyButton.isEnabled = true
        buyButton.isUserInteractionEnabled = style == .buy
        buyButton.alpha = style == .processing ? 0.55 : 1.0
        buyButton.accessibilityTraits = style == .owned ? [.staticText] : [.button]
        buyButton.accessibilityLabel = {
            switch style {
            case .buy: return "Buy \(nameLabel.text ?? "item")"
            case .owned: return "Owned"
            case .processing: return "Purchase in progress"
            }
        }()

        // Hide price when owned so the high-contrast ✓ Owned badge is the glanceable status.
        let showPrice = ShopRowCopy.showsPrice(for: style)
        priceLabel.isHidden = !showPrice
        priceLabel.alpha = showPrice ? 1 : 0
        priceLabel.textColor = ConstructionTheme.ink
        priceLabel.backgroundColor = DesignPalette.parchment
    }
}

final class ShopViewController: UIViewController, UITableViewDataSource, UITableViewDelegate {

    var storeManager: StoreManager!
    /// When true, close is owned by `ShopHubViewController`.
    var embedsInShopHub = false

    private enum Section: Int, CaseIterable {
        case pro
        case crates
        case colors

        static func at(_ index: Int) -> Section? {
            Section(rawValue: index)
        }
    }

    private var proProducts: [Product] = []
    private var crateProducts: [Product] = []
    private var colorProducts: [Product] = []
    private var purchasedIDs: Set<String> = []

    private let tableView = UITableView(frame: .zero, style: .grouped)
    private let activityIndicator = UIActivityIndicatorView(style: .large)
    private let statusTitleLabel = UILabel()
    private let statusMessageLabel = UILabel()
    private let retryButton = UIButton(type: .system)
    private let emptyStateStack = UIStackView()
    private var purchaseInProgressID: String?
    private var didRequestLoadOnAppear = false

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = DesignArt.paperBackground

        guard storeManager != nil else {
            fatalError("StoreManager instance was not provided to ShopViewController.")
        }

        setupNavigationBar()
        setupTableView()
        setupEmptyState()
        setupActivityIndicator()

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handlePurchasesUpdated(_:)),
            name: .purchasesUpdated,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleConsumableCredited(_:)),
            name: .consumableCredited,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleCatalogStateChanged(_:)),
            name: .shopCatalogLoadStateDidChange,
            object: nil
        )

        applyCatalogState(storeManager.catalogLoadState)
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        // Always refresh when opening if we have nothing yet (TestFlight / cold launch).
        guard !didRequestLoadOnAppear else { return }
        didRequestLoadOnAppear = true
        if storeManager.availableProducts.isEmpty {
            refreshProducts()
        }
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        guard traitCollection.preferredContentSizeCategory != previousTraitCollection?.preferredContentSizeCategory else {
            return
        }
        statusTitleLabel.font = ConstructionTheme.yardHeaderFont()
        statusMessageLabel.font = ConstructionTheme.yardBodyFont()
        if let nav = navigationController {
            ConstructionTheme.applyReadableNavigationBar(to: nav)
        }
        tableView.reloadData()
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    private func setupNavigationBar() {
        navigationItem.title = embedsInShopHub ? nil : "Jobsite Shop"
        if !embedsInShopHub {
            navigationItem.rightBarButtonItem = UIBarButtonItem(
                barButtonSystemItem: .done,
                target: self,
                action: #selector(closeButtonTapped)
            )
            if let nav = navigationController {
                // The Shop palette is fixed and light; in Dark Mode system bar buttons turn white on cream.
                nav.overrideUserInterfaceStyle = .light
                ConstructionTheme.applyReadableNavigationBar(to: nav)
            }
        }
    }

    private func setupTableView() {
        tableView.dataSource = self
        tableView.delegate = self
        tableView.register(ProductCell.self, forCellReuseIdentifier: ProductCell.identifier)
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = 150
        tableView.translatesAutoresizingMaskIntoConstraints = false
        tableView.allowsSelection = false
        tableView.backgroundColor = .clear
        tableView.separatorStyle = .none
        tableView.contentInset = UIEdgeInsets(top: 8, left: 0, bottom: 24, right: 0)
        tableView.tableFooterView = makeFooter()
        // Grouped (not plain) so tall Dynamic Type headers scroll away instead of pinning over cards.
        view.addSubview(tableView)

        NSLayoutConstraint.activate([
            tableView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor)
        ])
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        guard let footer = tableView.tableFooterView, tableView.bounds.width > 0 else { return }
        let size = footer.systemLayoutSizeFitting(
            CGSize(width: tableView.bounds.width, height: 0),
            withHorizontalFittingPriority: .required,
            verticalFittingPriority: .fittingSizeLevel
        )
        if abs(footer.frame.height - size.height) > 0.5 {
            footer.frame.size.height = size.height
            tableView.tableFooterView = footer
        }
    }

    /// Restore Purchases and Privacy Policy sit together below the catalog.
    private func makeFooter() -> UIView {
        let note = DesignChrome.makeLabel(
            "Purchases are processed by Apple. " + SettingsAboutCopy.restoreNote,
            font: DesignTypography.footnote(), color: DesignPalette.walnutSoft, alignment: .center
        )
        let restore = DesignChrome.makeButton(.quiet, title: SettingsAboutCopy.restoreTitle, image: DesignArt.icon(.restore, size: 22))
        restore.addTarget(self, action: #selector(restoreTapped), for: .touchUpInside)
        restore.accessibilityIdentifier = "shop.restorePurchases"
        restore.accessibilityHint = "Restores color packs and Pro Hammer. Does not re-grant supply crates."

        var link = UIButton.Configuration.plain()
        link.title = SettingsAboutCopy.privacyTitle
        link.baseForegroundColor = DesignPalette.orangeInk
        link.titleTextAttributesTransformer = DesignTypography.transformer(DesignTypography.buttonPill())
        let privacy = UIButton(configuration: link)
        privacy.heightAnchor.constraint(greaterThanOrEqualToConstant: 44).isActive = true
        privacy.addAction(UIAction { [weak self] _ in
            self?.navigationController?.pushViewController(PrivacyPolicyViewController(), animated: true)
        }, for: .touchUpInside)

        let stack = UIStackView(arrangedSubviews: [restore, note, privacy])
        stack.axis = .vertical
        stack.alignment = .center
        stack.spacing = DesignSpacing.xs
        stack.translatesAutoresizingMaskIntoConstraints = false
        let footer = UIView(frame: CGRect(x: 0, y: 0, width: 320, height: 200))
        footer.addSubview(stack)
        let bottom = stack.bottomAnchor.constraint(equalTo: footer.bottomAnchor)
        bottom.priority = .init(999)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: footer.topAnchor, constant: DesignSpacing.md),
            stack.leadingAnchor.constraint(equalTo: footer.leadingAnchor, constant: DesignSpacing.lg),
            stack.trailingAnchor.constraint(equalTo: footer.trailingAnchor, constant: -DesignSpacing.lg),
            bottom
        ])
        return footer
    }

    private func setupEmptyState() {
        statusTitleLabel.font = ConstructionTheme.yardHeaderFont()
        statusTitleLabel.adjustsFontForContentSizeCategory = true
        statusTitleLabel.textColor = ConstructionTheme.ink
        statusTitleLabel.textAlignment = .center
        statusTitleLabel.numberOfLines = 0

        statusMessageLabel.font = ConstructionTheme.yardBodyFont()
        statusMessageLabel.adjustsFontForContentSizeCategory = true
        statusMessageLabel.textColor = ConstructionTheme.inkSecondary
        statusMessageLabel.textAlignment = .center
        statusMessageLabel.numberOfLines = 0

        DesignChrome.styleButton(retryButton, .primary, title: "Retry")
        retryButton.configuration?.contentInsets = NSDirectionalEdgeInsets(top: 12, leading: 32, bottom: 12, trailing: 32)
        retryButton.addTarget(self, action: #selector(retryTapped), for: .touchUpInside)
        retryButton.accessibilityIdentifier = "shop.retry"

        emptyStateStack.axis = .vertical
        emptyStateStack.alignment = .center
        emptyStateStack.spacing = 14
        emptyStateStack.translatesAutoresizingMaskIntoConstraints = false
        emptyStateStack.isHidden = true
        emptyStateStack.addArrangedSubview(DesignArt.imageView(.supplyCrate, height: 120))
        emptyStateStack.addArrangedSubview(statusTitleLabel)
        emptyStateStack.addArrangedSubview(statusMessageLabel)
        emptyStateStack.addArrangedSubview(retryButton)
        view.addSubview(emptyStateStack)

        NSLayoutConstraint.activate([
            emptyStateStack.centerYAnchor.constraint(equalTo: view.safeAreaLayoutGuide.centerYAnchor),
            emptyStateStack.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 28),
            emptyStateStack.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -28)
        ])
    }

    private func setupActivityIndicator() {
        activityIndicator.translatesAutoresizingMaskIntoConstraints = false
        activityIndicator.hidesWhenStopped = true
        activityIndicator.color = DesignPalette.walnutSoft
        view.addSubview(activityIndicator)
        NSLayoutConstraint.activate([
            activityIndicator.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            activityIndicator.bottomAnchor.constraint(equalTo: emptyStateStack.topAnchor, constant: -16)
        ])
    }

    private func refreshProducts() {
        Task {
            await storeManager.requestProducts()
            await MainActor.run {
                self.applyCatalogState(self.storeManager.catalogLoadState)
            }
        }
    }

    @objc private func retryTapped() {
        refreshProducts()
    }

    @objc private func handleCatalogStateChanged(_ notification: Notification) {
        applyCatalogState(storeManager.catalogLoadState)
    }

    private func applyCatalogState(_ state: ShopCatalogLoadState) {
        purchasedIDs = storeManager.purchasedProductIDs
        let products = storeManager.availableProducts

        proProducts = products.filter { $0.id == ProductIDs.proHammer }
        crateProducts = products.filter { ProductIDs.consumableIDs.contains($0.id) }
            .sorted { (GameCatalog.crateBuilderBucks[$0.id] ?? 0) < (GameCatalog.crateBuilderBucks[$1.id] ?? 0) }
        colorProducts = products.filter { ProductIDs.colorIDs.contains($0.id) }
            .sorted { $0.displayName < $1.displayName }

        let total = proProducts.count + crateProducts.count + colorProducts.count

        if total > 0 {
            emptyStateStack.isHidden = true
            tableView.isHidden = false
            tableView.reloadData()
            if state.isLoading {
                activityIndicator.startAnimating()
            } else {
                activityIndicator.stopAnimating()
            }
            return
        }

        // No products yet — show honest empty / loading / error UI inside the Shop.
        tableView.isHidden = true
        emptyStateStack.isHidden = false
        statusTitleLabel.text = ShopCatalogMessaging.statusTitle(for: state)
        statusMessageLabel.text = ShopCatalogMessaging.statusMessage(for: state)

        switch state {
        case .loading, .idle:
            activityIndicator.startAnimating()
            retryButton.isHidden = true
        case .emptyCatalog, .failed:
            activityIndicator.stopAnimating()
            retryButton.isHidden = false
        case .loaded:
            activityIndicator.stopAnimating()
            retryButton.isHidden = false
        }
    }

    @objc private func handlePurchasesUpdated(_ notification: Notification) {
        if let error = notification.userInfo?["restoreError"] as? String {
            showErrorAlert(title: "Restore Failed", message: error)
        }
        purchaseInProgressID = nil
        applyCatalogState(storeManager.catalogLoadState)
    }

    @objc private func handleConsumableCredited(_ notification: Notification) {
        purchaseInProgressID = nil
        if let bucks = notification.userInfo?[StoreUserInfoKey.builderBucks] as? Int, bucks > 0 {
            Phase3Chrome.showCelebration(
                .supplyCrateOpened(bucks: bucks),
                in: view
            ) {
                $0.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -20)
            }
        }
        applyCatalogState(storeManager.catalogLoadState)
    }

    @objc private func closeButtonTapped() {
        dismiss(animated: true)
    }

    @objc private func restoreTapped() {
        activityIndicator.startAnimating()
        Task {
            await storeManager.restorePurchases()
            await MainActor.run {
                self.activityIndicator.stopAnimating()
                self.showErrorAlert(
                    title: "Restore Complete",
                    message: ShopRowCopy.restoreCompleteMessage()
                )
                self.applyCatalogState(self.storeManager.catalogLoadState)
            }
        }
    }

    // MARK: - Table

    func numberOfSections(in tableView: UITableView) -> Int {
        Section.allCases.count
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        guard let section = Section.at(section) else { return 0 }
        switch section {
        case .pro: return proProducts.count
        case .crates: return crateProducts.count
        case .colors: return colorProducts.count
        }
    }

    func tableView(_ tableView: UITableView, viewForHeaderInSection section: Int) -> UIView? {
        guard let sectionKind = Section.at(section) else { return nil }
        let hasProducts: Bool
        switch sectionKind {
        case .pro: hasProducts = !proProducts.isEmpty
        case .crates: hasProducts = !crateProducts.isEmpty
        case .colors: hasProducts = !colorProducts.isEmpty
        }
        guard let title = ShopRowCopy.sectionHeader(for: section, hasProducts: hasProducts) else {
            return nil
        }

        let label = UILabel()
        label.text = title.capitalized
        label.font = ConstructionTheme.yardHeaderFont()
        label.textColor = ConstructionTheme.ink
        label.adjustsFontForContentSizeCategory = true
        label.numberOfLines = 0
        label.accessibilityTraits = .header

        let subtitle = UILabel()
        subtitle.text = ShopRowCopy.sectionSubtitle(for: section, hasProducts: hasProducts)
        subtitle.font = ConstructionTheme.yardMetaFont()
        subtitle.textColor = ConstructionTheme.inkSecondary
        subtitle.adjustsFontForContentSizeCategory = true
        subtitle.numberOfLines = 0
        subtitle.isHidden = (subtitle.text ?? "").isEmpty

        let footnote = UILabel()
        footnote.text = footnoteCopy(for: sectionKind, hasProducts: hasProducts)
        footnote.font = ConstructionTheme.yardMetaFont()
        footnote.textColor = ConstructionTheme.inkSecondary
        footnote.adjustsFontForContentSizeCategory = true
        footnote.numberOfLines = 0
        footnote.isHidden = (footnote.text ?? "").isEmpty

        let stack = UIStackView(arrangedSubviews: [label, subtitle, footnote])
        stack.axis = .vertical
        stack.spacing = 4
        stack.translatesAutoresizingMaskIntoConstraints = false

        let container = UIView()
        container.backgroundColor = .clear
        container.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: container.topAnchor, constant: 16),
            stack.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -8),
            stack.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 20),
            stack.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -20)
        ])
        return container
    }

    func tableView(_ tableView: UITableView, heightForFooterInSection section: Int) -> CGFloat {
        .leastNonzeroMagnitude
    }

    func tableView(_ tableView: UITableView, viewForFooterInSection section: Int) -> UIView? {
        nil
    }

    private func footnoteCopy(for section: Section, hasProducts: Bool) -> String? {
        guard hasProducts else { return nil }
        switch section {
        case .pro:
            return ShopProductCopy.proHammerSectionFooter()
        case .crates:
            return "Consumable crates credit Builder Bucks immediately. Restore Purchases does not re-grant crates."
        case .colors:
            return nil
        }
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        guard let cell = tableView.dequeueReusableCell(withIdentifier: ProductCell.identifier, for: indexPath) as? ProductCell else {
            return UITableViewCell()
        }

        guard let section = Section.at(indexPath.section) else { return cell }

        let product: Product
        switch section {
        case .pro: product = proProducts[indexPath.row]
        case .crates: product = crateProducts[indexPath.row]
        case .colors: product = colorProducts[indexPath.row]
        }

        let isConsumable = ProductIDs.consumableIDs.contains(product.id)
        let isPurchased = purchasedIDs.contains(product.id)
        let featured = product.id == ProductIDs.proHammer

        cell.configure(
            product: product,
            isPurchased: isPurchased,
            isConsumable: isConsumable,
            featured: featured
        ) { [weak self] in
            self?.purchase(product: product, at: indexPath, cell: cell)
        }

        if product.id == purchaseInProgressID {
            cell.showProcessing()
        }

        return cell
    }

    private func purchase(product: Product, at indexPath: IndexPath, cell: ProductCell) {
        purchaseInProgressID = product.id
        cell.showProcessing()

        Task {
            do {
                let transaction = try await storeManager.purchase(product)
                await MainActor.run {
                    if transaction == nil {
                        self.purchaseInProgressID = nil
                        self.tableView.reloadRows(at: [indexPath], with: .none)
                    }
                    // Success UI updates arrive via notifications.
                }
            } catch {
                await MainActor.run {
                    self.purchaseInProgressID = nil
                    self.tableView.reloadRows(at: [indexPath], with: .none)
                    self.showErrorAlert(message: "Purchase failed. Please try again.")
                }
            }
        }
    }

    private func showErrorAlert(title: String = "Error", message: String) {
        let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        present(alert, animated: true)
    }
}
