//
//  NextGoalAdvisor.swift
//  Hammer + Nail
//
//  Picks one compact Next Goal cue for the main workshop HUD.
//

import Foundation

enum NextGoalAdvisor {
    /// Whatever just became available first (a finished house, an upgrade,
    /// a new helper type), then a routine hire. Otherwise the closest thing to save up for.
    static func cue(for model: GameModel) -> NextGoalCue {
        var affordable: [(priority: Int, cost: Int, cue: NextGoalCue)] = []
        var upcoming: [(progress: Double, remainingHint: Int, cue: NextGoalCue)] = []

        // Next handle
        if let next = model.nextHandle {
            let price = next.cost
            let canAfford = model.state.builderBucks >= price
            let cue = NextGoalCue(
                kind: .handle(name: next.name, cost: price),
                title: "Next: \(next.name)",
                detail: canAfford
                    ? "\(ConstructionTheme.formatBucks(price)) Builder Bucks · In the Store"
                    : "Need \(ConstructionTheme.formatBucks(price)) Builder Bucks",
                progress: canAfford ? nil : progressToward(cost: price, have: model.state.builderBucks),
                shortfall: max(0, price - model.state.builderBucks)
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
                progress: canAfford ? nil : progressToward(cost: helper.cost, have: model.state.builderBucks),
                shortfall: max(0, helper.cost - model.state.builderBucks)
            )
            if canAfford {
                affordable.append((newHelper == nil ? 1 : -1, helper.cost, cue))
            } else {
                upcoming.append((progressToward(cost: helper.cost, have: model.state.builderBucks), helper.cost, cue))
            }
        }

        // Upgrades
        for item in model.availableUpgrades {
            let price = model.price(of: item)
            let canAfford = model.state.builderBucks >= price
            if case .handle = item { continue } // Covered above.
            let progress = progressToward(cost: price, have: model.state.builderBucks)
            let cue = NextGoalCue(
                kind: .upgrade(name: item.name, cost: price),
                title: item.name,
                detail: canAfford
                    ? "\(ConstructionTheme.formatBucks(price)) Builder Bucks · In the Store"
                    : "Need \(ConstructionTheme.formatBucks(price)) Builder Bucks",
                progress: canAfford ? nil : progress,
                shortfall: max(0, price - model.state.builderBucks)
            )
            if canAfford {
                affordable.append((-1, price, cue))
            } else {
                upcoming.append((progress, price, cue))
            }
        }

        let house = model.houseProgress
        if house.isDone {
            affordable.append((-4, 0, NextGoalCue(
                kind: .house,
                title: "House done!",
                detail: "The \(house.house.name) is finished. Start the next house",
                progress: nil
            )))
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
        case .upgrade: return true
        case .helper: return cue.title.hasPrefix("New helper")
        default: return false
        }
    }

    /// The tips for finished jobs, for the banner.
    static func bannerBucks(_ jobs: [JobDefinition]) -> Int {
        jobs.reduce(0) { GameNumber.add($0, $1.builderBucksReward) }
    }

    private static func progressToward(cost: Int, have: Int) -> Double {
        guard cost > 0 else { return 1 }
        return min(1, Double(max(0, have)) / Double(cost))
    }
}
