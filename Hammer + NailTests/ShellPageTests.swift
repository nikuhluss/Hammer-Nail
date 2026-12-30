import Foundation
import Testing
import UIKit
@testable import HammerAndNail

/// Loads every page behind the tabs at phone size, for a new save and a rich one.
@MainActor
struct ShellPageTests {
    private func makeHost(_ state: GameState) -> GameViewController {
        let host = GameViewController()
        host.gameModel = GameModel(state: state)
        host.storeManager = StoreManager()
        return host
    }

    private func layOut(_ page: PageViewController) {
        page.loadViewIfNeeded()
        page.view.frame = CGRect(x: 0, y: 0, width: 390, height: 640)
        page.view.layoutIfNeeded()
        page.refresh()
        page.view.layoutIfNeeded()
    }

    private func find(_ id: String, in view: UIView) -> UIView? {
        if view.accessibilityIdentifier == id { return view }
        return view.subviews.lazy.compactMap { self.find(id, in: $0) }.first
    }

    @Test func everyPageLoadsForNewAndVeteranSaves() {
        for state in [GameState.fresh(), DemoScreenshotSeed.makeState()] {
            let host = makeHost(state)
            let pages: [PageViewController] = [
                StoreViewController(host: host),
                HousesViewController(host: host),
                StatsViewController(host: host),
                MoreViewController(host: host),
                OwnedUpgradesViewController(host: host),
            ]
            for page in pages {
                layOut(page)
                #expect(!page.view.subviews.isEmpty, "\(type(of: page)) is blank")
            }
            // Pages hold their host weakly, so keep it alive to the end.
            withExtendedLifetime(host) {}
        }
    }

    @Test func storeSwitchesSections() {
        let host = makeHost(DemoScreenshotSeed.makeState())
        let store = StoreViewController(host: host)
        for section in StoreSection.allCases {
            store.show(section)
            layOut(store)
        }
        store.show(.crew)
        layOut(store)
        #expect(find("store.buy.apprentice", in: store.view) != nil)
        withExtendedLifetime(host) {}
    }

    @Test func housesTabOffersTheNextHouseOnlyWhenThisOneIsDone() throws {
        for (state, isDone) in [(GameState.fresh(), false), (DemoScreenshotSeed.makeState(), true)] {
            let host = makeHost(state)
            let page = HousesViewController(host: host)
            layOut(page)
            #expect(try #require(find("startNextHouse", in: page.view)).isHidden == !isDone)
            withExtendedLifetime(host) {}
        }
    }

    /// Percentages were hard to read, so no label on any page may show one.
    @Test func nothingIsShownAsAPercentage() {
        func texts(in view: UIView) -> [String] {
            ([(view as? UILabel)?.text, (view as? UIButton)?.configuration?.title].compactMap { $0 })
                + view.subviews.flatMap(texts)
        }
        let host = makeHost(DemoScreenshotSeed.makeState())
        let store = StoreViewController(host: host)
        let pages: [PageViewController] = [
            store, HousesViewController(host: host), StatsViewController(host: host),
            MoreViewController(host: host), OwnedUpgradesViewController(host: host),
        ]
        for page in pages {
            layOut(page)
            #expect(texts(in: page.view).allSatisfy { !$0.contains("%") }, "\(type(of: page))")
        }
        store.show(.upgrades)
        layOut(store)
        #expect(texts(in: store.view).allSatisfy { !$0.contains("%") })
        withExtendedLifetime(host) {}
    }

    @Test func tabBarHasFourTabs() {
        let bar = ShellTabBar()
        for tab in AppTab.allCases {
            #expect(find("tab.\(tab.title.lowercased())", in: bar) != nil)
        }
        #expect(AppTab.allCases.count == 4)
    }
}
