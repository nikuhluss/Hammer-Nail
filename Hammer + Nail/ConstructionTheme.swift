//
//  ConstructionTheme.swift
//  Hammer + Nail
//
//  Shared construction-site colors and formatting helpers.
//

import UIKit

enum ConstructionTheme {
    static let wood = UIColor(red: 0.55, green: 0.36, blue: 0.20, alpha: 1)
    static let darkWood = UIColor(red: 0.32, green: 0.20, blue: 0.10, alpha: 1)
    /// Near-black wood ink for primary body text on light cards (high contrast).
    static let ink = UIColor(red: 0.14, green: 0.09, blue: 0.05, alpha: 1)
    /// Secondary copy that stays readable on sawdust / white cards (~7:1 on white).
    static let inkSecondary = UIColor(red: 0.28, green: 0.20, blue: 0.14, alpha: 1)
    static let hardHat = UIColor(red: 0.95, green: 0.72, blue: 0.12, alpha: 1)
    static let safetyOrange = UIColor(red: 0.93, green: 0.45, blue: 0.12, alpha: 1)
    static let blueprint = UIColor(red: 0.10, green: 0.28, blue: 0.48, alpha: 1)
    static let sawdust = UIColor(red: 0.93, green: 0.88, blue: 0.78, alpha: 1)
    static let steel = UIColor(red: 0.45, green: 0.48, blue: 0.52, alpha: 1)
    /// Opaque card fill — translucent white washed out secondary text.
    static let cardFill = UIColor(red: 0.99, green: 0.97, blue: 0.93, alpha: 1)

    // MARK: - Dynamic Type (Contractor Yard / Shop readability)

    static func yardTitleFont() -> UIFont {
        preferredFont(textStyle: .headline, weight: .semibold)
    }

    static func yardBodyFont() -> UIFont {
        preferredFont(textStyle: .subheadline, weight: .regular)
    }

    static func yardMetaFont() -> UIFont {
        preferredFont(textStyle: .footnote, weight: .medium)
    }

    static func yardHeaderFont() -> UIFont {
        preferredFont(textStyle: .title3, weight: .bold)
    }

    static func yardSectionFont() -> UIFont {
        preferredFont(textStyle: .footnote, weight: .semibold)
    }

    static func yardBuyFont() -> UIFont {
        preferredFont(textStyle: .subheadline, weight: .bold)
    }

    /// Bold modal / overlay titles (Menu, Customize) — stays dark on light panels in Dark Mode.
    static func menuTitleFont() -> UIFont {
        preferredFont(textStyle: .title2, weight: .bold)
    }

    static func menuOptionFont() -> UIFont {
        preferredFont(textStyle: .body, weight: .semibold)
    }

    static func navigationTitleFont() -> UIFont {
        preferredFont(textStyle: .headline, weight: .bold)
    }

    static func shopPriceFont() -> UIFont {
        preferredFont(textStyle: .headline, weight: .bold)
    }

    private static func preferredFont(textStyle: UIFont.TextStyle, weight: UIFont.Weight) -> UIFont {
        let base = UIFont.preferredFont(forTextStyle: textStyle)
        let descriptor = base.fontDescriptor.addingAttributes([
            .traits: [UIFontDescriptor.TraitKey.weight: weight]
        ])
        return UIFont(descriptor: descriptor, size: base.pointSize)
    }

    /// Opaque high-contrast bar chrome shared by Shop / Yard / Settings modals.
    static func makeReadableNavigationBarAppearance() -> UINavigationBarAppearance {
        let appearance = UINavigationBarAppearance()
        appearance.configureWithOpaqueBackground()
        appearance.backgroundColor = cardFill
        appearance.backgroundEffect = nil
        appearance.shadowColor = UIColor(white: 0.75, alpha: 1)
        let titleAttributes: [NSAttributedString.Key: Any] = [
            .foregroundColor: ink,
            .font: navigationTitleFont()
        ]
        appearance.titleTextAttributes = titleAttributes
        appearance.largeTitleTextAttributes = titleAttributes
        return appearance
    }

    /// Applies opaque high-contrast navigation bar styling for modal sheets.
    static func applyReadableNavigationBar(to navigationController: UINavigationController) {
        let appearance = makeReadableNavigationBarAppearance()
        let bar = navigationController.navigationBar
        bar.standardAppearance = appearance
        bar.scrollEdgeAppearance = appearance
        bar.compactAppearance = appearance
        if #available(iOS 15.0, *) {
            bar.compactScrollEdgeAppearance = appearance
        }
        bar.tintColor = blueprint
        bar.isTranslucent = false
        bar.prefersLargeTitles = false
    }

    static func formatBucks(_ value: Int) -> String {
        if value >= 1_000_000 {
            return String(format: "%.1fM", Double(value) / 1_000_000)
        }
        if value >= 10_000 {
            return String(format: "%.1fK", Double(value) / 1_000)
        }
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        return formatter.string(from: NSNumber(value: value)) ?? "\(value)"
    }

    static func formatNailsPerSecond(_ value: Double) -> String {
        if value < 0.1 {
            return String(format: "%.2f", value)
        }
        if value < 10 {
            return String(format: "%.1f", value)
        }
        return String(format: "%.0f", value)
    }

    static func formatDuration(_ seconds: TimeInterval) -> String {
        let total = Int(seconds.rounded())
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        if hours > 0 {
            return "\(hours)h \(minutes)m"
        }
        if minutes > 0 {
            return "\(minutes)m"
        }
        return "\(max(total, 1))s"
    }
}

/// Pure formatting for Contractor Yard rows — unit-tested without UIKit cells.
enum YardRowCopy {
    enum Kind: Equatable {
        case handle(name: String, detail: String, state: HandleState)
        case helper(name: String, owned: Int, detail: String)
        case job(name: String, detail: String, state: JobState)
    }

    enum HandleState: Equatable {
        case owned
        case nextAffordable
        case nextUnaffordable
        case locked
    }

    enum JobState: Equatable {
        case current
        case completed
        case unlocked
        case locked
    }

    static func handleDetail(nailsPerHit: Int, blurb: String) -> String {
        "\(nailsPerHit) nails/hit — \(blurb)"
    }

    static func helperTitle(name: String, owned: Int) -> String {
        "\(name)  ×\(owned)"
    }

    static func helperDetail(nailsPerSecond: Double, blurb: String) -> String {
        "+\(ConstructionTheme.formatNailsPerSecond(nailsPerSecond))/s each — \(blurb)"
    }

    static func jobCurrentDetail(progress: Int, required: Int, reward: Int) -> String {
        "\(progress)/\(required) nails · Pays \(reward) Builder Bucks"
    }

    static func jobCompletedDetail(reward: Int) -> String {
        "Completed · +\(reward) Builder Bucks"
    }

    static func jobUnlockedDetail(required: Int, reward: Int) -> String {
        "\(required) nails · \(reward) Builder Bucks"
    }

    static func buyButtonTitle(cost: Int) -> String {
        "\(ConstructionTheme.formatBucks(cost)) BB"
    }
}

/// Pure Shop row / section copy — unit-tested without StoreKit Product cells.
enum ShopRowCopy {
    static func sectionHeader(for section: Int, hasProducts: Bool) -> String? {
        guard hasProducts else { return nil }
        switch section {
        case 0: return "PRO TOOLS"
        case 1: return "SUPPLY CRATES (BUILDER BUCKS)"
        case 2: return "HAMMER COLOR PACKS"
        default: return nil
        }
    }

    static func buyButtonTitle(isPurchased: Bool, isConsumable: Bool, processing: Bool) -> String {
        if processing { return "…" }
        if isPurchased && !isConsumable { return "Owned" }
        return "Buy"
    }

    static func ownedBadgeTitle() -> String { "Owned" }
}
