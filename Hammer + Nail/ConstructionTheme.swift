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
    static let hardHat = UIColor(red: 0.95, green: 0.72, blue: 0.12, alpha: 1)
    static let safetyOrange = UIColor(red: 0.93, green: 0.45, blue: 0.12, alpha: 1)
    static let blueprint = UIColor(red: 0.15, green: 0.35, blue: 0.55, alpha: 1)
    static let sawdust = UIColor(red: 0.93, green: 0.88, blue: 0.78, alpha: 1)
    static let steel = UIColor(red: 0.45, green: 0.48, blue: 0.52, alpha: 1)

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
