import Foundation
import Testing
@testable import HammerAndNail

/// Mirrors `ci_scripts/pacing_sim.py` formulas and asserts post-tune pacing targets.
struct PacingSimulationTests {

    // MARK: - Formula parity with Python sim

    @Test func pythonSimHelperCostAnchorsMatchCatalog() {
        #expect(GameCatalog.helperCostGrowth == 1.15)
        #expect(GameCatalog.helperCost(id: "apprentice", owned: 0) == 60)
        #expect(GameCatalog.helperCost(id: "apprentice", owned: 1) == Int((60.0 * 1.15).rounded()))
        #expect(GameCatalog.helperCost(id: "apprentice", owned: 10) == Int((60.0 * pow(1.15, 10)).rounded()))
    }

    @Test func pythonSimRenovationBlueprintMathMatches() {
        let earned = GameCatalog.blueprintsEarnedForRenovation(
            currentJobIndex: GameCatalog.jobs.count,
            runNailsHammered: 3_000_000
        )
        // fromJobs = 13/2 = 6, workOrders = 0, nailTier = floor(sqrt(30)) = 5 → 11
        #expect(earned == 11)
        #expect(abs(GameCatalog.blueprintMultiplier(blueprints: 5) - 1.5) < 0.0001)
    }

    @Test func workOrderBasesMatchPacingTune() {
        #expect(GameCatalog.workOrderBaseNails == 150_000)
        #expect(GameCatalog.workOrderBaseReward == 110_000)
        let first = GameCatalog.workOrder(number: 1)
        #expect(first.nailsRequired == 150_000)
        #expect(first.builderBucksReward == 110_000)
    }

    // MARK: - Reveal timing

    @Test func perksTabHiddenUntilBlueprintsMatter() {
        let fresh = GameState.fresh()
        #expect(!ProgressionReveal.showsPerksTab(state: fresh, canRenovate: false))

        var ready = GameState.fresh()
        ready.currentJobIndex = GameCatalog.jobs.count
        ready.runNailsHammered = 1_000_000
        let model = GameModel(state: ready)
        #expect(model.canRenovate)
        #expect(ProgressionReveal.showsPerksTab(state: model.state, canRenovate: true))
    }

    @Test func helperUnlockCadenceGatesLateCrew() {
        var state = GameState.fresh()
        #expect(ProgressionReveal.isHelperUnlocked(id: "apprentice", state: state))
        #expect(!ProgressionReveal.isHelperUnlocked(id: "nailgun", state: state))
        #expect(!ProgressionReveal.isHelperUnlocked(id: "crane", state: state))

        state.currentJobIndex = 2
        #expect(ProgressionReveal.isHelperUnlocked(id: "nailgun", state: state))

        state.helperCounts["apprentice"] = 1
        state.currentJobIndex = 0
        #expect(ProgressionReveal.isHelperUnlocked(id: "nailgun", state: state)) // chain unlock
    }

    @Test func goldenNailWaitsForBirdhouseOrCrew() {
        let fresh = GameState.fresh()
        #expect(!ProgressionReveal.goldenNailUnlocked(state: fresh))

        var bird = GameState.fresh()
        bird.currentJobIndex = 2
        #expect(ProgressionReveal.goldenNailUnlocked(state: bird))

        var crew = GameState.fresh()
        crew.helperCounts["apprentice"] = 1
        #expect(ProgressionReveal.goldenNailUnlocked(state: crew))
    }

    @Test func buyHelperRejectsLockedCrew() {
        var state = GameState.fresh()
        state.builderBucks = 1_000_000
        let model = GameModel(state: state)
        #expect(!model.buyHelper(id: "crane").success)
        #expect(model.state.helperCounts["crane"] == 0)
    }

    // MARK: - Headless greedy sim pacing targets

    @Test func greedySimReachesCabinInPrestigeWindow() {
        let report = PacingHeadlessSim.run(
            tapRate: 4,
            activeDuty: 0.55,
            dt: 0.25,
            maxSeconds: 3.5 * 3600
        )
        #expect(report.cabinSeconds != nil, "Cabin should complete within sim cap")
        let cabinMin = (report.cabinSeconds ?? 0) / 60
        // First prestige band: 30–60 minutes of mixed active/idle play.
        #expect(cabinMin >= 30)
        #expect(cabinMin <= 60)

        if let reno = report.firstRenovationSeconds {
            let renoMin = reno / 60
            #expect(renoMin >= 30)
            #expect(renoMin <= 65)
            #expect(abs(reno - (report.cabinSeconds ?? reno)) < 5)
        }

        #expect(report.earlyTapShare >= 0.55, "Clicks should dominate the first 5 minutes")
        #expect(report.pictureSeconds <= 20)
        #expect(report.birdhouseSeconds >= 45)
        #expect(report.birdhouseSeconds <= 180)
    }

    // MARK: - Save compatibility

    @Test func existingSaveLoadsAfterPacingTuneWithoutKeyChanges() throws {
        // Mid-run TestFlight-shaped save: owned helpers/handles keep levels; new costs apply to next buys only.
        var legacy = GameState.fresh()
        legacy.schemaVersion = GameState.currentSchemaVersion
        legacy.builderBucks = 12_500
        legacy.handleTier = 3
        legacy.helperCounts["apprentice"] = 8
        legacy.helperCounts["nailgun"] = 3
        legacy.currentJobIndex = 7
        legacy.currentJobProgress = 1_000
        legacy.totalNailsHammered = 80_000
        legacy.runNailsHammered = 80_000

        let model = GameModel(state: legacy)
        #expect(model.state.handleTier == 3)
        #expect(model.state.helperCounts["apprentice"] == 8)
        #expect(model.state.helperCounts["nailgun"] == 3)
        #expect(model.state.currentJobIndex == 7)
        #expect(model.state.currentJobProgress == 1_000)
        #expect(model.nailsPerHit == GameCatalog.handle(at: 3).nailsPerHit)
        #expect(model.helperCost(id: "apprentice") == GameCatalog.helperCost(id: "apprentice", owned: 8))

        // Round-trip through persistence still uses the same keys.
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("pacing-save-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }
        let data = try JSONEncoder().encode(model.state)
        try data.write(to: url)
        let decoded = try JSONDecoder().decode(GameState.self, from: Data(contentsOf: url))
        let reloaded = GameState.migrated(from: decoded)
        #expect(reloaded.helperCounts["apprentice"] == 8)
        #expect(reloaded.handleTier == 3)
        #expect(reloaded.builderBucks == 12_500)
    }
}

// MARK: - Compact Swift twin of ci_scripts/pacing_sim.py

enum PacingHeadlessSim {
    struct Report {
        var pictureSeconds: Double = 0
        var birdhouseSeconds: Double = 0
        var cabinSeconds: Double?
        var firstRenovationSeconds: Double?
        var earlyTapShare: Double = 0
        var tapShare: Double = 0
    }

    static func run(
        tapRate: Double,
        activeDuty: Double,
        dt: Double,
        maxSeconds: Double
    ) -> Report {
        var t = 0.0
        var bb = 0
        var jobIndex = 0
        var jobProgress = 0
        var handleTier = 0
        var helpers = Dictionary(uniqueKeysWithValues: GameCatalog.helpers.map { ($0.id, 0) })
        var synergies = Set<String>()
        var runNails = 0
        var totalBlueprints = 0
        var nailRemainder = 0.0
        var tapNails = 0
        var idleNails = 0
        var earlyTap = 0
        var earlyIdle = 0
        var rushUntil = -1.0
        var nextGolden = Phase3Catalog.goldenNailInterval(luckyRank: 0, roll: 0.45)
        var goldenClaims = 0
        var jobFirst: [String: Double] = [:]
        var renoAt: Double?
        var report = Report()

        func bpMult() -> Double { GameCatalog.blueprintMultiplier(blueprints: totalBlueprints) }
        func rushMult() -> Double { t < rushUntil ? Phase3Catalog.foremanRushMultiplier : 1 }
        func helperNPS(_ id: String) -> Double {
            guard let def = GameCatalog.helper(id: id) else { return 0 }
            let owned = helpers[id] ?? 0
            var rate = Double(owned) * def.nailsPerSecond * GameCatalog.crewMilestoneMultiplier(owned: owned)
            if id == "framing", synergies.contains(CrewSynergyID.apprenticeFraming.rawValue) {
                rate *= 1 + Double(helpers["apprentice"] ?? 0) * Phase3Catalog.apprenticeFramingBonusPerApprentice
            }
            if id == "crane", synergies.contains(CrewSynergyID.pneumaticCrane.rawValue) {
                rate *= 1 + Double(helpers["pneumatic"] ?? 0) * Phase3Catalog.pneumaticCraneBonusPerRig
            }
            return rate
        }
        func npsBefore() -> Double {
            GameCatalog.helpers.reduce(0.0) { $0 + helperNPS($1.id) } * bpMult()
        }
        func nps() -> Double { npsBefore() * rushMult() }
        func nailsPerHit() -> Int {
            max(1, Int((Double(GameCatalog.handle(at: handleTier).nailsPerHit) * bpMult() * rushMult()).rounded()))
        }
        func tapAssist() -> Int {
            guard synergies.contains(CrewSynergyID.nailgunTapAssist.rawValue) else { return 0 }
            return max(0, Int((npsBefore() * Phase3Catalog.nailgunTapIdleFraction).rounded()))
        }
        func activeJob() -> JobDefinition {
            GameCatalog.activeJob(at: jobIndex)!
        }
        func helperCost(_ id: String, owned: Int) -> Int {
            let base = GameCatalog.helperCost(id: id, owned: owned)
            return base
        }
        func apply(_ amount: Int, source: String) {
            guard amount > 0 else { return }
            var remaining = amount
            runNails += amount
            if source == "tap" {
                tapNails += amount
                if t < 300 { earlyTap += amount }
            } else {
                idleNails += amount
                if t < 300 { earlyIdle += amount }
            }
            while remaining > 0 {
                let job = activeJob()
                let needed = job.nailsRequired - jobProgress
                if remaining < needed {
                    jobProgress += remaining
                    remaining = 0
                } else {
                    remaining -= needed
                    bb += job.builderBucksReward
                    jobIndex += 1
                    jobProgress = 0
                    if jobFirst[job.id] == nil {
                        jobFirst[job.id] = t
                    }
                    buyLoop()
                }
            }
        }
        func buyLoop() {
            for _ in 0..<200 {
                guard let choice = bestBuy() else { break }
                if bb < choice.cost { break }
                bb -= choice.cost
                choice.apply()
            }
        }
        struct Choice {
            let value: Double
            let priority: Int
            let cost: Int
            let apply: () -> Void
        }
        func bestBuy() -> Choice? {
            var cands: [Choice] = []
            if handleTier + 1 < GameCatalog.handles.count {
                let next = GameCatalog.handles[handleTier + 1]
                if bb >= next.cost {
                    let delta = next.nailsPerHit - GameCatalog.handles[handleTier].nailsPerHit
                    let value = (Double(delta) * tapRate * activeDuty * bpMult()) / Double(max(1, next.cost))
                    let tier = handleTier
                    cands.append(Choice(value: value, priority: 0, cost: next.cost, apply: { handleTier = tier + 1 }))
                }
            }
            for helper in GameCatalog.helpers {
                guard ProgressionReveal.isHelperUnlocked(
                    id: helper.id,
                    state: unlockedProbe(helpers: helpers, jobIndex: jobIndex)
                ) else { continue }
                let owned = helpers[helper.id] ?? 0
                let cost = helperCost(helper.id, owned: owned)
                guard bb >= cost else { continue }
                let before = helperNPS(helper.id)
                helpers[helper.id] = owned + 1
                let after = helperNPS(helper.id)
                helpers[helper.id] = owned
                let value = ((after - before) * bpMult()) / Double(max(1, cost))
                cands.append(Choice(value: value, priority: owned == 0 ? 1 : 2, cost: cost, apply: {
                    helpers[helper.id] = (helpers[helper.id] ?? 0) + 1
                }))
            }
            for synergy in Phase3Catalog.crewSynergies {
                guard !synergies.contains(synergy.id.rawValue) else { continue }
                guard synergy.prerequisites.allSatisfy({ (helpers[$0.helperID] ?? 0) >= $0.ownedRequired }) else { continue }
                guard bb >= synergy.cost else { continue }
                var value = 50.0 / Double(max(1, synergy.cost))
                if synergy.id == .nailgunTapAssist {
                    value = (npsBefore() * Phase3Catalog.nailgunTapIdleFraction * tapRate * activeDuty)
                        / Double(max(1, synergy.cost))
                }
                cands.append(Choice(value: value, priority: 3, cost: synergy.cost, apply: {
                    synergies.insert(synergy.id.rawValue)
                }))
            }
            return cands.min(by: {
                if $0.value != $1.value { return $0.value > $1.value }
                if $0.priority != $1.priority { return $0.priority < $1.priority }
                return $0.cost < $1.cost
            })
        }
        func maybeRenovate() {
            let earned = GameCatalog.blueprintsEarnedForRenovation(
                currentJobIndex: jobIndex,
                runNailsHammered: runNails
            )
            guard earned > 0 else { return }
            let ratio = GameCatalog.blueprintMultiplier(blueprints: totalBlueprints + earned)
                / GameCatalog.blueprintMultiplier(blueprints: totalBlueprints)
            guard ratio >= 1.9 else { return }
            totalBlueprints += earned
            bb = 0
            jobIndex = 0
            jobProgress = 0
            runNails = 0
            for key in helpers.keys { helpers[key] = 0 }
            nailRemainder = 0
            if renoAt == nil { renoAt = t }
        }

        while t < maxSeconds {
            let active = (t.truncatingRemainder(dividingBy: 10)) < (10 * activeDuty)
            let rate = nps()
            if rate > 0 {
                nailRemainder += rate * dt
                let whole = Int(nailRemainder)
                if whole > 0 {
                    nailRemainder -= Double(whole)
                    apply(whole, source: "idle")
                }
            }
            if active {
                let taps = Int((tapRate * dt).rounded())
                if taps > 0 {
                    apply((nailsPerHit() + tapAssist()) * taps, source: "tap")
                }
            }
            if ProgressionReveal.goldenNailUnlocked(
                state: unlockedProbe(helpers: helpers, jobIndex: jobIndex)
            ), t >= nextGolden {
                let reward = activeJob().builderBucksReward
                if goldenClaims % 2 == 0 {
                    rushUntil = t + Phase3Catalog.foremanRushBaseDuration
                } else {
                    bb += Phase3Catalog.goldenNailBurstAmount(jobReward: reward)
                }
                goldenClaims += 1
                nextGolden = t + Phase3Catalog.goldenNailInterval(luckyRank: 0, roll: 0.5)
                buyLoop()
            }
            buyLoop()
            maybeRenovate()
            t += dt
            if renoAt != nil, t > (renoAt ?? 0) + 60 { break }
        }

        report.pictureSeconds = jobFirst["picture"] ?? 0
        report.birdhouseSeconds = jobFirst["birdhouse"] ?? 0
        report.cabinSeconds = jobFirst["cabin"]
        report.firstRenovationSeconds = renoAt
        let earlyTotal = max(1, earlyTap + earlyIdle)
        report.earlyTapShare = Double(earlyTap) / Double(earlyTotal)
        let total = max(1, tapNails + idleNails)
        report.tapShare = Double(tapNails) / Double(total)
        return report
    }

    private static func unlockedProbe(helpers: [String: Int], jobIndex: Int) -> GameState {
        var state = GameState.fresh()
        state.helperCounts = helpers
        state.currentJobIndex = jobIndex
        return state
    }
}
