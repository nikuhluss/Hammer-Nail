import Foundation
import Testing
@testable import HammerAndNail

struct ShopCatalogLoadTests {

    @Test func emptyCatalogNeverBlamesInternet() {
        let state = ShopCatalogLoadState.emptyCatalog
        let title = ShopCatalogMessaging.statusTitle(for: state)
        let message = ShopCatalogMessaging.statusMessage(for: state) ?? ""
        #expect(title == "Shop items aren’t available yet")
        // Players and App Review both see this, so no developer talk.
        #expect(!message.contains("App Store Connect") && !message.contains("build"))
        #expect(!message.lowercased().contains("check your internet"))
        #expect(message.lowercased().contains("retry") || message.contains("Retry"))
    }

    @Test func loadingCopyIsHonest() {
        let title = ShopCatalogMessaging.statusTitle(for: .loading)
        let message = ShopCatalogMessaging.statusMessage(for: .loading) ?? ""
        #expect(title == "Loading products…")
        #expect(message.contains("Builder Bucks"))
        #expect(ShopCatalogMessaging.statusTitle(for: .loaded(productCount: 3)) == nil)
        #expect(ShopCatalogMessaging.statusMessage(for: .loaded(productCount: 3)) == nil)
    }

    @Test func offlineFailureUsesOfflineCopy() {
        let state = ShopCatalogLoadState.failed(message: "No internet connection was available.", isLikelyOffline: true)
        let title = ShopCatalogMessaging.statusTitle(for: state)
        let message = ShopCatalogMessaging.statusMessage(for: state) ?? ""
        #expect(title == "You’re offline")
        #expect(message.contains("Connect to the internet"))
        #expect(message.contains("Retry"))
    }

    @Test func genericFailureDoesNotClaimOffline() {
        let state = ShopCatalogLoadState.failed(message: "The App Store didn’t respond.", isLikelyOffline: false)
        let title = ShopCatalogMessaging.statusTitle(for: state)
        let message = ShopCatalogMessaging.statusMessage(for: state) ?? ""
        #expect(title == "Couldn’t load the shop")
        #expect(!title!.lowercased().contains("offline"))
        #expect(message.contains("isn’t always a connection issue"))
    }

    @Test func classifyURLErrorNotConnectedAsOffline() {
        let error = URLError(.notConnectedToInternet)
        let result = ShopCatalogMessaging.classifyFetchError(error)
        #expect(result.isLikelyOffline)
        #expect(result.message.contains("internet") || result.message.contains("connection"))
    }

    @Test func classifyGenericErrorAsNotOffline() {
        let error = NSError(domain: "StoreKitTest", code: 42, userInfo: [
            NSLocalizedDescriptionKey: "Something odd happened"
        ])
        let result = ShopCatalogMessaging.classifyFetchError(error)
        #expect(!result.isLikelyOffline)
        #expect(result.message == "Something odd happened")
    }

    @Test func loadStateHelpers() {
        #expect(ShopCatalogLoadState.loading.isLoading)
        #expect(!ShopCatalogLoadState.emptyCatalog.isLoading)
        #expect(ShopCatalogLoadState.loaded(productCount: 13).hasProducts)
        #expect(!ShopCatalogLoadState.loaded(productCount: 0).hasProducts)
        #expect(!ShopCatalogLoadState.emptyCatalog.hasProducts)
    }
}
