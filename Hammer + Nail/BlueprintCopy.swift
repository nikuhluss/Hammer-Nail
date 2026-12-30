//
//  BlueprintCopy.swift
//  Hammer + Nail
//
//  One way to say what Blueprints do, everywhere they appear.
//

import Foundation

enum BlueprintCopy {
    static let oneLiner = "Blueprints = permanent boost. Renovate to cash them in."
    static let tipTitle = "Blueprints"
    static let tipBody = "Each Blueprint makes every nail count more. Renovate to earn them."
    static let tipSkip = "Got it"

    /// Multiplier 1.0 → `+0%`, 2.4 → `+140%`.
    static func boostPercent(multiplier: Double) -> Int {
        Int(((multiplier - 1.0) * 100).rounded())
    }

    static func boostLabel(multiplier: Double) -> String {
        "+\(boostPercent(multiplier: multiplier))%"
    }

    /// Lifetime Blueprints chip, e.g. `14 (+140%)`.
    static func ownedChip(lifetime: Int, multiplier: Double) -> String {
        "\(lifetime) (\(boostLabel(multiplier: multiplier)))"
    }

    /// Big renovation comparison: `Boost  +140% → +250%`.
    static func boostRange(from: Double, to: Double) -> String {
        "Boost  \(boostLabel(multiplier: from)) → \(boostLabel(multiplier: to))"
    }

    /// Compact gain chip on renovation, e.g. `+11`.
    static func gainChip(count: Int) -> String {
        "+\(count)"
    }

    static func progressAccessibility(state: GameState, multiplier: Double, preview: BlueprintRenovationPreview?) -> String {
        var parts = [
            "Blueprints. You have \(state.totalBlueprintsEarned), \(boostLabel(multiplier: multiplier)) boost."
        ]
        if let preview {
            parts.append("Renovate now for \(preview.blueprintsToEarn) more.")
        }
        if state.blueprints > 0 {
            parts.append("\(state.blueprints) ready to spend.")
        }
        return parts.joined(separator: " ")
    }
}
