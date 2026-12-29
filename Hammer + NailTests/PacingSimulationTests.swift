import Foundation
import Testing
@testable import HammerAndNail

/// Plays the real `GameModel` with the same strategy as `ci_scripts/pacing_sim.py`:
/// 4 taps/s for 40 s, 20 s idle, 25% perfect strikes, best value per Builder Buck.
final class PacingSimulation {
    private enum Purchase {
        case handle
        case helper(String)
        case synergy(CrewSynergyID)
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
    private var perfectRemainder = 0.0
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

    private var perfectRate: Double {
        min(1, 0.25 * model.perfectStrikeWindowDuration / PerfectStrikeTiming.windowDuration)
    }

    private func mark(_ key: String) {
        if first[key] == nil { first[key] = t }
    }

    private func apply(_ result: HammerResult, tapped: Bool) {
        if tapped { minuteTap += result.nailsAdded } else { minuteIdle += result.nailsAdded }
        for job in result.jobsCompleted {
            if let index = GameCatalog.jobs.firstIndex(where: { $0.id == job.id }) { mark("job\(index)") }
        }
        if result.builderBucksEarned > 0 { buy() }
    }

    // MARK: Strategy

    private func value(_ state: GameState) -> Double {
        let probe = GameModel(state: state, now: start)
        let hit = probe.nailsPerHit
        let bonus = PerfectStrikeTiming.bonusNails(for: hit, bonusFraction: probe.perfectStrikeBonusFraction)
        let perTap = Double(hit + probe.tapAssistBonusNails) + perfectRate * Double(bonus)
        return probe.nailsPerSecond + perTap * tapsPerSecond * duty
    }

    private func options() -> [Option] {
        let state = model.state
        let current = value(state)
        var out: [Option] = []

        if let next = model.nextHandle {
            var s = state
            s.handleTier += 1
            out.append(Option(score: (value(s) - current) / Double(next.cost), cost: next.cost, purchase: .handle))
        }

        let discount = Phase3Catalog.crewDiscountMultiplier(rank: model.blueprintPerkRank(.crewDiscount))
        for helper in GameCatalog.helpers {
            let owned = state.helperCounts[helper.id] ?? 0
            let cost = model.helperCost(id: helper.id)
            var s = state
            s.helperCounts[helper.id] = owned + 1
            var score = (value(s) - current) / Double(cost)
            if let milestone = GameCatalog.nextCrewMilestone(owned: owned), milestone.ownedRequired - owned > 1 {
                var total = 0
                for o in owned..<milestone.ownedRequired {
                    total += max(1, Int((Double(GameCatalog.helperCost(id: helper.id, owned: o)) * discount).rounded()))
                }
                s.helperCounts[helper.id] = milestone.ownedRequired
                score = max(score, (value(s) - current) / Double(total))
            }
            out.append(Option(score: score, cost: cost, purchase: .helper(helper.id)))
        }

        for synergy in Phase3Catalog.crewSynergies where !model.hasSynergy(synergy.id) {
            guard synergy.prerequisites.allSatisfy({ (state.helperCounts[$0.helperID] ?? 0) >= $0.ownedRequired }) else {
                continue
            }
            var s = state
            s.unlockedSynergies.append(synergy.id.rawValue)
            var gain = value(s) - current
            if synergy.id == .nailgunTapAssist { gain *= 1.5 }
            out.append(Option(score: gain / Double(synergy.cost), cost: synergy.cost, purchase: .synergy(synergy.id)))
        }

        return out.sorted { $0.score != $1.score ? $0.score > $1.score : $0.cost < $1.cost }
    }

    private func buy() {
        while let job = model.currentJob {
            let wallet = model.state.builderBucks
            let opts = options()
            guard var best = opts.first else { return }
            if best.cost > wallet {
                let income = value(model.state) * Double(job.builderBucksReward) / Double(job.nailsRequired)
                if Double(best.cost - wallet) / max(1e-9, income) < 15 { return }
                let floor = best.score * 0.25
                guard let fallback = opts.first(where: { $0.cost <= wallet && $0.score >= floor }) else { return }
                best = fallback
            }
            let result: PurchaseResult
            switch best.purchase {
            case .handle:
                result = model.buyNextHandle()
                mark("handle\(model.state.handleTier)")
            case .helper(let id):
                result = model.buyHelper(id: id)
                mark(id)
            case .synergy(let id):
                result = model.buyCrewSynergy(id)
                mark(id.rawValue)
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
            let assist = model.tapAssistBonusNails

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
                perfectRemainder += Double(taps) * perfectRate
                let perfects = Int(perfectRemainder)
                perfectRemainder -= Double(perfects)
                let bonus = PerfectStrikeTiming.bonusNails(
                    for: model.nailsPerHit, bonusFraction: model.perfectStrikeBonusFraction
                )
                apply(model.hammer(times: taps, extraNails: taps * assist + perfects * bonus), tapped: true)
            }

            if t % 60 == 59 {
                tapShares.append(Double(minuteTap) / Double(max(1, minuteTap + minuteIdle)))
                minuteTap = 0
                minuteIdle = 0
            }
            t += 1
            if model.canRenovate {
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

    @Test func firstRenovationLandsInTargetWindowAndDoublesProduction() throws {
        try #require(sim.renovations.count == 2)
        let first = sim.renovations[0]
        #expect((30 * 60...60 * 60).contains(first.time), "first renovation at \(first.time)s")
        #expect(GameCatalog.blueprintMultiplier(blueprints: first.blueprints) >= 2.0)
        let second = sim.renovations[1].time - first.time
        #expect(Double(second) < Double(first.time) * 0.6, "second run took \(second)s")
        for perk in BlueprintPerkID.allCases {
            #expect(sim.first["perk.\(perk.rawValue)"] == first.time)
        }
    }

    @Test func earlyGameUnlocksArriveQuickly() throws {
        #expect(try #require(sim.first["handle1"]) <= 15)
        #expect(try #require(sim.first["apprentice"]) <= 90)
        let golden = try #require(sim.first["golden"])
        #expect(golden >= (try #require(sim.first["job2"])))
        #expect(golden <= 4 * 60)
        #expect(try #require(sim.first["nailgun"]) <= 6 * 60)
        #expect(try #require(sim.first["nailgunTapAssist"]) <= 10 * 60)
        #expect(try #require(sim.first["crane"]) <= 25 * 60)
    }

    @Test func purchasesStayFrequent() throws {
        let gaps = sim.firstRunGaps
        try #require(gaps.count > 25)
        let early = try #require(gaps.filter { $0.start < 600 }.max { $0.length < $1.length })
        let late = try #require(gaps.filter { $0.start >= 600 }.max { $0.length < $1.length })
        #expect(early.length < 90, "\(early.length)s gap starting at \(early.start)s")
        #expect(late.length < 180, "\(late.length)s gap starting at \(late.start)s")
        let median = gaps.map(\.length).sorted()[gaps.count / 2]
        #expect(median <= 75)
    }

    @Test func tapsLeadEarlyAndIdleLeadsLate() throws {
        try #require(sim.tapShares.count > 30)
        #expect(sim.tapShares[0] > 0.8)
        let late = sim.tapShares[20..<30].reduce(0, +) / 10
        #expect(late < 0.4)
        #expect(late > 0.05)
    }

    @Test func lateJobsTakeLongerThanMidJobs() throws {
        func duration(_ i: Int) throws -> Int {
            try #require(sim.first["job\(i)"]) - #require(sim.first["job\(i - 1)"])
        }
        #expect(try duration(12) > duration(8))
        #expect(try duration(10) > duration(8))
    }

    /// Keep in step with SHARED_CHECKPOINTS in ci_scripts/pacing_sim.py.
    @Test func matchesPythonSimulation() throws {
        for (key, expected) in [("job3", 83), ("job8", 810), ("job12", 2317)] {
            let actual = try #require(sim.first[key])
            let tolerance = max(5, Double(expected) * 0.1)
            #expect(abs(Double(actual - expected)) <= tolerance, "\(key): \(actual)s vs \(expected)s")
        }
    }
}
