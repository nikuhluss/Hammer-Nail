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
                SpecialViewController(host: host),
                StatsViewController(host: host),
                MoreViewController(host: host),
                SkillTreeViewController(host: host),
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

    @Test func specialOffersRenovationWhenReady() {
        let host = makeHost(DemoScreenshotSeed.makeState())
        let special = SpecialViewController(host: host)
        layOut(special)
        #expect(find("renovationReviewButton", in: special.view) != nil)
        #expect(find("openSkillTree", in: special.view) != nil)
        withExtendedLifetime(host) {}
    }

    @Test func tabBarHasFiveTabs() {
        let bar = ShellTabBar()
        for tab in AppTab.allCases {
            #expect(find("tab.\(tab.title.lowercased())", in: bar) != nil)
        }
        #expect(AppTab.allCases.count == 5)
    }

    @Test func treeDrawsEveryNodeInsideTheCanvas() {
        let canvas = CGRect(origin: .zero, size: SkillTreeViewController.layout.size)
        for node in SkillTreeCatalog.nodes {
            #expect(canvas.insetBy(dx: 60, dy: 60).contains(SkillTreeViewController.point(for: node)), "\(node.title)")
        }
    }
}
