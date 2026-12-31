import StoreKit
import Combine
import UIKit

/// Catalog fetch lifecycle for the Jobsite Shop (pure cases for unit tests).
enum ShopCatalogLoadState: Equatable {
    case idle
    case loading
    /// StoreKit returned products successfully.
    case loaded(productCount: Int)
    /// StoreKit succeeded but returned zero products (common before IAP approval / ASC propagation).
    case emptyCatalog
    /// `Product.products(for:)` threw.
    case failed(message: String, isLikelyOffline: Bool)

    var hasProducts: Bool {
        if case .loaded(let count) = self { return count > 0 }
        return false
    }

    var isLoading: Bool {
        if case .loading = self { return true }
        return false
    }
}

/// User-facing Shop empty / error copy — never blames the network when StoreKit simply returned [].
enum ShopCatalogMessaging {
    static func statusTitle(for state: ShopCatalogLoadState) -> String? {
        switch state {
        case .idle, .loading:
            return "Loading products…"
        case .loaded:
            return nil
        case .emptyCatalog:
            return "Shop items aren’t available yet"
        case .failed(_, let offline):
            return offline ? "You’re offline" : "Couldn’t load the shop"
        }
    }

    static func statusMessage(for state: ShopCatalogLoadState) -> String? {
        switch state {
        case .idle, .loading:
            return "Fetching Builder Bucks crates, Pro Hammer, and color packs from the App Store."
        case .loaded:
            return nil
        case .emptyCatalog:
            return "The App Store didn’t send any items just now. Tap Retry in a moment. Anything you already bought is safe."
        case .failed(let message, let offline):
            if offline {
                return "Connect to the internet, then tap Retry. Restore Purchases is available once you’re back online."
            }
            return "\(message)\n\nThis isn’t always a connection issue — tap Retry, or use Restore Purchases if you already bought items."
        }
    }

    static func classifyFetchError(_ error: Error) -> (message: String, isLikelyOffline: Bool) {
        let nsError = error as NSError
        if nsError.domain == NSURLErrorDomain {
            switch nsError.code {
            case NSURLErrorNotConnectedToInternet,
                 NSURLErrorNetworkConnectionLost,
                 NSURLErrorDataNotAllowed,
                 NSURLErrorInternationalRoamingOff:
                return ("No internet connection was available.", true)
            default:
                break
            }
        }
        if let urlError = error as? URLError {
            switch urlError.code {
            case .notConnectedToInternet, .networkConnectionLost, .dataNotAllowed, .internationalRoamingOff:
                return ("No internet connection was available.", true)
            default:
                break
            }
        }
        let text = error.localizedDescription.trimmingCharacters(in: .whitespacesAndNewlines)
        return (text.isEmpty ? "The App Store didn’t respond." : text, false)
    }
}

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
    static let shopCatalogLoadStateDidChange = Notification.Name("shopCatalogLoadStateDidChange")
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
    /// Latest catalog fetch outcome for Shop UI (loading / empty / error / loaded).
    @Published private(set) var catalogLoadState: ShopCatalogLoadState = .idle

    private var updates: Task<Void, Never>? = nil
    private let productIdsToLoad: [String] = ProductIDs.allProductIDs
    private let purchasedIDsKey = "purchasedProductIDs"

    /// Optional sink so GameViewController can credit Builder Bucks without racing notifications.
    var onConsumablePurchase: (@MainActor (String, Int, String) -> Void)?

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

        setCatalogLoadState(.loading)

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
            if storeProducts.isEmpty {
                // Success with [] is common on TestFlight before IAPs exist / finish propagating.
                setCatalogLoadState(.emptyCatalog)
            } else {
                setCatalogLoadState(.loaded(productCount: storeProducts.count))
            }
            await updatePurchasedStatus()
        } catch {
            let classified = ShopCatalogMessaging.classifyFetchError(error)
            print("Failed to fetch products: \(classified.message) offline=\(classified.isLikelyOffline)")
            // Keep any previously loaded products visible; only flip state for UI messaging.
            if availableProducts.isEmpty {
                setCatalogLoadState(.failed(message: classified.message, isLikelyOffline: classified.isLikelyOffline))
            } else {
                setCatalogLoadState(.loaded(productCount: availableProducts.count))
            }
        }
    }

    @MainActor
    private func setCatalogLoadState(_ state: ShopCatalogLoadState) {
        catalogLoadState = state
        NotificationCenter.default.post(name: .shopCatalogLoadStateDidChange, object: self)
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
            throw StoreError.pendingApproval
        @unknown default:
            return nil
        }
    }

    /// Returns what went wrong, or nil once everything is back.
    @MainActor
    @discardableResult
    func restorePurchases() async -> String? {
        do {
            try await AppStore.sync()
            await updatePurchasedStatus()
            NotificationCenter.default.post(name: .purchasesUpdated, object: nil)
            return nil
        } catch {
            print("Restore purchases failed: \(error.localizedDescription)")
            return error.localizedDescription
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
            // A refunded crate must never pay out.
            guard transaction.revocationDate == nil else { return }
            // Same grant map that drives Shop row copy (`ShopProductCopy.builderBucksGrant`).
            let bucks = ShopProductCopy.builderBucksGrant(forProductID: productID) ?? 0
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
    /// Ask to Buy, or a payment the bank still has to confirm.
    case pendingApproval

    var errorDescription: String? {
        switch self {
        case .failedVerification:
            return "Purchase could not be verified."
        case .pendingApproval:
            return "Waiting for approval. Your item arrives as soon as it goes through."
        }
    }
}
