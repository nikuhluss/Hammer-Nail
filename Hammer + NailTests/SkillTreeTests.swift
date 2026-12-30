import Foundation
import Testing
@testable import HammerAndNail

struct SkillTreeTests {
    private func veteran(blueprints: Int = 500, nodes: [SkillNodeID] = [], ranks: [BlueprintPerkID] = []) -> GameModel {
        var state = GameState.fresh()
        state.renovationCount = 1
        state.blueprints = blueprints
        state.totalBlueprintsEarned = blueprints
        state.unlockedSkillNodeIDs = nodes.map(\.rawValue)
        for perk in ranks { state.blueprintPerkRanks[perk.rawValue] = 1 }
        return GameModel(state: state)
    }

    // MARK: - Graph

    @Test func everyNodeIsDefinedOnceAndReachableFromTheRoot() {
        #expect(SkillTreeCatalog.nodes.count == SkillNodeID.allCases.count)
        #expect(Set(SkillTreeCatalog.nodes.map(\.id)) == Set(SkillNodeID.allCases))
        #expect(SkillTreeCatalog.nodes.filter(\.parentIDs.isEmpty).map(\.id) == [.legacy])

        var reached: Set<SkillNodeID> = [.legacy]
        var frontier: [SkillNodeID] = [.legacy]
        while let id = frontier.popLast() {
            for child in SkillTreeCatalog.children(of: id) where reached.insert(child.id).inserted {
                frontier.append(child.id)
            }
        }
        #expect(reached.count == SkillNodeID.allCases.count)
    }

    @Test func graphHasNoCycles() {
        // Every parent is listed before its children, which rules cycles out.
        var seen: Set<SkillNodeID> = []
        var waiting = SkillTreeCatalog.nodes
        while !waiting.isEmpty {
            let ready = waiting.filter { $0.parentIDs.allSatisfy(seen.contains) }
            guard !ready.isEmpty else {
                Issue.record("Cycle among \(waiting.map(\.id))")
                return
            }
            seen.formUnion(ready.map(\.id))
            waiting.removeAll { seen.contains($0.id) }
        }
    }

    @Test func nodesDoNotOverlapOnTheCanvas() {
        let nodes = SkillTreeCatalog.nodes
        for (index, a) in nodes.enumerated() {
            for b in nodes[(index + 1)...] {
                let distance = hypot(a.position.x - b.position.x, a.position.y - b.position.y)
                #expect(distance >= 100, "\(a.id) and \(b.id) are \(distance) apart")
            }
        }
    }

    @Test func everyRankedPerkHasOneNode() {
        #expect(Set(SkillTreeCatalog.nodes.compactMap(\.perk)) == Set(BlueprintPerkID.allCases))
        #expect(SkillTreeCatalog.nodes.compactMap(\.perk).count == BlueprintPerkID.allCases.count)
    }

    // MARK: - Status

    @Test func treeIsClosedUntilTheFirstRenovation() {
        let model = GameModel()
        for node in SkillTreeCatalog.nodes {
            #expect(SkillTreeCatalog.status(node.id, in: model.state) == .locked)
            #expect(!model.buySkillNode(node.id).success)
        }
    }

    @Test func statusFollowsParentsAndWallet() {
        let model = veteran(blueprints: 3)
        #expect(SkillTreeCatalog.status(.legacy, in: model.state) == .purchased)
        #expect(SkillTreeCatalog.status(.perfectStrike, in: model.state) == .available)
        #expect(SkillTreeCatalog.status(.powerSwings, in: model.state) == .locked)
        #expect(!model.buySkillNode(.powerSwings).success)

        #expect(model.buySkillNode(.perfectStrike).success)
        #expect(model.state.blueprints == 2)
        #expect(SkillTreeCatalog.status(.powerSwings, in: model.state) == .tooExpensive)
        #expect(!model.buySkillNode(.powerSwings).success)
        #expect(model.state.blueprints == 2)
    }

    @Test func buyingANodeSpendsItsPriceOnce() {
        let model = veteran(blueprints: 20, ranks: [.perfectStrike])
        #expect(model.buySkillNode(.powerSwings).success)
        #expect(model.state.blueprints == 17)
        #expect(!model.buySkillNode(.powerSwings).success)
        #expect(model.state.blueprints == 17)
        #expect(SkillTreeCatalog.status(.powerSwings, in: model.state) == .purchased)
        // Spending never lowers the lifetime bonus.
        #expect(model.state.totalBlueprintsEarned == 20)
    }

    @Test func theWholeTreeCanBeBought() {
        let model = veteran(blueprints: 5_000)
        var bought = true
        while bought {
            bought = false
            for node in SkillTreeCatalog.nodes where model.buySkillNode(node.id).success { bought = true }
        }
        for node in SkillTreeCatalog.nodes {
            #expect(SkillTreeCatalog.status(node.id, in: model.state) == .purchased)
        }
    }

    // MARK: - Effects

    @Test func headStartsArriveNowAndAfterEveryRenovation() {
        let model = veteran(ranks: [.starterToolbox])
        #expect(model.buySkillNode(.starterCrew).success)
        #expect(model.state.helperCounts["apprentice"] == 5)
        #expect(model.buySkillNode(.fullVan).success)
        #expect(model.state.helperCounts["nailgun"] == 3)

        var state = model.state
        state.currentJobIndex = GameCatalog.jobs.count
        let next = GameModel(state: state)
        #expect(next.performBlueprintRenovation().success)
        #expect(next.state.helperCounts["apprentice"] == 5)
        #expect(next.state.helperCounts["nailgun"] == 3)
        #expect(next.state.helperCounts["framing"] == 1)
        #expect(next.state.helperCounts["crane"] == 0)
    }

    @Test func crossTrainingBoostsNeighbours() {
        let model = veteran(nodes: [.crossTraining], ranks: [.crewDiscount])
        var state = model.state
        state.helperCounts["apprentice"] = 4
        state.helperCounts["nailgun"] = 1
        state.helperCounts["framing"] = 6
        let base = GameModifiers.resolve(state).perHelper["nailgun"] ?? 1
        #expect(abs(base - 1.05) < 1e-9)
        state.unlockedSkillNodeIDs.append(SkillNodeID.crossTrainingII.rawValue)
        let doubled = GameModifiers.resolve(state).perHelper["nailgun"] ?? 1
        #expect(abs(doubled - 1.10) < 1e-9)
    }

    @Test func bulkSupplierDiscountsEveryListedUpgrade() {
        let model = veteran(nodes: [.bulkSupplier])
        for item in model.availableUpgrades {
            #expect(model.price(of: item) == Int((Double(item.baseCost) * 0.9).rounded()))
        }
    }

    @Test func nightShiftTradesGoldenNailsForOutput() {
        let model = veteran(nodes: [.nightShift])
        model.creditBuilderBucks(10_000, transactionID: nil)
        model.buyHelper(id: "nailgun")
        let before = model.nailsPerSecond
        let hit = model.nailsPerHit
        #expect(model.toggleNightShift())
        #expect(abs(model.nailsPerSecond - before * 1.5) < 1e-6)
        #expect(model.nailsPerHit == hit)
        #expect(model.updateActiveEvents(now: Date().addingTimeInterval(9_999)) == nil)
        #expect(model.toggleNightShift())
        #expect(model.updateActiveEvents(now: Date().addingTimeInterval(9_999)) != nil)
    }

    @Test func lastingShineKeepsGoldenNailsUpLonger() throws {
        let model = veteran(nodes: [.lastingShine])
        let now = Date().addingTimeInterval(9_999)
        let nail = try #require(model.updateActiveEvents(now: now, intervalRoll: 0.5, rewardRoll: 0))
        #expect(nail.expiresAt.timeIntervalSince(now) == Phase3Catalog.goldenNailCatchWindow * 2)
        guard case .foremanRush(let duration, _) = model.claimGoldenNail(now: now) else {
            Issue.record("Expected a rush")
            return
        }
        #expect(duration == Phase3Catalog.foremanRushBaseDuration * 1.5)
    }
}
