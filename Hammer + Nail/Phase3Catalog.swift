//
//  Phase3Catalog.swift
//  Hammer + Nail
//
//  Balance data for Golden Nails and Next Goal cues.
//

import Foundation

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
     case house
     case none
 }

 struct NextGoalCue: Equatable {
     let kind: NextGoalKind
     let title: String
     let detail: String
     /// 0...1 while saving up; nil once the player can get it.
     let progress: Double?
     /// Builder Bucks still missing. 0 once the player can get it.
     var shortfall = 0
 }

// MARK: - Catalog

 enum Phase3Catalog {
     // MARK: Golden Nail

     /// Base seconds between spawn attempts.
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

     // MARK: Golden Nail math

     static func goldenNailInterval(roll: Double) -> TimeInterval {
         let t = min(1, max(0, roll))
         return goldenNailBaseMinInterval + (goldenNailBaseMaxInterval - goldenNailBaseMinInterval) * t
     }
 }
