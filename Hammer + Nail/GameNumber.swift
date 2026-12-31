//
//  GameNumber.swift
//  Hammer + Nail
//
//  Very long games outgrow `Int`, and Swift stops the app when that happens. Every count
//  that grows with production goes through here and stops at the ceiling instead.
//

import Foundation

enum GameNumber {
    /// Two of these still add up inside `Int`.
    static let ceiling = 4_000_000_000_000_000_000

    static func int(_ value: Double) -> Int {
        guard value < Double(ceiling) else { return ceiling }
        return value > 0 ? Int(value) : 0
    }

    static func add(_ a: Int, _ b: Int) -> Int {
        min(ceiling, min(a, ceiling) + min(b, ceiling))
    }

    static func multiply(_ a: Int, _ b: Int) -> Int {
        let product = a.multipliedReportingOverflow(by: b)
        return product.overflow ? ceiling : min(ceiling, product.partialValue)
    }
}
