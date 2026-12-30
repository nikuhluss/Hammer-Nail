//
//  NextGoalAdvisor.swift
//  Hammer + Nail
//
//  Picks one compact Next Goal cue for the main workshop HUD.
//

import Foundation

enum NextGoalAdvisor {
    /// Nudges toward whatever just became available (renovation, tree nodes, synergies,
    /// upgrades, a new helper type), then routine upgrades. Otherwise shows the closest unlock by progress.
    static func cue(for model: GameModel) -> NextGoalCue {
        var affordable: [(priority: Int, cost: Int, cue: NextGoalCue)] = []
        var upcoming: [(progress: Double, remainingHint: Int, cue: NextGoalCue)] = []

        // Next handle
        if let next = model.nextHandle {
            let price = model.upgradePrice(next.cost)
            let canAfford = model.state.builderBucks >= price
            let cue = NextGoalCue(
                kind: .handle(name: next.name, cost: price),
                title: "Next: \(next.name)",
                detail: canAfford
                    ? "\(ConstructionTheme.formatBucks(price)) Builder Bucks · In the Store"
                    : "Need \(ConstructionTheme.formatBucks(price)) Builder Bucks",
                progress: canAfford ? nil : progressToward(cost: price, have: model.state.builderBucks)
            )
            if canAfford {
                affordable.append((0, price, cue))
            } else {
                upcoming.append((progressToward(cost: price, have: model.state.builderBucks), price, cue))
            }
        }

        // The strongest helper type the player hasn't hired yet, else the cheapest hire.
        var cheapestHelper: (name: String, cost: Int)?
        var newHelper: (name: String, cost: Int)?
        for helper in GameCatalog.helpers {
            let cost = model.helperCost(id: helper.id)
            if cheapestHelper == nil || cost < cheapestHelper!.cost {
                cheapestHelper = (helper.name, cost)
            }
            if (model.state.helperCounts[helper.id] ?? 0) == 0, cost <= model.state.builderBucks {
                newHelper = (helper.name, cost)
            }
        }
        if let helper = newHelper ?? cheapestHelper {
            let canAfford = model.state.builderBucks >= helper.cost
            let cue = NextGoalCue(
                kind: .helper(name: helper.name, cost: helper.cost),
                title: newHelper == nil ? "Hire \(helper.name)" : "New helper: \(helper.name)",
                detail: canAfford
                    ? "\(ConstructionTheme.formatBucks(helper.cost)) Builder Bucks · In the Store"
                    : "Need \(ConstructionTheme.formatBucks(helper.cost)) Builder Bucks",
                progress: canAfford ? nil : progressToward(cost: helper.cost, have: model.state.builderBucks)
            )
            if canAfford {
                affordable.append((newHelper == nil ? 1 : -1, helper.cost, cue))
            } else {
                upcoming.append((progressToward(cost: helper.cost, have: model.state.builderBucks), helper.cost, cue))
            }
        }

        // Synergies and regular upgrades that are unlocked
        for item in model.availableUpgrades {
            let price = model.price(of: item)
            let canAfford = model.state.builderBucks >= price
            let kind: NextGoalKind
            let priority: Int
            switch item {
            case .handle: continue // Covered above.
            case .synergy:
                kind = .synergy(name: item.name, cost: price)
                priority = -2
            case .upgrade:
                kind = .upgrade(name: item.name, cost: price)
                priority = -1
            }
            let progress = progressToward(cost: price, have: model.state.builderBucks)
            let cue = NextGoalCue(
                kind: kind,
                title: item.name,
                detail: canAfford
                    ? "\(ConstructionTheme.formatBucks(price)) Builder Bucks · In the Store"
                    : "Need \(ConstructionTheme.formatBucks(price)) Builder Bucks",
                progress: canAfford ? nil : progress
            )
            if canAfford {
                affordable.append((priority, price, cue))
            } else {
                upcoming.append((progress, price, cue))
            }
        }

        // Blueprint tree
        for node in SkillTreeCatalog.nodes {
            let status = SkillTreeCatalog.status(node.id, in: model.state)
            guard status == .available || status == .tooExpensive,
                  let cost = SkillTreeCatalog.nextCost(node.id, in: model.state) else { continue }
            let canAfford = status == .available
            let progress = progressToward(cost: cost, have: model.state.blueprints)
            let cue = NextGoalCue(
                kind: .blueprintPerk(name: node.title, cost: cost),
                title: node.title,
                detail: canAfford
                    ? "\(cost) Blueprint\(cost == 1 ? "" : "s") · Open the tree"
                    : "Need \(cost) Blueprint\(cost == 1 ? "" : "s")",
                progress: canAfford ? nil : progress
            )
            if canAfford {
                // Lead with the tree early in a run. Leftover Blueprints later shouldn't hide upgrades.
                let earlyInRun = model.state.currentJobIndex < 5
                affordable.append((earlyInRun ? -3 : 3, cost, cue))
            } else {
                upcoming.append((progress, cost, cue))
            }
        }

        // Closest crew milestone
        for helper in GameCatalog.helpers {
            let owned = model.state.helperCounts[helper.id] ?? 0
            if let next = GameCatalog.nextCrewMilestone(owned: owned) {
                let progress = Double(owned) / Double(max(next.ownedRequired, 1))
                let cue = NextGoalCue(
                    kind: .milestone(helperName: helper.name, owned: owned, needed: next.ownedRequired),
                    title: "\(helper.name) ×\(next.ownedRequired)",
                    detail: "\(owned)/\(next.ownedRequired) for \(Int(next.multiplier))× milestone",
                    progress: progress
                )
                upcoming.append((progress, next.ownedRequired - owned, cue))
            }
        }

        if let preview = model.renovationPreview {
            let cue = NextGoalCue(
                kind: .renovation,
                title: "Renovate",
                detail: "Ready in Special",
                progress: nil
            )
            let hint = RenovationSummary.timingHint(
                blueprintsToEarn: preview.blueprintsToEarn,
                currentMultiplier: preview.currentMultiplier,
                resultingMultiplier: preview.resultingMultiplier,
                renovationCount: model.state.renovationCount
            )
            affordable.append((hint.kind == .strong ? -4 : 4, 0, cue))
        }

        if let best = affordable.min(by: { lhs, rhs in
            if lhs.priority != rhs.priority { return lhs.priority < rhs.priority }
            return lhs.cost < rhs.cost
        }) {
            return best.cue
        }

        if let closest = upcoming.max(by: { $0.progress < $1.progress }) {
            return closest.cue
        }

        return NextGoalCue(
            kind: .none,
            title: "Keep hammering",
            detail: "Drive nails · earn Builder Bucks",
            progress: nil
        )
    }

    /// True for cues that introduce a newly available feature.
    static func isNudge(_ cue: NextGoalCue) -> Bool {
        switch cue.kind {
        case .synergy, .upgrade, .blueprintPerk: return true
        case .helper: return cue.title.hasPrefix("New helper")
        default: return false
        }
    }

    /// Banners show the full value of finished jobs, including stages paid along the way.
    static func bannerBucks(_ jobs: [JobDefinition]) -> Int {
        jobs.reduce(0) { $0 + $1.builderBucksReward }
    }

    private static func progressToward(cost: Int, have: Int) -> Double {
        guard cost > 0 else { return 1 }
        return min(1, Double(max(0, have)) / Double(cost))
    }
}
