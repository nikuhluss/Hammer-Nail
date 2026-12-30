import Foundation
import Testing
@testable import HammerAndNail

/// Plays the real `GameModel` like an attentive player: 4 taps/s for 40 s, 20 s idle, best value per Builder Buck,
/// renovating when the game itself says it is a great time.
final class PacingSimulation {
    private enum Purchase {
        case helper(String)
        case upgrade(StoreUpgradeItem)
    }

    private struct Option {
        let score: Double
        let cost: Int
        let purchase: Purchase
    }

    let model: GameModel
    private let start = Date(timeIntervalSinceReferenceDate: 800_000_000)
    private var now: Date
    private let tapsPerSecond = 4.0
    private let activeSeconds = 40
    private let idleSeconds = 20

    private(set) var t = 0
    private(set) var first: [String: Int] = [:]
    private(set) var purchaseTimes: [Int] = []
    private(set) var renovations: [(time: Int, blueprints: Int)] = []
    private(set) var tapShares: [Double] = []

    private var tapRemainder = 0.0
    private var rushAccumulator = 0.0
    private var minuteTap = 0
    private var minuteIdle = 0

    init() {
        let begin = Date(timeIntervalSinceReferenceDate: 800_000_000)
        now = begin
        model = GameModel(state: .fresh(now: begin), now: begin)
        model.clock = { [unowned self] in self.now }
    }

    private var duty: Double { Double(activeSeconds) / Double(activeSeconds + idleSeconds) }

    private func mark(_ key: String) {
        if first[key] == nil { first[key] = t }
    }

    private func apply(_ result: HammerResult, tapped: Bool) {
        if tapped { minuteTap += result.nailsAdded } else { minuteIdle += result.nailsAdded }
        for job in result.jobsCompleted {
            if let index = GameCatalog.jobs.firstIndex(where: { $0.id == job.id }) { mark("job\(index)") }
        }
        if !result.jobsCompleted.isEmpty { model.grantPendingCosmeticsAndAchievements() }
    }

    // MARK: Strategy

    private func value(_ state: GameState) -> Double {
        let probe = GameModel(state: state, now: start)
        return probe.nailsPerSecond + Double(probe.nailsPerHit) * tapsPerSecond * duty
    }

    private func options() -> [Option] {
        let state = model.state
        let current = value(state)
        var out: [Option] = []

        for helper in GameCatalog.helpers {
            let owned = state.helperCounts[helper.id] ?? 0
            let cost = model.helperCost(id: helper.id)
            var s = state
            s.helperCounts[helper.id] = owned + 1
            let score = (value(s) - current) / Double(cost)
            out.append(Option(score: score, cost: cost, purchase: .helper(helper.id)))
        }

        for item in model.availableUpgrades {
            var s = state
            switch item {
            case .handle: s.handleTier += 1
            case .upgrade(let upgrade): s.ownedUpgradeIDs.append(upgrade.id)
            }
            var gain = value(s) - current
            // Golden Nail upgrades don't raise steady output, so treat them as a small treat.
            if gain <= 0 { gain = current * 0.01 }
            let cost = model.price(of: item)
            out.append(Option(score: gain / Double(cost), cost: cost, purchase: .upgrade(item)))
        }

        return out.sorted { $0.score != $1.score ? $0.score > $1.score : $0.cost < $1.cost }
    }

    private func buy() {
        while true {
            let wallet = model.state.builderBucks
            let opts = options()
            guard var best = opts.first else { return }
            if best.cost > wallet {
                if Double(best.cost - wallet) / max(1e-9, value(model.state)) < 15 { return }
                let floor = best.score * 0.25
                guard let fallback = opts.first(where: { $0.cost <= wallet && $0.score >= floor }) else { return }
                best = fallback
            }
            let result: PurchaseResult
            switch best.purchase {
            case .helper(let id):
                result = model.buyHelper(id: id)
                mark(id)
            case .upgrade(let item):
                result = model.buy(item)
                mark(item.id)
            }
            guard result.success else { return }
            purchaseTimes.append(t)
        }
    }

    private func renovate() {
        let result = model.performBlueprintRenovation()
        renovations.append((t, result.blueprintsEarned))
        let order: [BlueprintPerkID] = [.crewDiscount, .starterToolbox, .luckyJobsite, .perfectStrike, .offlineCrew]
        while true {
            let choices = order.enumerated().compactMap { index, id -> (Int, Int, BlueprintPerkID)? in
                guard let cost = Phase3Catalog.perkRankCost(id: id, nextRank: model.blueprintPerkRank(id) + 1) else {
                    return nil
                }
                return (cost, index, id)
            }
            guard let pick = choices.min(by: { ($0.0, $0.1) < ($1.0, $1.1) }),
                  model.buyBlueprintPerkRank(pick.2).success else { break }
            mark("perk.\(pick.2.rawValue)")
        }
        buy()
    }

    // MARK: Loop

    @discardableResult
    func play(runs: Int = 2, limit: Int = 3 * 3600) -> PacingSimulation {
        while t < limit {
            now = start.addingTimeInterval(Double(t))
            let rushing = model.foremanRushMultiplier
            let idle = model.nailsPerSecond / rushing

            if ProgressionReveal.goldenNailUnlocked(state: model.state), now >= model.activeEvents.nextSpawnAt {
                rushAccumulator += Phase3Catalog.foremanRushChance
                let isRush = rushAccumulator >= 1 - 1e-9
                if isRush { rushAccumulator -= 1 }
                if model.updateActiveEvents(now: now, intervalRoll: 0.5, rewardRoll: isRush ? 0 : 1) != nil {
                    mark("golden")
                    if case .builderBucksBurst = model.claimGoldenNail(now: now) { buy() }
                }
            }

            apply(model.tick(delta: 1), tapped: false)

            if t % (activeSeconds + idleSeconds) < activeSeconds || idle == 0 {
                tapRemainder += tapsPerSecond
                let taps = Int(tapRemainder)
                tapRemainder -= Double(taps)
                apply(model.hammer(times: taps), tapped: true)
            }

            if t % 60 == 59 {
                tapShares.append(Double(minuteTap) / Double(max(1, minuteTap + minuteIdle)))
                minuteTap = 0
                minuteIdle = 0
            }
            buy()
            t += 1
            if let summary = RenovationSummary.make(from: model), summary.timingHint.kind == .strong {
                renovate()
                if renovations.count >= runs { break }
            }
        }
        return self
    }

    /// Waits between purchase moments in the first run, including the wait before renovation.
    var firstRunGaps: [(start: Int, length: Int)] {
        guard let end = renovations.first?.time else { return [] }
        let times = [0] + Array(Set(purchaseTimes.filter { $0 < end - 1 })).sorted() + [end]
        return zip(times, times.dropFirst()).map { (start: $0, length: $1 - $0) }
    }
}

struct PacingSimulationTests {
    /// One shared playthrough keeps the suite quick.
    nonisolated(unsafe) private static let sim = PacingSimulation().play()
    private var sim: PacingSimulation { Self.sim }

    @Test func firstRenovationIsWorthItWithinTheFirstHour() throws {
        try #require(sim.renovations.count == 2)
        let first = sim.renovations[0]
        #expect((25 * 60...60 * 60).contains(first.time), "first renovation at \(first.time)s")
        #expect(GameCatalog.blueprintMultiplier(blueprints: first.blueprints) >= 1.45)
        #expect(sim.first.keys.contains { $0.hasPrefix("perk.") })
    }

    @Test func firstPurchasesComeInTheFirstMinutes() throws {
        #expect(try #require(sim.first["apprentice"]) <= 10)
        #expect(try #require(sim.first["handle.worn"]) <= 60)
        #expect(try #require(sim.first["nailgun"]) <= 2 * 60)
        #expect(try #require(sim.first["framing"]) <= 6 * 60)
        #expect(try #require(sim.first["golden"]) <= 5 * 60)
    }

    /// The Cookie Clicker staircase: each helper arrives in order, spaced out over the run.
    @Test func helpersArriveOneAtATime() throws {
        let times = GameCatalog.helpers.compactMap { sim.first[$0.id] }
        #expect(times == times.sorted())
        #expect(times.count >= 6)
    }

    @Test func purchasesStayFrequent() throws {
        let gaps = sim.firstRunGaps
        try #require(gaps.count > 40)
        let early = try #require(gaps.filter { $0.start < 600 }.max { $0.length < $1.length })
        let late = try #require(gaps.filter { $0.start >= 600 }.max { $0.length < $1.length })
        #expect(early.length < 60, "\(early.length)s gap starting at \(early.start)s")
        #expect(late.length < 150, "\(late.length)s gap starting at \(late.start)s")
    }

    @Test func tapsLeadEarlyAndIdleLeadsLate() throws {
        try #require(sim.tapShares.count > 20)
        #expect(sim.tapShares[0] > 0.6)
        let late = sim.tapShares[15..<20].reduce(0, +) / 5
        #expect(late < 0.5)
        #expect(late > 0.03)
    }

    @Test func upgradesAreASteadyPartOfTheFirstRun() throws {
        let bought = sim.first.keys.filter { UpgradeCatalog.upgrade(id: $0) != nil }
        #expect(bought.count >= 12)
        #expect(try #require(bought.compactMap { sim.first[$0] }.min()) <= 3 * 60)
    }
}
