//
//  Phase3Catalog.swift
//  Hammer + Nail
//
//  Balance data for Golden Nails, Blueprint perks, and Next Goal cues.
//

import Foundation

// MARK: - Blueprint Perk Tree

 enum BlueprintPerkID: String, CaseIterable, Codable, Equatable {
     /// Shown as Strong Arm. The raw value stays so ranks players already bought carry over.
     case perfectStrike
     case offlineCrew
     case starterToolbox
     case luckyJobsite
     case crewDiscount

     var displayName: String {
         switch self {
         case .perfectStrike: return "Strong Arm"
         case .offlineCrew: return "Offline Crew"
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

// MARK: - Next Goal

 enum NextGoalKind: Equatable {
     case handle(name: String, cost: Int)
     case helper(name: String, cost: Int)
     case upgrade(name: String, cost: Int)
     case blueprintPerk(name: String, cost: Int)
     case renovation
     case none
 }

 struct NextGoalCue: Equatable {
     let kind: NextGoalKind
     let title: String
     let detail: String
     /// 0...1 while saving up; nil once the player can get it.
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
     static let foremanRushMultiplier: Double = 7.0
     static let foremanRushBaseDuration: TimeInterval = 20
     /// A Builder Bucks burst is worth this much crew work, plus a few swings so it pays before the first hire.
     static let goldenNailBurstSeconds: TimeInterval = 90
     static let goldenNailBurstSwings: Int = 20
     /// Chance the reward is Foreman Rush (else BB burst).
     static let foremanRushChance: Double = 0.55

     // MARK: Offline welcome

     /// Offline efficiency baseline (1.0 = full nails/sec). Perks can raise this above 1.0.
     static let baseOfflineEfficiency: Double = 1.0

     // MARK: Perks

     static let blueprintPerks: [BlueprintPerkDefinition] = [
         BlueprintPerkDefinition(
             id: .perfectStrike,
             maxRank: 5,
             rankCosts: [1, 2, 3, 4, 5],
             blurb: "Every swing drives more nails."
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

     // MARK: Lookups

     static func blueprintPerk(id: BlueprintPerkID) -> BlueprintPerkDefinition {
         blueprintPerks.first { $0.id == id }!
     }

     static func perkRankCost(id: BlueprintPerkID, nextRank: Int) -> Int? {
         let perk = blueprintPerk(id: id)
         guard nextRank >= 1, nextRank <= perk.maxRank else { return nil }
         return perk.rankCosts[nextRank - 1]
     }

     // MARK: Perk effect math

     /// Swings drive 25% more per rank.
     static func strongArmMultiplier(rank: Int) -> Double {
         1 + 0.25 * Double(max(0, min(rank, 5)))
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
         case 2: return 5_000
         case 3: return 50_000
         case 4: return 500_000
         case 5: return 5_000_000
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

     // MARK: Golden Nail math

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
 }
