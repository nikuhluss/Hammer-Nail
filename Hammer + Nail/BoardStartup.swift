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
    /// The first frames are being drawn. Hands off.
    case warming
    case ready
}

/// Draws the scene once where nobody sees it. That is when SceneKit prepares its shaders, which can take
/// seconds on a phone that has never run this build. The view then reuses them and starts in an instant.
enum BoardRehearsal {
    /// Calls back on the main thread. Save every change to the scene first, and leave it alone until then.
    static func draw(_ scene: SCNScene, for view: SCNView, then finish: @escaping () -> Void) {
        let device = view.device
        let size = view.bounds.size
        DispatchQueue.global(qos: .userInitiated).async {
            let renderer = SCNRenderer(device: device, options: nil)
            #if DEBUG
            let hold = FirstFrameWatcher {}
            renderer.delegate = hold
            #endif
            renderer.scene = scene
            _ = renderer.snapshot(atTime: 0, with: size, antialiasingMode: .none)
            SCNTransaction.flush()
            #if DEBUG
            withExtendedLifetime(hold) {}
            #endif
            DispatchQueue.main.async(execute: finish)
        }
    }
}

/// Hears from SceneKit's render thread, and reports on the main thread once a few frames are out.
final class FirstFrameWatcher: NSObject, SCNSceneRendererDelegate {
    /// The first frame builds everything. The next ones prove it reached the screen.
    static let framesNeeded = 3
    private var frames = 0
    private let onReady: () -> Void
    #if DEBUG
    /// Opens when a frame has really started.
    let frameStarted = DispatchSemaphore(value: 0)
    #endif

    init(onReady: @escaping () -> Void) {
        self.onReady = onReady
    }

    func renderer(_ renderer: SCNSceneRenderer, willRenderScene scene: SCNScene, atTime time: TimeInterval) {
        #if DEBUG
        guard frames == 0, DemoScreenshotSeed.hasSlowFirstFrame else { return }
        frameStarted.signal()
        Thread.sleep(forTimeInterval: StallMeter.heldFrame)
        #endif
    }

    func renderer(_ renderer: SCNSceneRenderer, didRenderScene scene: SCNScene, atTime time: TimeInterval) {
        frames += 1
        guard frames == Self.framesNeeded else { return }
        DispatchQueue.main.async(execute: onReady)
    }
}

#if DEBUG
/// Watches what the main thread is stuck on while the board starts, for `LiveBoardUITests`.
/// A slow Mac stalls everything, so time alone can't tell a freeze from a busy machine. The call stack can.
final class StallMeter: @unchecked Sendable {
    static let heldFrame: TimeInterval = 12
    private static let probeEvery: TimeInterval = 0.1
    private let from = Date()

    private let lock = NSLock()
    private var lastBeat = Date()
    private var beats = 0
    private var isDone = false
    /// Longest stretch without an answer, and the longest of those spent inside SceneKit.
    private var longestStall: TimeInterval = 0
    private var longestWait: TimeInterval = 0
    private var waitStack = ""
    private var stallStack = ""
    private var timer: Timer?
    private let mainThread = MainThreadStack()

    /// Call on the main thread.
    init() {
        let timer = Timer(timeInterval: 0.05, repeats: true) { [weak self] _ in self?.beat() }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
        let probe = Thread { [self] in watch() }
        probe.qualityOfService = .userInteractive
        probe.start()
    }

    private func beat() {
        lock.withLock {
            lastBeat = Date()
            beats += 1
        }
    }

    private func watch() {
        var waitingSince: Date?
        var waitingBeat = -1
        while !lock.withLock({ isDone }) {
            Thread.sleep(forTimeInterval: Self.probeEvery)
            let (last, beat) = lock.withLock { (lastBeat, beats) }
            let stall = Date().timeIntervalSince(max(last, from))
            guard stall > 0.3 else { waitingSince = nil; continue }
            let stack = mainThread.capture()
            // The main thread may have moved on while it was being read.
            guard lock.withLock({ beats }) == beat else { waitingSince = nil; continue }
            if beat != waitingBeat { waitingSince = nil }
            waitingBeat = beat
            if stall > longestStall {
                longestStall = stall
                stallStack = stack.text
            }
            guard stack.isInSceneKit else { waitingSince = nil; continue }
            let since = waitingSince ?? Date()
            waitingSince = since
            if Date().timeIntervalSince(since) > longestWait {
                longestWait = Date().timeIntervalSince(since)
                waitStack = stack.text
            }
        }
    }

    /// Stops the clock and puts the result where a UI test can read it.
    func show(in view: UIView) {
        lock.withLock { isDone = true }
        timer?.invalidate()
        let label = UILabel(frame: CGRect(x: 0, y: 0, width: 1, height: 1))
        label.text = String(format: "%.2f", longestWait)
        label.accessibilityIdentifier = "board.sceneWait"
        label.accessibilityValue = String(format: "longest pause of any kind %.2f\n", longestStall)
            + "PAUSE\n\(stallStack)\nSCENEKIT WAIT\n\(waitStack)"
        view.addSubview(label)
    }
}

/// Reads the main thread's call stack from another thread. Simulator only.
final class MainThreadStack {
    private static let maxDepth = 60
    private let frames = UnsafeMutablePointer<UInt>.allocate(capacity: maxDepth)
    #if arch(arm64) && targetEnvironment(simulator)
    private let port = pthread_mach_thread_np(pthread_self())
    private let stackTop = UInt(bitPattern: pthread_get_stackaddr_np(pthread_self()))
    private let stackSize = UInt(pthread_get_stacksize_np(pthread_self()))
    #endif

    deinit { frames.deallocate() }

    func capture() -> (text: String, isInSceneKit: Bool) {
        #if arch(arm64) && targetEnvironment(simulator)
        var state = arm_thread_state64_t()
        var size = mach_msg_type_number_t(MemoryLayout<arm_thread_state64_t>.size / MemoryLayout<natural_t>.size)
        var depth = 0
        // Nothing here may allocate while the main thread is stopped: it could be holding malloc's lock.
        guard thread_suspend(port) == KERN_SUCCESS else { return ("", false) }
        let result = withUnsafeMutablePointer(to: &state) {
            $0.withMemoryRebound(to: natural_t.self, capacity: Int(size)) {
                thread_get_state(port, ARM_THREAD_STATE64, $0, &size)
            }
        }
        if result == KERN_SUCCESS {
            frames[0] = UInt(state.__pc)
            depth = 1
            var frame = UInt(state.__fp)
            while depth < Self.maxDepth, frame > stackTop - stackSize, frame < stackTop - 16, frame % 8 == 0,
                  let pair = UnsafePointer<UInt>(bitPattern: frame) {
                frames[depth] = pair[1]
                depth += 1
                guard pair[0] > frame else { break }
                frame = pair[0]
            }
        }
        thread_resume(port)

        var lines: [String] = []
        var isInSceneKit = false
        for index in 0..<depth {
            var info = Dl_info()
            guard dladdr(UnsafeRawPointer(bitPattern: frames[index]), &info) != 0 else { continue }
            let image = info.dli_fname.map { (String(cString: $0) as NSString).lastPathComponent } ?? "?"
            let name = info.dli_sname.map { String(cString: $0) } ?? "?"
            if image == "SceneKit" { isInSceneKit = true }
            lines.append("\(image) \(name.prefix(110))")
        }
        return (lines.joined(separator: "\n"), isInSceneKit)
        #else
        return ("", false)
        #endif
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
