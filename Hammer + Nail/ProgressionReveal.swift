//
//  ProgressionReveal.swift
//  Hammer + Nail
//
//  When Yard tabs / helpers / Golden Nails become meaningful — reveal with a
//  clear lock reason, not before the player can use them.
//

import Foundation

enum ProgressionReveal {
    // MARK: - Yard Perks tab

    /// Blueprint Perks only matter after Renovation (or when Blueprints are already owned).
    static func showsPerksTab(state: GameState, canRenovate: Bool) -> Bool {
        state.totalBlueprintsEarned > 0
            || state.blueprints > 0
            || state.renovationCount > 0
            || canRenovate
    }

    // MARK: - Helper hire gates

    /// Minimum `currentJobIndex` before this helper row is hireable (already-owned stay usable).
    static func helperUnlockJobIndex(id: String) -> Int {
        switch id {
        case "apprentice": return 0
        case "nailgun": return 2      // Birdhouse chapter — first idle variety
        case "framing": return 4      // Closet — mid-game crew
        case "pneumatic": return 6    // Kitchen — serious throughput
        case "crane": return 8        // Shed — late crew
        default: return 0
        }
    }

    static func helperUnlockJobName(id: String) -> String {
        let index = helperUnlockJobIndex(id: id)
        return GameCatalog.job(at: index)?.name ?? "an earlier job"
    }

    /// True when the helper can be hired (or is already on the crew).
    static func isHelperUnlocked(id: String, state: GameState) -> Bool {
        if (state.helperCounts[id] ?? 0) > 0 { return true }
        // Chain unlock: owning the previous catalog helper also opens the next.
        if let index = GameCatalog.helpers.firstIndex(where: { $0.id == id }), index > 0 {
            let previousID = GameCatalog.helpers[index - 1].id
            if (state.helperCounts[previousID] ?? 0) > 0 { return true }
        }
        return state.currentJobIndex >= helperUnlockJobIndex(id: id)
    }

    static func helperLockedDetail(id: String) -> String {
        let name = helperUnlockJobName(id: id)
        if let index = GameCatalog.helpers.firstIndex(where: { $0.id == id }), index > 0 {
            let previous = GameCatalog.helpers[index - 1].name
            return "Locked — reach \(name), or hire a \(previous) first."
        }
        return "Locked — reach \(name) first."
    }

    // MARK: - Golden Nail

    /// Hold Golden Nails until the player has a real board rhythm (Birdhouse) or a crew.
    static func goldenNailUnlocked(state: GameState) -> Bool {
        state.currentJobIndex >= 2
            || state.totalCrewOwned > 0
            || state.renovationCount > 0
            || state.lifetimeGoldenNailsCaught > 0
    }

    // MARK: - Synergy section

    /// Synergies section is noise until at least one helper is hired.
    static func showsSynergiesSection(state: GameState) -> Bool {
        state.totalCrewOwned > 0 || !state.unlockedSynergies.isEmpty
    }
}
