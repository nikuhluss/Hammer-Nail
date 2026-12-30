//
//  VersionHistory.swift
//  Hammer + Nail
//
//  Player-facing release notes, newest first.
//

import Foundation

enum VersionHistory {
    static let title = "Version History"

    static let entries: [(title: String, body: String)] = [
        ("The Blueprint Tree", """
        • Five tabs along the bottom: Build, Store, Special, Stats, and More.
        • Spend Blueprints on a whole tree of permanent unlocks.
        • Sawmills, prefab factories, and robot lines join the crew.
        • Dozens of upgrades, seasons, Power Swings, and a Night Shift.
        • Meet \(ShopDog.name), the Shop Dog.
        • Export and import your save, or try things in the Test Workshop.
        """),
        ("Opening day", """
        • Drive nails, hire helpers, and finish jobs from a picture frame to a mountain cabin.
        • Golden Nails, the Morning Toolbox, and Blueprint Renovation.
        """),
    ]
}
