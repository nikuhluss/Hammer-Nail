//
//  HammerSide.swift
//  Hammer + Nail
//
//  Left / right hammer handedness — pure layout helpers for the 3D scene.
//

import Foundation
import SceneKit

/// Which side of the nail/board the hammer rests and swings from.
enum HammerSide: String, CaseIterable, Codable, Equatable, Sendable {
    /// Default — hammer on the right of the nail (existing behavior).
    case right
    /// Mirrored — hammer on the left of the nail, swinging inward.
    case left

    var displayName: String {
        switch self {
        case .right: return "Right hand"
        case .left: return "Left hand"
        }
    }

    var accessibilityName: String {
        switch self {
        case .right: return "Right-Handed"
        case .left: return "Left-Handed"
        }
    }

    /// +1 for right, −1 for left — used to mirror X and Z-tilt.
    var lateralSign: Float {
        self == .right ? 1 : -1
    }

    static var `default`: HammerSide { .right }
}

/// Rest / swing transforms for the main SceneKit hammer.
/// Values match the historical right-handed layout; left mirrors X and Z tilt.
enum HammerSideLayout {
    /// Root node offset from scene origin (right-handed baseline).
    static let restRootX: Float = 0.1
    static let restRootY: Float = 0.2
    /// Pivot offset from hammer root — places the grip to the side of the nail.
    static let pivotLocalX: Float = 1.5
    /// Slight cocked rest angle (radians).
    static let restTiltZ: Float = .pi / 12
    /// Peak swing angle that brings the head onto the nail (radians).
    static let swingTiltZ: Float = .pi / 2.5

    static func rootPosition(side: HammerSide) -> SCNVector3 {
        SCNVector3(restRootX * side.lateralSign, restRootY, 0)
    }

    static func pivotLocalPosition(side: HammerSide) -> SCNVector3 {
        SCNVector3(pivotLocalX * side.lateralSign, 0, 0)
    }

    static func restEuler(side: HammerSide) -> SCNVector3 {
        SCNVector3(0, 0, restEulerZ(side: side))
    }

    static func restEulerZ(side: HammerSide) -> Float {
        restTiltZ * side.lateralSign
    }

    static func swingEulerZ(side: HammerSide) -> Float {
        swingTiltZ * side.lateralSign
    }
}

extension Notification.Name {
    /// Posted on the main thread when Jobsite Settings changes hammer side.
    static let hammerSideDidChange = Notification.Name("HammerNail.hammerSideDidChange")
}

/// Where the Shop nail tab peeks from — always opposite the hammer.
enum NailTabEdge: Equatable {
    case leading
    case trailing

    /// Hammer on the right → nail peeks from the left, and vice versa.
    static func opposite(of hammerSide: HammerSide) -> NailTabEdge {
        switch hammerSide {
        case .right: return .leading
        case .left: return .trailing
        }
    }
}
