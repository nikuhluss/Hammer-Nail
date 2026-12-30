import Testing
import UIKit
@testable import HammerAndNail

/// Builds the real screens at several sizes and proves that every visible button can be tapped:
/// big enough, not overlapping another control, and not hidden behind anything.
@MainActor
struct TapSafetyTests {
    /// Width, height, and safe area from a small home-button phone to a large iPad.
    struct Screen: CustomStringConvertible, Sendable {
        let width: CGFloat
        let height: CGFloat
        let top: CGFloat
        let bottom: CGFloat
        var description: String { "\(Int(width))×\(Int(height))" }
    }

    nonisolated static let screens = [
        Screen(width: 375, height: 667, top: 20, bottom: 0),
        Screen(width: 393, height: 852, top: 59, bottom: 34),
        Screen(width: 440, height: 956, top: 62, bottom: 34),
        Screen(width: 1024, height: 1366, top: 24, bottom: 20),
    ]

    private func makeGame(_ state: GameState, on screen: Screen) throws -> (UIWindow, GameViewController) {
        let storyboard = UIStoryboard(name: "Main", bundle: Bundle(for: GameViewController.self))
        let game = try #require(storyboard.instantiateInitialViewController() as? GameViewController)
        game.stillState = state
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: screen.width, height: screen.height))
        window.rootViewController = game
        window.isHidden = false
        let now = window.safeAreaInsets
        game.additionalSafeAreaInsets = UIEdgeInsets(
            top: max(0, screen.top - now.top), left: 0, bottom: max(0, screen.bottom - now.bottom), right: 0
        )
        window.layoutIfNeeded()
        return (window, game)
    }

    /// Visible, enabled controls that are fully inside every clipping ancestor.
    private func controls(in root: UIView) -> [UIControl] {
        var found: [UIControl] = []
        func visit(_ view: UIView, clip: CGRect) {
            guard !view.isHidden, view.alpha > 0.01, view.isUserInteractionEnabled else { return }
            let frame = view.convert(view.bounds, to: root)
            if let control = view as? UIControl {
                if control.isEnabled, clip.insetBy(dx: -0.5, dy: -0.5).contains(frame) { found.append(control) }
                return
            }
            let inner = view.clipsToBounds ? clip.intersection(frame) : clip
            view.subviews.forEach { visit($0, clip: inner) }
        }
        visit(root, clip: root.bounds)
        return found
    }

    private func name(_ control: UIControl) -> String {
        control.accessibilityIdentifier ?? control.accessibilityLabel ?? "\(type(of: control))"
    }

    private func check(_ root: UIView, _ place: String) {
        let all = controls(in: root)
        #expect(!all.isEmpty, "\(place) has no controls")
        let targets = all.map { TapTarget(name: name($0), frame: $0.convert($0.bounds, to: root)) }
        let problems = TapTargetAudit.problems(targets)
        #expect(problems.isEmpty, "\(place): \(problems.joined(separator: ", "))")

        for (control, target) in zip(all, targets) {
            // The middle and a point near each edge all have to reach the control itself.
            let area = target.frame.insetBy(dx: 6, dy: 6)
            let points = [
                CGPoint(x: area.midX, y: area.midY),
                CGPoint(x: area.minX, y: area.midY), CGPoint(x: area.maxX, y: area.midY),
                CGPoint(x: area.midX, y: area.minY), CGPoint(x: area.midX, y: area.maxY),
            ]
            for point in points {
                let hit = root.hitTest(point, with: nil)
                let blocker = hit.map { "\(type(of: $0))" } ?? "nothing"
                #expect(hit?.isDescendant(of: control) == true, "\(place): \(target.name) is blocked by \(blocker)")
            }
        }
    }

    private var states: [GameState] { [.fresh(), DemoScreenshotSeed.makeState()] }

    @Test(arguments: screens) func everyTabKeepsItsButtonsReachable(screen: Screen) throws {
        for state in states {
            let (window, game) = try makeGame(state, on: screen)
            for tab in AppTab.allCases {
                game.select(tab)
                window.layoutIfNeeded()
                check(window, "\(tab.title) on \(screen)")
            }
            for section in StoreSection.allCases {
                game.openStore(section)
                window.layoutIfNeeded()
                check(window, "Store \(section.title) on \(screen)")
            }
            window.isHidden = true
        }
    }

    /// The worst moment: a Golden Nail, a rush, a finished job, and a toast at once.
    @Test(arguments: screens) func messagesNeverBlockTheBuildScreen(screen: Screen) throws {
        let (window, game) = try makeGame(DemoScreenshotSeed.makeState(), on: screen)
        let now = Date()
        for _ in 0..<12 {
            var events = ActiveEventEngine.fresh(now: now, luckyRank: 0, roll: 0)
            events.activeNail = GoldenNailSpawn(
                spawnedAt: now, expiresAt: now.addingTimeInterval(60), rewardKind: .foremanRush, burstBuilderBucks: 0
            )
            game.gameModel.setActiveEventsForTesting(events)
            game.refreshHUD()
            game.gameModel.claimGoldenNail(now: now)
            // Rush running and the next nail already up.
            events = game.gameModel.activeEvents
            events.activeNail = GoldenNailSpawn(
                spawnedAt: now.addingTimeInterval(1), expiresAt: now.addingTimeInterval(60),
                rewardKind: .foremanRush, burstBuilderBucks: 0
            )
            game.gameModel.setActiveEventsForTesting(events)
            game.refreshHUD()
            game.announceJobCompletions([GameCatalog.jobs[8]], bucks: 1_000)
            game.showCelebration(.foremanRush(duration: 20, multiplier: 7))
            window.layoutIfNeeded()

            #expect(!game.goldenNailButton.isHidden)
            #expect(game.playArea.layoutFrame.insetBy(dx: -0.5, dy: -0.5).contains(
                CGRect(
                    x: game.goldenNailButton.center.x - 36, y: game.goldenNailButton.center.y - 36, width: 72, height: 72
                )
            ))
            check(window, "Busy Build on \(screen)")
        }
        window.isHidden = true
    }

    @Test(arguments: screens) func tappingAroundTheNailReachesTheHammer(screen: Screen) throws {
        let (window, game) = try makeGame(DemoScreenshotSeed.makeState(), on: screen)
        let area = game.playArea.layoutFrame
        #expect(area.height >= JobsiteLayout.goldenNailSide + JobsiteLayout.goldenNailMargin * 2)
        for x in [0.1, 0.5, 0.9] {
            for y in [0.1, 0.5, 0.9] {
                let point = CGPoint(x: area.minX + area.width * x, y: area.minY + area.height * y)
                #expect(window.hitTest(point, with: nil) === game.scnView, "\(point) on \(screen)")
            }
        }
        window.isHidden = true
    }

    @Test(arguments: screens) func theTreeStaysClearOfItsBarAndPanel(screen: Screen) throws {
        let (window, game) = try makeGame(DemoScreenshotSeed.makeState(), on: screen)
        let tree = SkillTreeViewController(host: game)
        window.rootViewController = tree
        window.layoutIfNeeded()
        for node in SkillTreeCatalog.nodes {
            tree.select(node.id, animated: false)
            window.layoutIfNeeded()
            let view = try #require(find("node.\(node.id.rawValue)", in: tree.view))
            let center = view.convert(CGPoint(x: view.bounds.midX, y: 33), to: window)
            #expect(window.hitTest(center, with: nil)?.isDescendant(of: view) == true, "\(node.title) is covered on \(screen)")
            for id in ["closeSkillTree", "buySkillNode"] {
                let button = try #require(find(id, in: tree.view))
                #expect(button.bounds.height >= 43.5)
            }
        }
        withExtendedLifetime(game) {}
        window.isHidden = true
    }

    private func find(_ id: String, in view: UIView) -> UIView? {
        if view.accessibilityIdentifier == id { return view }
        return view.subviews.lazy.compactMap { self.find(id, in: $0) }.first
    }
}
