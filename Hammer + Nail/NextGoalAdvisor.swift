//
//  NextGoalAdvisor.swift
//  Hammer + Nail
//
//  Picks one compact Next Goal cue for the main workshop HUD.
//

import Foundation

enum NextGoalAdvisor {
    /// Nudges toward whatever just became available (renovation, perks, synergies, a new
    /// helper type), then routine upgrades. Otherwise shows the closest unlock by progress.
    static func cue(for model: GameModel) -> NextGoalCue {
        var affordable: [(priority: Int, cost: Int, cue: NextGoalCue)] = []
        var upcoming: [(progress: Double, remainingHint: Int, cue: NextGoalCue)] = []

        // Next handle
        if let next = model.nextHandle {
            let canAfford = model.state.builderBucks >= next.cost
            let cue = NextGoalCue(
                kind: .handle(name: next.name, cost: next.cost),
                title: "Next: \(next.name)",
                detail: canAfford
                    ? "\(ConstructionTheme.formatBucks(next.cost)) Builder Bucks · Open Yard"
                    : "Need \(ConstructionTheme.formatBucks(next.cost)) Builder Bucks",
                progress: canAfford ? nil : progressToward(cost: next.cost, have: model.state.builderBucks)
            )
            if canAfford {
                affordable.append((0, next.cost, cue))
            } else {
                upcoming.append((progressToward(cost: next.cost, have: model.state.builderBucks), next.cost, cue))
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
                    ? "\(ConstructionTheme.formatBucks(helper.cost)) Builder Bucks · Open Yard"
                    : "Need \(ConstructionTheme.formatBucks(helper.cost)) Builder Bucks",
                progress: canAfford ? nil : progressToward(cost: helper.cost, have: model.state.builderBucks)
            )
            if canAfford {
                affordable.append((newHelper == nil ? 1 : -1, helper.cost, cue))
            } else {
                upcoming.append((progressToward(cost: helper.cost, have: model.state.builderBucks), helper.cost, cue))
            }
        }

        // Affordable synergy
        for synergy in Phase3Catalog.crewSynergies {
            let owned = model.state.unlockedSynergies.contains(synergy.id.rawValue)
            guard !owned else { continue }
            let prereqsMet = synergy.prerequisites.allSatisfy {
                (model.state.helperCounts[$0.helperID] ?? 0) >= $0.ownedRequired
            }
            let canAfford = prereqsMet && model.state.builderBucks >= synergy.cost
            let cue = NextGoalCue(
                kind: .synergy(name: synergy.displayName, cost: synergy.cost),
                title: synergy.displayName,
                detail: canAfford
                    ? "\(ConstructionTheme.formatBucks(synergy.cost)) Builder Bucks · Open Yard"
                    : prereqsMet
                        ? "Need \(ConstructionTheme.formatBucks(synergy.cost)) Builder Bucks"
                        : "Crew prerequisites",
                progress: prereqsMet && !canAfford ? progressToward(cost: synergy.cost, have: model.state.builderBucks) : nil
            )
            if canAfford {
                affordable.append((-2, synergy.cost, cue))
            } else if prereqsMet {
                upcoming.append((progressToward(cost: synergy.cost, have: model.state.builderBucks), synergy.cost, cue))
            }
        }

        // Affordable blueprint perk rank
        for perk in Phase3Catalog.blueprintPerks {
            let rank = model.blueprintPerkRank(perk.id)
            guard rank < perk.maxRank else { continue }
            let nextRank = rank + 1
            guard let cost = Phase3Catalog.perkRankCost(id: perk.id, nextRank: nextRank) else { continue }
            let canAfford = model.state.blueprints >= cost
            let cue = NextGoalCue(
                kind: .blueprintPerk(name: perk.id.displayName, cost: cost),
                title: perk.id.displayName,
                detail: canAfford
                    ? "\(cost) Blueprint\(cost == 1 ? "" : "s") · Open Yard"
                    : "Need \(cost) Blueprint\(cost == 1 ? "" : "s")",
                progress: canAfford ? nil : progressToward(cost: cost, have: model.state.blueprints)
            )
            if canAfford {
                // Lead with perks early in a run. Leftover Blueprints later shouldn't hide upgrades.
                let earlyInRun = model.state.currentJobIndex < 5
                affordable.append((earlyInRun ? -3 : 3, cost, cue))
            } else if model.state.blueprints > 0 || model.state.totalBlueprintsEarned > 0 {
                upcoming.append((progressToward(cost: cost, have: model.state.blueprints), cost, cue))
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
                title: "Blueprint Renovation",
                detail: "Ready · Open Yard",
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
        case .synergy, .blueprintPerk: return true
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
