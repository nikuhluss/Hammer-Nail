//
//  ShopViewController.swift
//  Hammer + Nail
//

import UIKit
import StoreKit

class ProductCell: UITableViewCell {
    static let identifier = "ProductCell"

    let nameLabel = UILabel()
    let descriptionLabel = UILabel()
    let priceLabel = UILabel()
    let buyButton = UIButton(type: .system)
    var purchaseAction: (() -> Void)?

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        setupCellUI()
        buyButton.addTarget(self, action: #selector(buyButtonTapped), for: .touchUpInside)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func setupCellUI() {
        nameLabel.font = UIFont.preferredFont(forTextStyle: .headline)
        nameLabel.adjustsFontForContentSizeCategory = true
        nameLabel.textColor = ConstructionTheme.ink
        nameLabel.numberOfLines = 0

        descriptionLabel.font = UIFont.preferredFont(forTextStyle: .subheadline)
        descriptionLabel.adjustsFontForContentSizeCategory = true
        descriptionLabel.textColor = ConstructionTheme.inkSecondary
        descriptionLabel.numberOfLines = 0

        priceLabel.font = UIFont.preferredFont(forTextStyle: .body)
        priceLabel.adjustsFontForContentSizeCategory = true
        priceLabel.textColor = ConstructionTheme.ink
        priceLabel.textAlignment = .right

        buyButton.layer.cornerRadius = 8
        applyBuyConfiguration(title: "Buy", enabled: true, processing: false)

        let textStack = UIStackView(arrangedSubviews: [nameLabel, descriptionLabel])
        textStack.axis = .vertical
        textStack.spacing = 4

        let mainStack = UIStackView(arrangedSubviews: [textStack, priceLabel, buyButton])
        mainStack.axis = .horizontal
        mainStack.alignment = .center
        mainStack.spacing = 10
        mainStack.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(mainStack)

        textStack.setContentHuggingPriority(.defaultLow, for: .horizontal)
        textStack.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        priceLabel.setContentHuggingPriority(.defaultHigh, for: .horizontal)
        buyButton.setContentHuggingPriority(.defaultHigh, for: .horizontal)

        NSLayoutConstraint.activate([
            mainStack.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 10),
            mainStack.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -10),
            mainStack.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 15),
            mainStack.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -15),
            buyButton.widthAnchor.constraint(greaterThanOrEqualToConstant: 80)
        ])
    }

    @objc private func buyButtonTapped() {
        purchaseAction?()
    }

    func configure(product: Product, isPurchased: Bool, isConsumable: Bool, purchaseHandler: @escaping () -> Void) {
        nameLabel.text = product.displayName
        descriptionLabel.text = product.description
        priceLabel.text = product.displayPrice
        purchaseAction = purchaseHandler

        if isPurchased && !isConsumable {
            applyBuyConfiguration(title: "Owned", enabled: false, processing: false)
        } else {
            applyBuyConfiguration(title: "Buy", enabled: true, processing: false)
        }
    }

    func showProcessing() {
        applyBuyConfiguration(title: "...", enabled: false, processing: true)
    }

    private func applyBuyConfiguration(title: String, enabled: Bool, processing: Bool) {
        var config = UIButton.Configuration.filled()
        config.title = title
        config.baseForegroundColor = .white
        config.baseBackgroundColor = enabled ? ConstructionTheme.safetyOrange : .systemGray
        config.contentInsets = NSDirectionalEdgeInsets(top: 8, leading: 14, bottom: 8, trailing: 14)
        config.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { incoming in
            var outgoing = incoming
            outgoing.font = UIFont.preferredFont(forTextStyle: .subheadline).withWeight(.bold)
            return outgoing
        }
        buyButton.configuration = config
        buyButton.isEnabled = enabled
        buyButton.alpha = processing ? 0.5 : 1.0
    }
}

private extension UIFont {
    func withWeight(_ weight: UIFont.Weight) -> UIFont {
        let descriptor = fontDescriptor.addingAttributes([
            .traits: [UIFontDescriptor.TraitKey.weight: weight]
        ])
        return UIFont(descriptor: descriptor, size: pointSize)
    }
}

class ShopViewController: UIViewController, UITableViewDataSource, UITableViewDelegate {

    var storeManager: StoreManager!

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

    private let tableView = UITableView(frame: .zero, style: .insetGrouped)
    private let activityIndicator = UIActivityIndicatorView(style: .large)
    private let statusTitleLabel = UILabel()
    private let statusMessageLabel = UILabel()
    private let retryButton = UIButton(type: .system)
    private let emptyStateStack = UIStackView()
    private var purchaseInProgressID: String?
    private var didRequestLoadOnAppear = false

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = ConstructionTheme.sawdust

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

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    private func setupNavigationBar() {
        navigationItem.title = "Jobsite Shop"
        navigationItem.rightBarButtonItem = UIBarButtonItem(
            barButtonSystemItem: .done,
            target: self,
            action: #selector(closeButtonTapped)
        )
        navigationItem.leftBarButtonItem = UIBarButtonItem(
            title: "Restore",
            style: .plain,
            target: self,
            action: #selector(restoreTapped)
        )
    }

    private func setupTableView() {
        tableView.dataSource = self
        tableView.delegate = self
        tableView.register(ProductCell.self, forCellReuseIdentifier: ProductCell.identifier)
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = 90
        tableView.translatesAutoresizingMaskIntoConstraints = false
        tableView.allowsSelection = false
        tableView.backgroundColor = .clear
        view.addSubview(tableView)

        NSLayoutConstraint.activate([
            tableView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor)
        ])
    }

    private func setupEmptyState() {
        statusTitleLabel.font = UIFont.preferredFont(forTextStyle: .title3)
        statusTitleLabel.adjustsFontForContentSizeCategory = true
        statusTitleLabel.textColor = ConstructionTheme.ink
        statusTitleLabel.textAlignment = .center
        statusTitleLabel.numberOfLines = 0

        statusMessageLabel.font = UIFont.preferredFont(forTextStyle: .subheadline)
        statusMessageLabel.adjustsFontForContentSizeCategory = true
        statusMessageLabel.textColor = ConstructionTheme.inkSecondary
        statusMessageLabel.textAlignment = .center
        statusMessageLabel.numberOfLines = 0

        var retryConfig = UIButton.Configuration.filled()
        retryConfig.title = "Retry"
        retryConfig.baseForegroundColor = .white
        retryConfig.baseBackgroundColor = ConstructionTheme.safetyOrange
        retryConfig.contentInsets = NSDirectionalEdgeInsets(top: 12, leading: 24, bottom: 12, trailing: 24)
        retryButton.configuration = retryConfig
        retryButton.addTarget(self, action: #selector(retryTapped), for: .touchUpInside)
        retryButton.accessibilityIdentifier = "shop.retry"

        emptyStateStack.axis = .vertical
        emptyStateStack.alignment = .center
        emptyStateStack.spacing = 14
        emptyStateStack.translatesAutoresizingMaskIntoConstraints = false
        emptyStateStack.isHidden = true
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
            showErrorAlert(title: "Supply Crate Opened", message: "+\(bucks) Builder Bucks added to your wallet.")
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
                    message: "Your non-consumable purchases have been refreshed."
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

    func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        guard let section = Section.at(section) else { return nil }
        switch section {
        case .pro: return proProducts.isEmpty ? nil : "Pro Tools"
        case .crates: return crateProducts.isEmpty ? nil : "Supply Crates (Builder Bucks)"
        case .colors: return colorProducts.isEmpty ? nil : "Hammer Color Packs"
        }
    }

    func tableView(_ tableView: UITableView, titleForFooterInSection section: Int) -> String? {
        guard let section = Section.at(section) else { return nil }
        switch section {
        case .pro:
            return "Pro Hammer doubles nails from taps and helpers, and raises the offline cap to 16 hours."
        case .crates:
            return "Consumable crates credit Builder Bucks immediately. Restore Purchases does not re-grant crates."
        case .colors:
            return "Purchases are processed by Apple. Restore recovers color packs and Pro Hammer. See Settings → Privacy Policy."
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

        cell.configure(product: product, isPurchased: isPurchased, isConsumable: isConsumable) { [weak self] in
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
