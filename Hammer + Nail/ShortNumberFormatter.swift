//
//  ShortNumberFormatter.swift
//  Hammer + Nail
//
//  Idle-game short numbers for every on-screen value.
//  Real unit names, the same everywhere.
//

import Foundation
import UIKit

/// Every number that can grow goes through here, so one amount never has two spellings.
///
/// - `string`: tight places such as prices and rates. `999`, `1.2K`, `45.6M`, `185Qa`
/// - `words`: places with room. `45.6 million`, `185 quadrillion`
/// - `wallet`: the big counter. Every buck below a million, then `761.234 trillion`, so it always moves.
/// - `spoken`: VoiceOver.
///
/// Values are cut, never rounded up: `999,999` is `999K`, not `1M` the player doesn't have yet.
enum ShortNumberFormatter {
    struct Unit: Equatable {
        let short: String
        let name: String
    }

    /// Each one is a thousand of the one before. Counts stop at `GameNumber.ceiling`, in the quintillions.
    /// The rest are for rates and multipliers, which can go higher.
    static let units = [
        Unit(short: "K", name: "thousand"), Unit(short: "M", name: "million"), Unit(short: "B", name: "billion"),
        Unit(short: "T", name: "trillion"), Unit(short: "Qa", name: "quadrillion"), Unit(short: "Qi", name: "quintillion"),
        Unit(short: "Sx", name: "sextillion"), Unit(short: "Sp", name: "septillion"), Unit(short: "Oc", name: "octillion"),
        Unit(short: "No", name: "nonillion"), Unit(short: "Dc", name: "decillion"),
    ]

    /// Formats a non-negative integer for on-screen display.
    static func string(_ value: Int) -> String {
        string(Double(value))
    }

    /// Formats a non-negative floating value (rates, fractional idle output).
    static func string(_ value: Double) -> String {
        format(value) { "\($0)\($1.short)" }
    }

    /// The same three digits with the unit written out: `45.6 million`.
    static func words(_ value: Int) -> String {
        value < 1_000_000 ? grouped(value) : format(Double(value)) { "\($0) \($1.name)" }
    }

    static func wallet(_ value: Int) -> String {
        guard value >= 1_000_000 else { return grouped(value) }
        let (scaled, unit) = split(Double(value))
        return "\(String(format: "%.3f", cut(scaled, digits: 3))) \(unit.name)"
    }

    /// Rate line such as `1.15K/s`.
    static func rate(_ value: Double, unit: String = "/s") -> String {
        "\(string(value))\(unit)"
    }

    /// Progress pair that stays short, e.g. `53.3K / 100K`.
    static func progress(current: Int, total: Int) -> String {
        "\(string(current)) / \(string(total))"
    }

    /// VoiceOver form. Full digits while they are quick to hear, then words.
    static func spoken(_ value: Int) -> String {
        words(value)
    }

    /// Every digit, with commas: `12,500`.
    static func grouped(_ value: Int) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.locale = Locale(identifier: "en_US")
        return formatter.string(from: NSNumber(value: value)) ?? "\(value)"
    }

    /// Applies tabular (monospaced) digits so HUD/card numbers don't jitter as values change.
    static func applyTabularDigits(to label: UILabel) {
        label.font = label.font.withMonospacedDigits
    }

    // MARK: - Internals

    private static func format(_ value: Double, with unit: (String, Unit) -> String) -> String {
        let magnitude = abs(value)
        guard magnitude >= 1_000 else { return formatSmall(magnitude, signed: value < 0) }
        let (scaled, found) = split(magnitude)
        return (value < 0 ? "-" : "") + unit(formatScaled(scaled), found)
    }

    /// `45_600` → 45.6 and thousand. The last unit takes whatever is left over.
    private static func split(_ value: Double) -> (scaled: Double, unit: Unit) {
        var index = 0
        while index < units.count - 1, value >= pow(1_000, Double(index + 2)) { index += 1 }
        return (value / pow(1_000, Double(index + 1)), units[index])
    }

    /// Drops extra digits. The tiny nudge keeps 1.15, stored a hair low, from being cut to 1.14.
    private static func cut(_ value: Double, digits: Int) -> Double {
        let scale = pow(10, Double(digits))
        return (value * scale).nextUp.nextUp.rounded(.down) / scale
    }

    private static func formatSmall(_ value: Double, signed: Bool) -> String {
        let sign = signed ? "-" : ""
        if value >= 100 || value == value.rounded() {
            return "\(sign)\(min(999, Int(value.rounded())))"
        }
        if value >= 10 {
            return "\(sign)\(trimTrailingZero(String(format: "%.1f", value)))"
        }
        if value >= 0.1 {
            return "\(sign)\(trimTrailingZero(String(format: "%.2f", value)))"
        }
        if value > 0 {
            return "\(sign)\(String(format: "%.2f", value))"
        }
        return "\(sign)0"
    }

    /// Prefer at most 4 characters before the suffix: `1.2`, `45.6`, `185`.
    private static func formatScaled(_ scaled: Double) -> String {
        if scaled >= 100 {
            return String(format: "%.0f", cut(scaled, digits: 0))
        }
        if scaled >= 10 {
            return trimTrailingZero(String(format: "%.1f", cut(scaled, digits: 1)))
        }
        return trimTrailingZero(String(format: "%.2f", cut(scaled, digits: 2)))
    }

    private static func trimTrailingZero(_ text: String) -> String {
        guard text.contains(".") else { return text }
        var result = text
        while result.last == "0" {
            result.removeLast()
        }
        if result.last == "." {
            result.removeLast()
        }
        return result
    }
}

extension UIFont {
    /// Rounded fonts with fixed-width digits for stable HUD/card layout.
    var withMonospacedDigits: UIFont {
        let features: [[UIFontDescriptor.FeatureKey: Int]] = [
            [
                .featureIdentifier: kNumberSpacingType,
                .typeIdentifier: kMonospacedNumbersSelector
            ]
        ]
        let descriptor = fontDescriptor.addingAttributes([
            .featureSettings: features
        ])
        return UIFont(descriptor: descriptor, size: pointSize)
    }
}
