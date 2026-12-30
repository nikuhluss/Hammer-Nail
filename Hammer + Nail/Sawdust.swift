//
//  Sawdust.swift
//  Hammer + Nail
//
//  The workshop's rising trophy layer: every achievement piles it higher.
//

import Foundation

enum Sawdust {
    static let percentPerMark = 4

    static func percent(marks: Int) -> Int { max(0, marks) * percentPerMark }

    /// How far up the Build screen the pile reaches, 0...1.
    static func level(marks: Int) -> Double {
        min(1, Double(max(0, marks)) / Double(max(1, AchievementID.allCases.count)))
    }

    static func rankTitle(marks: Int) -> String {
        switch marks {
        case ..<1: return "Swept Floor"
        case ..<5: return "Light Dusting"
        case ..<10: return "Pine Shavings"
        case ..<15: return "Oak Curls"
        case ..<20: return "Walnut Drift"
        case ..<AchievementID.allCases.count: return "Cherry Dune"
        default: return "Mount Sawdust"
        }
    }
}
