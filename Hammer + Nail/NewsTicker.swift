//
//  NewsTicker.swift
//  Hammer + Nail
//
//  Headlines for the strip above the counter. The news follows the player's workshop:
//  early gossip, crew stories, and the odd line that means nothing at all.
//

import Foundation

enum NewsTicker {
    static func headlines(for state: GameState) -> [String] {
        var lines: [String] = []

        if state.totalNailsHammered < 100 {
            return [
                "You pick up a hammer. The nail looks nervous.",
                "Neighbour hears tapping, assumes woodpecker.",
                "Local picture frame still on the floor.",
            ]
        }

        // Stories unlocked by the crew
        func owned(_ id: String) -> Int { state.helperCounts[id] ?? 0 }
        if owned("apprentice") > 0 {
            lines += [
                "Apprentice asks which end of the hammer is “the front”.",
                "Apprentice sent to buy a left-handed screwdriver. Still looking.",
            ]
        }
        if owned("apprentice") >= 25 { lines.append("Apprentices now outnumber chairs at lunch.") }
        if owned("nailgun") > 0 { lines.append("Nail gun says “pop”. Crew says “pop” back.") }
        if owned("framing") > 0 {
            lines += ["Framing Crew hammers in 4/4. Crowd forms.", "Wall declared “pretty straight” by man holding level upside down."]
        }
        if owned("pneumatic") > 0 { lines.append("Compressor hum tops local music chart.") }
        if owned("crane") > 0 { lines.append("Crane operator can see your house from there. Says hi.") }
        if owned("sawmill") > 0 { lines.append("Sawmill opens gift shop. Sells sawdust by the bag.") }
        if owned("prefab") > 0 { lines.append("Factory ships whole house, forgets the door.") }
        if owned("robots") > 0 {
            lines += ["Robot asks what a weekend is.", "Robots politely request more nails. Again."]
        }

        // Milestones
        if state.lifetimeGoldenNailsCaught > 0 { lines.append("Golden nail spotted! Foreman says “finders keepers”.") }
        if state.renovationCount > 0 { lines.append("Builder tears it all down to build it again, only better.") }
        if state.renovationCount >= 5 { lines.append("City stops asking why you keep renovating.") }
        if state.lifetimeWorkOrdersCompleted > 0 { lines.append("Your phone number is written on every fridge in town.") }
        if state.totalNailsHammered >= 1_000_000 { lines.append("Nail shop owner buys a boat. Names it after you.") }
        if state.totalNailsHammered >= 1_000_000_000 { lines.append("Scientists confirm: the planet is slightly heavier now.") }
        if state.unlockedAchievementIDs.count >= 10 { lines.append("Sawdust reaches knee height. Crew brings tiny shovels.") }
        if state.handleTier >= 6 { lines.append("Titanium hammer leaves hand, returns on its own.") }

        // Features
        if SkillTreeCatalog.isOwned(.shopDog, in: state) {
            lines += [
                "\(ShopDog.name) promoted to Site Supervisor.",
                "\(ShopDog.name) buries a tape measure. Yard is now 7.5 metres long.",
            ]
        }
        if state.nightShiftOn { lines.append("Night Shift powered by coffee and one very good lamp.") }
        switch state.activeSeason {
        case .spring: lines.append("Spring: birdhouse prices soar.")
        case .summer: lines.append("Deck Season: everyone suddenly owns a grill.")
        case .autumn: lines.append("Harvest Rush: barn requested “by Tuesday”.")
        case .winter: lines.append("Holiday Lights: somebody nailed up the reindeer.")
        case nil: break
        }

        lines += [
            "Measure twice, cut once, blame the tape measure.",
            "Study: hitting thumb does not make nail go in faster.",
            "Lost: one 10 mm socket. Reward: respect.",
            "Hammer time declared; clocks unaffected.",
            "Local shelf holds. Family amazed.",
        ]
        return lines
    }

    /// Steps through the headlines in a shuffled-looking but repeat-free order.
    static func headline(at index: Int, for state: GameState) -> String {
        let lines = headlines(for: state)
        // A stride with no common factor visits every line before repeating one.
        var stride = 7
        while gcd(stride, lines.count) != 1 { stride += 1 }
        return lines[(max(0, index) % lines.count) * stride % lines.count]
    }

    private static func gcd(_ a: Int, _ b: Int) -> Int {
        b == 0 ? a : gcd(b, a % b)
    }
}
