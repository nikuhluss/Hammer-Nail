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
        ("Moving Day", """
        • Build houses! Fill one with nails, then start the next. Every finished house doubles all your nails.
        • A new kind of helper joins you free with each of the first eight houses.
        • Blueprints and their tree are gone. Yours became finished houses.
        • Real numbers everywhere. No more percentages.
        • Your crew hammers, saws, paints, carries, and sneaks a coffee behind the board.
        """),
        ("Back to Basics", """
        • Every nail pays 1 Builder Buck. Jobs add a tip when you finish them.
        • Four tabs: Build, Store, Renovate, and More.
        • Upgrades follow one rule: hire more of a helper, and they can double.
        • Renovate as soon as you earn a Blueprint. The whole Store starts fresh each time.
        • A smaller, friendlier Blueprint tree. Everything you spent on retired perks is back in your pocket.
        • Tap anywhere around the nail to hammer. Nothing covers a button anymore.
        """),
        ("Opening day", """
        • Drive nails, hire helpers, and finish jobs from a picture frame to a mountain cabin.
        • Golden Nails and Blueprint Renovation.
        """),
    ]
}
