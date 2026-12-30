//
//  SpecialCards.swift
//  Hammer + Nail
//
//  What the Special tab can show, and which tree nodes switch each card on.
//

import Foundation

enum SpecialCard: String, CaseIterable, Equatable {
    case legacy
    case switches
    case dog
    case season
    case quickButtons
    case look

    /// The card shows once any of these is owned. Empty means always.
    var requiredNodes: [SkillNodeID] {
        switch self {
        case .legacy, .look: return []
        case .switches: return [.powerSwings, .nightShift]
        case .dog: return [.shopDog]
        case .season: return [.seasonCalendar]
        case .quickButtons: return QuickButton.allCases.map(\.requiredNode)
        }
    }

    static func visible(in state: GameState) -> [SpecialCard] {
        allCases.filter { card in
            card.requiredNodes.isEmpty || card.requiredNodes.contains { SkillTreeCatalog.isOwned($0, in: state) }
        }
    }
}
