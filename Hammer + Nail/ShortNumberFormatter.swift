//
//  ShortNumberFormatter.swift
//  Hammer + Nail
//
//  Idle-game short numbers for every on-screen value.
//  Max ~4 significant characters + suffix so labels never overflow.
//

import Foundation
import UIKit

/// Compact number display used by HUD, Yard/Shop cards, Progress, banners, and celebrations.
///
/// Scheme (documented in `docs/simplified-ux.md`):
/// - Under 1,000: plain digits (`999`)
/// - Then `K`, `M`, `B`, `T`
/// - Beyond one trillion: two-letter suffixes `aa`, `ab`, … `az`, `ba`, … (base-26),
///   each step another ×1,000 — same pattern many idle games use after T.
enum ShortNumberFormatter {
    /// Standard thousand-based suffixes before the letter ladder.
    private static let namedSuffixes = ["", "K", "M", "B", "T"]

    /// Formats a non-negative integer for on-screen display.
    static func string(_ value: Int) -> String {
        string(Double(value))
    }

    /// Formats a non-negative floating value (rates, fractional idle output).
    static func string(_ value: Double) -> String {
        let magnitude = abs(value)
        if magnitude < 1_000 {
            return formatSmall(magnitude, signed: value < 0)
        }

        var tier = 0
        var scaled = magnitude
        while scaled >= 1_000 {
            scaled /= 1_000
            tier += 1
        }

        let suffix = suffix(forTier: tier)
        let body = formatScaled(scaled)
        let sign = value < 0 ? "-" : ""
        return "\(sign)\(body)\(suffix)"
    }

    /// Rate line such as `1.15K/s`.
    static func rate(_ value: Double, unit: String = "/s") -> String {
        "\(string(value))\(unit)"
    }

    /// Progress pair that stays short, e.g. `53.3K/100K` or `53%` when `asPercent` is true.
    static func progress(current: Int, total: Int, asPercent: Bool = false) -> String {
        guard total > 0 else { return asPercent ? "0%" : "\(string(current))/0" }
        if asPercent {
            let pct = min(100, Int((Double(current) / Double(total) * 100).rounded(.down)))
            return "\(pct)%"
        }
        return "\(string(current))/\(string(total))"
    }

    /// Spoken / VoiceOver form that keeps full precision with grouping separators.
    static func spoken(_ value: Int) -> String {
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

    private static func suffix(forTier tier: Int) -> String {
        if tier < namedSuffixes.count {
            return namedSuffixes[tier]
        }
        // tier 0 = ones, 1 = K … 4 = T; letter ladder starts at tier 5 → aa, ab, …
        // Excel-style columns offset so 0 → aa (same idea as many idle games after T).
        var n = (tier - namedSuffixes.count) + 27
        var letters: [Character] = []
        while n > 0 {
            n -= 1
            letters.append(Character(UnicodeScalar(97 + (n % 26))!))
            n /= 26
        }
        return String(letters.reversed())
    }

    private static func formatSmall(_ value: Double, signed: Bool) -> String {
        let sign = signed ? "-" : ""
        if value >= 100 || value == value.rounded() {
            return "\(sign)\(Int(value.rounded()))"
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
            return "\(Int(scaled.rounded()))"
        }
        if scaled >= 10 {
            return trimTrailingZero(String(format: "%.1f", scaled))
        }
        return trimTrailingZero(String(format: "%.2f", scaled))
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
