import StoreKit
import Combine
import UIKit

enum ProductIDs {
    // Color packs (existing)
    static let teal = "ht1"
    static let orange = "ho1"
    static let purple = "hp1"
    static let yellow = "hy1"
    static let darkBlue = "hdb1"
    static let watermelon = "hw1"
    static let brightSky = "hbs1"
    static let softGray = "hsg1"

    // Idle monetization
    static let proHammer = "pro1"
    static let crateSmall = "bb1"
    static let crateMedium = "bb2"
    static let crateLarge = "bb3"
    static let crateMega = "bb4"

    static let colorIDs: [String] = [
        teal, orange, purple, yellow, darkBlue, watermelon, brightSky, softGray
    ]

    static let consumableIDs: Set<String> = [
        crateSmall, crateMedium, crateLarge, crateMega
    ]

    static let allProductIDs: [String] = colorIDs + [
        proHammer, crateSmall, crateMedium, crateLarge, crateMega
    ]

    /// Canonical App Store Connect / StoreKit Configuration product ID set.
    /// Keep this list in sync with `Shop.storekit/Configuration.storekit`.
    static let expectedCatalogIDs: Set<String> = Set(allProductIDs)

    static func isKnownProductID(_ id: String) -> Bool {
        expectedCatalogIDs.contains(id)
    }
}

let shopColorMap: [String: UIColor] = [
    ProductIDs.teal: UIColor(red: 0.1, green: 0.7, blue: 0.6, alpha: 1.0),
    ProductIDs.orange: UIColor(red: 0.9, green: 0.5, blue: 0.2, alpha: 1.0),
    ProductIDs.purple: UIColor(red: 0.4, green: 0.3, blue: 0.7, alpha: 1.0),
    ProductIDs.yellow: UIColor(red: 1.0, green: 0.9, blue: 0.1, alpha: 1.0),
    ProductIDs.darkBlue: UIColor(red: 0.2, green: 0.2, blue: 0.4, alpha: 1.0),
    ProductIDs.watermelon: UIColor(red: 0.9, green: 0.3, blue: 0.4, alpha: 1.0),
    ProductIDs.brightSky: UIColor(red: 0.4, green: 0.8, blue: 1.0, alpha: 1.0),
    ProductIDs.softGray: UIColor(red: 0.8, green: 0.8, blue: 0.8, alpha: 1.0)
]

/// Posted when non-consumable ownership changes. UserInfo may include consumable credits.
extension Notification.Name {
    static let purchasesUpdated = Notification.Name("purchasesUpdatedNotification")
    static let consumableCredited = Notification.Name("consumableCreditedNotification")
}

enum StoreUserInfoKey {
    static let productID = "productID"
    static let builderBucks = "builderBucks"
    static let transactionID = "transactionID"
}

class StoreManager: ObservableObject {

    @Published var availableProducts: [Product] = []
    /// Non-consumable product IDs the player owns (colors + Pro Hammer).
    @Published var purchasedProductIDs: Set<String> = []

    private var productsLoaded = false
    private var updates: Task<Void, Never>? = nil
    private let productIdsToLoad: [String] = ProductIDs.allProductIDs
    private let purchasedIDsKey = "purchasedProductIDs"

    /// Optional sink so GameViewController can credit Builder Bucks without racing notifications.
    var onConsumablePurchase: ((String, Int, String) -> Void)?

    init() {
        updates = observeTransactionUpdates()
        loadPurchasedIDs()
        print("Initializing StoreManager with product IDs: \(productIdsToLoad)")
        Task {
            await requestProducts()
        }
    }

    deinit {
        updates?.cancel()
    }

    var hasProHammer: Bool {
        purchasedProductIDs.contains(ProductIDs.proHammer)
    }

    @MainActor
    func requestProducts() async {
        print("Requesting products with IDs: \(productIdsToLoad)")
        guard !productIdsToLoad.isEmpty else { return }

        do {
            // Allow refresh even if previously loaded so new IAPs appear after config changes.
            let storeProducts = try await Product.products(for: productIdsToLoad)
            print("Successfully loaded \(storeProducts.count) products")
            for product in storeProducts {
                print("Loaded product: \(product.id) - \(product.displayName) (\(product.type))")
            }
            availableProducts = storeProducts.sorted { lhs, rhs in
                shopSortRank(lhs.id) < shopSortRank(rhs.id)
            }
            productsLoaded = true
            await updatePurchasedStatus()
        } catch {
            productsLoaded = false
            print("Failed to fetch products: \(error.localizedDescription)")
        }
    }

    @MainActor
    func purchase(_ product: Product) async throws -> StoreKit.Transaction? {
        print("Initiating purchase for \(product.id)")
        let result = try await product.purchase()

        switch result {
        case .success(let verificationResult):
            switch verificationResult {
            case .verified(let transaction):
                print("Purchase successful and verified for \(transaction.productID)")
                await handleVerifiedTransaction(transaction)
                await transaction.finish()
                print("Transaction finished for \(transaction.productID)")
                return transaction
            case .unverified(_, let error):
                print("Purchase failed verification: \(error)")
                throw StoreError.failedVerification
            }
        case .userCancelled:
            print("User cancelled purchase for \(product.id)")
            return nil
        case .pending:
            print("Purchase pending for \(product.id)...")
            return nil
        @unknown default:
            return nil
        }
    }

    @MainActor
    func restorePurchases() async {
        do {
            try await AppStore.sync()
            await updatePurchasedStatus()
            NotificationCenter.default.post(name: .purchasesUpdated, object: nil)
        } catch {
            print("Restore purchases failed: \(error.localizedDescription)")
            NotificationCenter.default.post(
                name: .purchasesUpdated,
                object: nil,
                userInfo: ["restoreError": error.localizedDescription]
            )
        }
    }

    func observeTransactionUpdates() -> Task<Void, Never> {
        Task(priority: .background) { [weak self] in
            for await verificationResult in Transaction.updates {
                guard let self else { return }
                switch verificationResult {
                case .verified(let transaction):
                    await self.handleVerifiedTransaction(transaction)
                    await transaction.finish()
                case .unverified(let transaction, let error):
                    print("Unverified transaction update for \(transaction.productID): \(error)")
                }
            }
        }
    }

    /// Refreshes non-consumable entitlements only. Never touches Builder Bucks / consumable credits.
    @MainActor
    func updatePurchasedStatus() async {
        print("Updating purchased status...")
        var currentPurchasedIDs = Set<String>()
        for await result in Transaction.currentEntitlements {
            if case .verified(let transaction) = result {
                // Consumables are not entitlements; ignore them here so credits stay in GameState.
                if transaction.productType == .nonConsumable && transaction.revocationDate == nil {
                    currentPurchasedIDs.insert(transaction.productID)
                }
            }
        }

        if purchasedProductIDs != currentPurchasedIDs {
            purchasedProductIDs = currentPurchasedIDs
            savePurchasedIDs()
            print("Purchased status updated. Items owned: \(purchasedProductIDs.count)")
            NotificationCenter.default.post(name: .purchasesUpdated, object: nil)
        } else {
            print("Purchased status checked, no changes detected.")
        }
    }

    @MainActor
    private func handleVerifiedTransaction(_ transaction: StoreKit.Transaction) async {
        let productID = transaction.productID

        if ProductIDs.consumableIDs.contains(productID) {
            let bucks = GameCatalog.crateBuilderBucks[productID] ?? 0
            let txID = String(transaction.id)
            onConsumablePurchase?(productID, bucks, txID)
            NotificationCenter.default.post(
                name: .consumableCredited,
                object: nil,
                userInfo: [
                    StoreUserInfoKey.productID: productID,
                    StoreUserInfoKey.builderBucks: bucks,
                    StoreUserInfoKey.transactionID: txID
                ]
            )
            return
        }

        if transaction.revocationDate == nil {
            purchasedProductIDs.insert(productID)
        } else {
            purchasedProductIDs.remove(productID)
        }
        savePurchasedIDs()
        NotificationCenter.default.post(name: .purchasesUpdated, object: nil)
    }

    private func savePurchasedIDs() {
        // Persist only non-consumables.
        let nonConsumables = purchasedProductIDs.filter { !ProductIDs.consumableIDs.contains($0) }
        UserDefaults.standard.set(Array(nonConsumables), forKey: purchasedIDsKey)
    }

    private func loadPurchasedIDs() {
        if let savedIDs = UserDefaults.standard.array(forKey: purchasedIDsKey) as? [String] {
            purchasedProductIDs = Set(savedIDs.filter { !ProductIDs.consumableIDs.contains($0) })
            print("Loaded purchased IDs from UserDefaults: \(purchasedProductIDs.count)")
        } else {
            purchasedProductIDs = []
        }
    }

    func isPurchased(_ productID: String) -> Bool {
        purchasedProductIDs.contains(productID)
    }

    private func shopSortRank(_ id: String) -> Int {
        switch id {
        case ProductIDs.proHammer: return 0
        case ProductIDs.crateSmall: return 1
        case ProductIDs.crateMedium: return 2
        case ProductIDs.crateLarge: return 3
        case ProductIDs.crateMega: return 4
        default:
            return 100 + (ProductIDs.colorIDs.firstIndex(of: id) ?? 50)
        }
    }
}

enum StoreError: LocalizedError {
    case failedVerification

    var errorDescription: String? {
        switch self {
        case .failedVerification:
            return "Purchase could not be verified."
        }
    }
}
