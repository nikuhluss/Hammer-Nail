//
//  Phase3Catalog.swift
//  Hammer + Nail
//
//  Balance data for Golden Nail events, Blueprint Perk Tree, Crew Synergies,
//  Daily Jobsite Bonus, and Next Goal cues.
//

import Foundation

// MARK: - Blueprint Perk Tree

 enum BlueprintPerkID: String, CaseIterable, Codable, Equatable {
     case perfectStrike
     case offlineCrew
     case starterToolbox
     case luckyJobsite
     case crewDiscount

     var displayName: String {
         switch self {
         case .perfectStrike: return "Stronger Perfect Strikes"
         case .offlineCrew: return "Better Offline Crew"
         case .starterToolbox: return "Starter Toolbox"
         case .luckyJobsite: return "Lucky Jobsite"
         case .crewDiscount: return "Crew Discount"
         }
     }
 }

 struct BlueprintPerkDefinition: Equatable, Identifiable {
     let id: BlueprintPerkID
     let maxRank: Int
     /// Blueprint cost to buy each successive rank (index 0 = rank 1).
     let rankCosts: [Int]
     let blurb: String

     var idString: String { id.rawValue }
 }

// MARK: - Crew Synergies

 enum CrewSynergyID: String, CaseIterable, Codable, Equatable {
     case apprenticeFraming
     case nailgunTapAssist
     case pneumaticCrane

     var displayName: String {
         switch self {
         case .apprenticeFraming: return "Apprentice Framing Boost"
         case .nailgunTapAssist: return "Nail Gun Tap Assist"
         case .pneumaticCrane: return "Pneumatic Crane Boost"
         }
     }
 }

 struct CrewSynergyPrerequisite: Equatable {
     let helperID: String
     let ownedRequired: Int
 }

struct CrewSynergyDefinition: Equatable, Identifiable {
    let id: CrewSynergyID
    let cost: Int
    let prerequisites: [CrewSynergyPrerequisite]
    let blurb: String

    var idString: String { id.rawValue }
    var displayName: String { id.displayName }
}

// MARK: - Golden Nail / Foreman Rush

 enum GoldenNailRewardKind: String, Equatable, Codable {
     case foremanRush
     case builderBucksBurst
 }

 struct GoldenNailSpawn: Equatable {
     let spawnedAt: Date
     let expiresAt: Date
     let rewardKind: GoldenNailRewardKind
     /// Precomputed burst amount when reward is Builder Bucks; 0 for rush.
     let burstBuilderBucks: Int
 }

 struct ForemanRushState: Equatable {
     let endsAt: Date
     let multiplier: Double
 }

 enum GoldenNailClaimResult: Equatable {
     case foremanRush(duration: TimeInterval, multiplier: Double)
     case builderBucksBurst(amount: Int)
 }

// MARK: - Daily Jobsite Bonus

 struct DailyCheckInResult: Equatable {
     let streakDay: Int
     let builderBucksAwarded: Int
     let jobRewardBasis: Int
 }

// MARK: - Next Goal

 enum NextGoalKind: Equatable {
     case handle(name: String, cost: Int)
     case helper(name: String, cost: Int)
     case synergy(name: String, cost: Int)
     case upgrade(name: String, cost: Int)
     case blueprintPerk(name: String, cost: Int)
     case renovation
     case milestone(helperName: String, owned: Int, needed: Int)
     case none
 }

 struct NextGoalCue: Equatable {
     let kind: NextGoalKind
     let title: String
     let detail: String
     /// Progress 0...1 when tracking a milestone; nil for buy/open cues.
     let progress: Double?
 }

// MARK: - Catalog

 enum Phase3Catalog {
     // MARK: Golden Nail

     /// Base seconds between spawn attempts (before Lucky Jobsite).
     static let goldenNailBaseMinInterval: TimeInterval = 80
     static let goldenNailBaseMaxInterval: TimeInterval = 140
     /// How long the Golden Nail stays tappable.
     static let goldenNailCatchWindow: TimeInterval = 12
     static let foremanRushMultiplier: Double = 5.0
     static let foremanRushBaseDuration: TimeInterval = 20
     /// Burst is this fraction of the active job's Builder Bucks reward.
     /// Sized for jobs that last several minutes, so bursts stay a bonus.
     static let goldenNailBurstJobShare: Double = 0.15
     /// Chance the reward is Foreman Rush (else BB burst).
     static let foremanRushChance: Double = 0.55

     // MARK: Daily check-in

     /// Reward as a fraction of current job BB reward for streak days 1...7.
     static let dailyStreakJobShares: [Double] = [0.10, 0.15, 0.20, 0.28, 0.36, 0.45, 0.55]
     static let dailyMinimumBuilderBucks: Int = 5
     static let dailyMaxStreakDay: Int = 7

     // MARK: Offline welcome

     /// Offline efficiency baseline (1.0 = full nails/sec). Perks can raise this above 1.0.
     static let baseOfflineEfficiency: Double = 1.0

     // MARK: Perks

     static let blueprintPerks: [BlueprintPerkDefinition] = [
         BlueprintPerkDefinition(
             id: .perfectStrike,
             maxRank: 5,
             rankCosts: [1, 2, 3, 4, 5],
             blurb: "Wider sweet spot and a bigger Perfect Strike nail bonus."
         ),
         BlueprintPerkDefinition(
             id: .offlineCrew,
             maxRank: 5,
             rankCosts: [1, 2, 3, 4, 5],
             blurb: "Longer offline cap and stronger crew work while you're away."
         ),
         BlueprintPerkDefinition(
             id: .starterToolbox,
             maxRank: 5,
             rankCosts: [1, 2, 3, 5, 8],
             blurb: "Starting Builder Bucks after every Blueprint Renovation."
         ),
         BlueprintPerkDefinition(
             id: .luckyJobsite,
             maxRank: 5,
             rankCosts: [1, 2, 3, 4, 5],
             blurb: "Golden Nails appear more often and Foreman Rush lasts longer."
         ),
         BlueprintPerkDefinition(
             id: .crewDiscount,
             maxRank: 5,
             rankCosts: [1, 2, 3, 4, 5],
             blurb: "Permanent discount when hiring helpers."
         ),
     ]

     // MARK: Synergies

     /// +4% Framing Crew output per owned Apprentice.
     static let apprenticeFramingBonusPerApprentice: Double = 0.04
     /// Each tap gains this fraction of current idle nails/sec as bonus nails.
     static let nailgunTapIdleFraction: Double = 0.12
     /// +8% Crane Crew output per owned Pneumatic Rig.
     static let pneumaticCraneBonusPerRig: Double = 0.08

     static let crewSynergies: [CrewSynergyDefinition] = [
         CrewSynergyDefinition(
             id: .apprenticeFraming,
             cost: 750,
             prerequisites: [
                 CrewSynergyPrerequisite(helperID: "apprentice", ownedRequired: 5),
                 CrewSynergyPrerequisite(helperID: "framing", ownedRequired: 1),
             ],
             blurb: "Each Apprentice boosts Framing Crew nails/sec by +4%."
         ),
         CrewSynergyDefinition(
             id: .nailgunTapAssist,
             cost: 1_500,
             prerequisites: [
                 CrewSynergyPrerequisite(helperID: "nailgun", ownedRequired: 3),
             ],
             blurb: "Every hammer tap gains +12% of your idle nails/sec as bonus nails."
         ),
         CrewSynergyDefinition(
             id: .pneumaticCrane,
             cost: 12_000,
             prerequisites: [
                 CrewSynergyPrerequisite(helperID: "pneumatic", ownedRequired: 2),
                 CrewSynergyPrerequisite(helperID: "crane", ownedRequired: 1),
             ],
             blurb: "Each Pneumatic Rig boosts Crane Crew nails/sec by +8%."
         ),
     ]

     // MARK: Lookups

     static func blueprintPerk(id: BlueprintPerkID) -> BlueprintPerkDefinition {
         blueprintPerks.first { $0.id == id }!
     }

     static func crewSynergy(id: CrewSynergyID) -> CrewSynergyDefinition {
         crewSynergies.first { $0.id == id }!
     }

     static func perkRankCost(id: BlueprintPerkID, nextRank: Int) -> Int? {
         let perk = blueprintPerk(id: id)
         guard nextRank >= 1, nextRank <= perk.maxRank else { return nil }
         return perk.rankCosts[nextRank - 1]
     }

     // MARK: Perk effect math

     /// Perfect Strike bonus fraction of nailsPerHit (base 0.5).
     static func perfectStrikeBonusFraction(rank: Int) -> Double {
         0.5 + 0.25 * Double(max(0, min(rank, 5)))
     }

     /// Extra seconds added to the Perfect Strike sweet-spot window.
     static func perfectStrikeWindowBonus(rank: Int) -> TimeInterval {
         0.03 * Double(max(0, min(rank, 5)))
     }

     /// Extra offline cap seconds from Better Offline Crew.
     static func offlineCapBonusSeconds(rank: Int) -> TimeInterval {
         TimeInterval(max(0, min(rank, 5))) * 2 * 60 * 60
     }

     /// Offline production efficiency multiplier (1.0 baseline).
     static func offlineEfficiency(rank: Int) -> Double {
         baseOfflineEfficiency + 0.10 * Double(max(0, min(rank, 5)))
     }

     /// A rank bought before this many jobs are done in a run also pays out for the current run.
     static let starterToolboxGraceJobs: Int = 3

     /// Starting Builder Bucks after renovation for Starter Toolbox.
     static func starterToolboxBuilderBucks(rank: Int) -> Int {
         switch max(0, min(rank, 5)) {
         case 1: return 500
         case 2: return 1_500
         case 3: return 4_000
         case 4: return 10_000
         case 5: return 25_000
         default: return 0
         }
     }

     /// Multiplier applied to helper costs (0.75 at rank 5).
     static func crewDiscountMultiplier(rank: Int) -> Double {
         1.0 - 0.05 * Double(max(0, min(rank, 5)))
     }

     /// Scales spawn interval down (0.70 at rank 5 = 30% faster spawns).
     static func goldenNailIntervalFactor(luckyRank: Int) -> Double {
         max(0.55, 1.0 - 0.08 * Double(max(0, min(luckyRank, 5))))
     }

     static func foremanRushDuration(luckyRank: Int) -> TimeInterval {
         foremanRushBaseDuration + TimeInterval(max(0, min(luckyRank, 5))) * 4
     }

     // MARK: Daily reward

     static func dailyJobShare(streakDay: Int) -> Double {
         let index = max(1, min(streakDay, dailyMaxStreakDay)) - 1
         return dailyStreakJobShares[index]
     }

     static func dailyBuilderBucksReward(streakDay: Int, jobReward: Int) -> Int {
         let share = dailyJobShare(streakDay: streakDay)
         let raw = Int((Double(max(0, jobReward)) * share).rounded())
         return max(dailyMinimumBuilderBucks, raw)
     }

     // MARK: Golden Nail math

     static func goldenNailBurstAmount(jobReward: Int) -> Int {
         let raw = Int((Double(max(0, jobReward)) * goldenNailBurstJobShare).rounded())
         return max(dailyMinimumBuilderBucks, raw)
     }

     static func goldenNailInterval(
         luckyRank: Int,
         roll: Double
     ) -> TimeInterval {
         let factor = goldenNailIntervalFactor(luckyRank: luckyRank)
         let t = min(1, max(0, roll))
         let base = goldenNailBaseMinInterval
             + (goldenNailBaseMaxInterval - goldenNailBaseMinInterval) * t
         return base * factor
     }

     // MARK: Calendar helpers (Daily check-in)

     /// Stable day key in the player's current calendar (yyyy-MM-dd).
     static func calendarDayKey(for date: Date, calendar: Calendar = .current) -> String {
         let comps = gregorian(matching: calendar).dateComponents([.year, .month, .day], from: date)
         let y = comps.year ?? 0
         let m = comps.month ?? 0
         let d = comps.day ?? 0
         return String(format: "%04d-%02d-%02d", y, m, d)
     }

     /// Days between two calendar day keys using the given calendar. Negative if `to` is before `from`.
     static func calendarDaysBetween(
         fromKey: String,
         toKey: String,
         calendar: Calendar = .current
     ) -> Int? {
         guard let from = dateFromDayKey(fromKey, calendar: calendar),
               let to = dateFromDayKey(toKey, calendar: calendar) else {
             return nil
         }
         return gregorian(matching: calendar).dateComponents([.day], from: from, to: to).day
     }

     static func dateFromDayKey(_ key: String, calendar: Calendar = .current) -> Date? {
         let parts = key.split(separator: "-").compactMap { Int($0) }
         guard parts.count == 3 else { return nil }
         var comps = DateComponents()
         comps.year = parts[0]
         comps.month = parts[1]
         comps.day = parts[2]
         return gregorian(matching: calendar).date(from: comps)
     }

     /// Saved day keys must stay comparable if the player switches the device to another calendar system.
     private static func gregorian(matching calendar: Calendar) -> Calendar {
         var gregorian = Calendar(identifier: .gregorian)
         gregorian.timeZone = calendar.timeZone
         return gregorian
     }
 }
