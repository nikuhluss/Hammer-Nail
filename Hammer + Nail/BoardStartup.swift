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
        if frames == 0, DemoScreenshotSeed.hasSlowFirstFrame {
            StallMeter.heldFrom = Date()
            Thread.sleep(forTimeInterval: StallMeter.heldFrame)
            StallMeter.heldUntil = Date()
        }
        #endif
    }

    func renderer(_ renderer: SCNSceneRenderer, didRenderScene scene: SCNScene, atTime time: TimeInterval) {
        frames += 1
        guard frames == Self.framesNeeded else { return }
        DispatchQueue.main.async(execute: onReady)
    }
}

#if DEBUG
/// Times the longest the main thread went without answering while the first frame was held back, for `LiveBoardUITests`.
final class StallMeter {
    static let heldFrame: TimeInterval = 20
    /// Written by the render thread, and read only after it reports that the board is ready.
    nonisolated(unsafe) static var heldFrom = Date.distantFuture
    nonisolated(unsafe) static var heldUntil = Date.distantPast
    private var gaps: [(from: Date, to: Date)] = []
    private var last = Date()
    private var timer: Timer?

    init() {
        let timer = Timer(timeInterval: 0.05, repeats: true) { [weak self] _ in self?.beat() }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    private func beat() {
        let now = Date()
        if now.timeIntervalSince(last) > 0.2 { gaps.append((last, now)) }
        last = now
    }

    /// Stops the clock and puts the result where a UI test can read it.
    func show(in view: UIView) {
        beat()
        timer?.invalidate()
        let longest = gaps.map { min($0.to, Self.heldUntil).timeIntervalSince(max($0.from, Self.heldFrom)) }.max() ?? 0
        let label = UILabel(frame: CGRect(x: 0, y: 0, width: 1, height: 1))
        label.text = String(format: "%.2f", max(0, longest))
        label.accessibilityIdentifier = "board.longestStall"
        view.addSubview(label)
    }
}
#endif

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
