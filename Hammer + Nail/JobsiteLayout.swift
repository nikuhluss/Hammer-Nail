//
//  JobsiteLayout.swift
//  Hammer + Nail
//
//  The rules that keep every button reachable. Pure geometry, so it is tested without a screen.
//
//  1. Every control has its own space. Two controls never overlap.
//  2. Every control is at least 44 points tall and wide.
//  3. Messages never take touches, and never sit on top of a control.
//  4. The Golden Nail only lands in the play area, above everything else in it.
//

import Foundation

enum JobsiteLayout {
    /// Apple's minimum comfortable touch target.
    static let minimumTarget: CGFloat = 44
    static let goldenNailSide: CGFloat = 72
    /// Clear space between the Golden Nail and the edge of the play area.
    static let goldenNailMargin: CGFloat = 12

    /// Center for a new Golden Nail. `roll` is two values from 0 to 1.
    static func goldenNailCenter(in playArea: CGRect, roll: (x: Double, y: Double)) -> CGPoint {
        func pick(_ low: CGFloat, _ high: CGFloat, _ roll: Double) -> CGFloat {
            let inset = goldenNailSide / 2 + goldenNailMargin
            // Too tight for a choice: use the middle.
            guard high - low > inset * 2 else { return (low + high) / 2 }
            return low + inset + (high - low - inset * 2) * CGFloat(min(max(roll, 0), 1))
        }
        return CGPoint(
            x: pick(playArea.minX, playArea.maxX, roll.x),
            y: pick(playArea.minY, playArea.maxY, roll.y)
        )
    }
}

/// One control on screen, in the coordinates of the whole screen.
struct TapTarget: Equatable {
    let name: String
    let frame: CGRect
}

enum TapTargetAudit {
    /// Every broken layout rule in plain words. Empty means each control can be tapped.
    static func problems(_ targets: [TapTarget]) -> [String] {
        let minimum = JobsiteLayout.minimumTarget - 0.5
        var found = targets
            .filter { $0.frame.width < minimum || $0.frame.height < minimum }
            .map { "\($0.name) is only \(Int($0.frame.width))×\(Int($0.frame.height))" }
        for (index, first) in targets.enumerated() {
            for second in targets[(index + 1)...] {
                // Shared edges and rounding are fine.
                let overlap = first.frame.insetBy(dx: 0.5, dy: 0.5).intersection(second.frame.insetBy(dx: 0.5, dy: 0.5))
                if !overlap.isNull, !overlap.isEmpty { found.append("\(first.name) overlaps \(second.name)") }
            }
        }
        return found
    }
}
