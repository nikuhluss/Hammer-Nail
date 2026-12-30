//
//  BlueprintCopy.swift
//  Hammer + Nail
//
//  One way to say what Blueprints do, everywhere they appear.
//

import Foundation

enum BlueprintCopy {
    static let oneLiner = "Start over with a permanent boost. Each Blueprint makes everything 10% faster, forever."

    /// Multiplier 1.0 → `+0%`, 2.4 → `+140%`.
    static func boostPercent(multiplier: Double) -> Int {
        Int(((multiplier - 1.0) * 100).rounded())
    }

    static func boostLabel(multiplier: Double) -> String {
        "+\(boostPercent(multiplier: multiplier))%"
    }

    /// Big renovation comparison: `Boost  +140% → +250%`.
    static func boostRange(from: Double, to: Double) -> String {
        "Boost  \(boostLabel(multiplier: from)) → \(boostLabel(multiplier: to))"
    }

    /// Compact gain chip on renovation, e.g. `+11`.
    static func gainChip(count: Int) -> String {
        "+\(count)"
    }
}
