import Foundation
import Testing
@testable import HammerAndNail

/// The layout rules as plain geometry. `TapSafetyTests` checks the real screens.
struct JobsiteLayoutTests {
    @Test func goldenNailAlwaysLandsInsideThePlayArea() {
        let area = CGRect(x: 0, y: 260, width: 375, height: 190)
        for x in [-1, 0, 0.3, 1, 2] {
            for y in [-1, 0, 0.7, 1, 2] {
                let center = JobsiteLayout.goldenNailCenter(in: area, roll: (x, y))
                let side = JobsiteLayout.goldenNailSide
                let frame = CGRect(x: center.x - side / 2, y: center.y - side / 2, width: side, height: side)
                #expect(area.contains(frame))
            }
        }
    }

    @Test func aTightPlayAreaUsesItsMiddle() {
        let center = JobsiteLayout.goldenNailCenter(in: CGRect(x: 0, y: 100, width: 300, height: 60), roll: (0, 1))
        #expect(center.y == 130)
    }

    @Test func auditFindsSmallAndOverlappingControls() {
        let good = TapTarget(name: "a", frame: CGRect(x: 0, y: 0, width: 44, height: 44))
        let neighbor = TapTarget(name: "b", frame: CGRect(x: 44, y: 0, width: 60, height: 44))
        #expect(TapTargetAudit.problems([good, neighbor]).isEmpty)
        let small = TapTarget(name: "c", frame: CGRect(x: 0, y: 100, width: 30, height: 44))
        #expect(TapTargetAudit.problems([good, small]) == ["c is only 30×44"])
        let onTop = TapTarget(name: "d", frame: CGRect(x: 20, y: 20, width: 50, height: 50))
        #expect(TapTargetAudit.problems([good, neighbor, onTop]).count == 2)
    }

    @Test func sawdustRisesWithMarks() {
        #expect(Sawdust.level(marks: 0) == 0)
        #expect(Sawdust.level(marks: AchievementID.allCases.count) == 1)
        let titles = (0...AchievementID.allCases.count).map(Sawdust.rankTitle)
        #expect(Set(titles).count == 7)
        #expect(titles.last == "Mount Sawdust")
    }

    @Test func tickerVisitsEveryHeadlineBeforeRepeating() {
        for state in [GameState.fresh(), DemoScreenshotSeed.makeState()] {
            let lines = NewsTicker.headlines(for: state)
            let shown = (0..<lines.count).map { NewsTicker.headline(at: $0, for: state) }
            #expect(Set(shown) == Set(lines))
            #expect(Set(lines).count == lines.count)
        }
    }
}
