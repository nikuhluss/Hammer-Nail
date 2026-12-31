//
//  BoardStartup.swift
//  Hammer + Nail
//
//  Keeps the game playable while the 3D board draws its first frames.
//

import SceneKit
import UIKit

/// SceneKit locks the scene while it draws, and the first frames after an install can take seconds.
/// Touching the scene from the main thread in that time freezes every button, so nothing may touch it
/// until the board is `ready`.
enum BoardPhase {
    /// Being put together in `viewDidLoad`. Nothing is drawing yet, so changes are free.
    case building
    /// The first frames are on their way. Hands off.
    case warming
    case ready
}

/// Hears from SceneKit's render thread, and reports on the main thread once a few frames are out.
final class FirstFrameWatcher: NSObject, SCNSceneRendererDelegate {
    /// The first frame builds everything. The next ones prove it reached the screen.
    static let framesNeeded = 3
    private var frames = 0
    private let onReady: () -> Void

    init(onReady: @escaping () -> Void) {
        self.onReady = onReady
    }

    func renderer(_ renderer: SCNSceneRenderer, willRenderScene scene: SCNScene, atTime time: TimeInterval) {
        #if DEBUG
        if frames == 0, DemoScreenshotSeed.hasSlowFirstFrame { Thread.sleep(forTimeInterval: 25) }
        #endif
    }

    func renderer(_ renderer: SCNSceneRenderer, didRenderScene scene: SCNScene, atTime time: TimeInterval) {
        frames += 1
        guard frames == Self.framesNeeded else { return }
        DispatchQueue.main.async(execute: onReady)
    }
}

/// Where the nail is on screen. Worked out by hand, because asking SceneKit waits for the frame being drawn.
enum BoardCamera {
    static let position = SCNVector3(x: 0, y: 1, z: 8)
    static let pitch: Float = -0.1
    /// Vertical, in degrees.
    static let fieldOfView: Double = 60

    /// The point on screen for a spot at height `y` in the middle of the board.
    static func screenPoint(worldY y: Float, in size: CGSize) -> CGPoint {
        let up = Double(y) - Double(position.y), away = Double(position.z), tilt = Double(-pitch)
        let height = up * cos(tilt) + away * sin(tilt)
        let depth = away * cos(tilt) - up * sin(tilt)
        let offset = height / depth / tan(fieldOfView * .pi / 360)
        return CGPoint(x: size.width / 2, y: size.height / 2 * (1 - offset))
    }
}
