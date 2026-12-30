//
//  WorkerTasks.swift
//  Hammer + Nail
//
//  What the little people behind the board are up to. Each one picks a random task,
//  works on it for a few seconds, then picks another that nobody else is doing.
//

import UIKit
import SceneKit

enum WorkerTask: String, CaseIterable, Equatable {
    case hammering, sawing, painting, sweeping, drilling, carrying, coffee

    static let nodeName = "workerTask"
    /// A stretch of one task, in seconds, give or take half of `spread`.
    static let duration: TimeInterval = 7
    static let spread: TimeInterval = 5

    /// Something new for this worker, and different from the others when there is enough to go around.
    static func next(after current: WorkerTask?, busy: Set<WorkerTask>, using random: inout some RandomNumberGenerator) -> WorkerTask {
        let fresh = allCases.filter { $0 != current }
        return (fresh.filter { !busy.contains($0) }.randomElement(using: &random) ?? fresh.randomElement(using: &random))!
    }

    /// The task a worker is doing now.
    static func current(of worker: SCNNode) -> WorkerTask? {
        worker.childNodes.lazy
            .compactMap { $0.name }
            .filter { $0.hasPrefix(nodeName) }
            .compactMap { WorkerTask(rawValue: String($0.dropFirst(nodeName.count + 1))) }
            .first
    }

    // MARK: - Putting a worker on a task

    /// Swaps the worker's arm, tool, and workpiece. `facing` is 1 or -1: the side the tool is on.
    func start(on worker: SCNNode, facing: Float, animated: Bool) {
        for old in worker.childNodes where old.name?.hasPrefix(Self.nodeName) == true {
            old.enumerateHierarchy { node, _ in node.removeAllActions() }
            old.removeFromParentNode()
        }
        let node = SCNNode()
        node.name = "\(Self.nodeName).\(rawValue)"
        build(in: node, facing: facing, animated: animated)
        node.enumerateHierarchy { child, _ in
            // Tools are laid out on the right. Mirrored by hand, because a negative scale turns shapes inside out.
            child.position.x *= facing
            child.eulerAngles.z *= facing
            child.categoryBitMask = HelperWorkshopNodes.categoryBitMask
        }
        worker.addChildNode(node)
    }

    // MARK: - Tools and motion

    private static let steel = DesignPalette.hex(0xB9C3CC)
    private static let lumber = DesignPalette.hex(0xE8B57A)

    private func build(in root: SCNNode, facing: Float, animated: Bool) {
        // Every task hangs its tool on one arm that swings from the shoulder.
        let arm = SCNNode()
        arm.position = SCNVector3(0.09, 0.3, 0.05)
        root.addChildNode(arm)
        let sleeve = add(SCNCapsule(capRadius: 0.032, height: 0.2), DesignPalette.hex(0xF2C9A0), at: SCNVector3(0.075, -0.02, 0.03), in: arm)
        sleeve.eulerAngles.z = 1.35

        func swing(_ node: SCNNode, _ angle: CGFloat, _ time: TimeInterval) {
            guard animated else { return }
            let there = SCNAction.rotateBy(x: 0, y: 0, z: angle * CGFloat(facing), duration: time)
            there.timingMode = .easeInEaseOut
            node.runAction(.repeatForever(.sequence([there, there.reversed()])))
        }
        func slide(_ node: SCNNode, _ x: CGFloat, _ y: CGFloat, _ time: TimeInterval) {
            guard animated else { return }
            let there = SCNAction.moveBy(x: x * CGFloat(facing), y: y, z: 0, duration: time)
            there.timingMode = .easeInEaseOut
            node.runAction(.repeatForever(.sequence([there, there.reversed()])))
        }

        switch self {
        case .hammering:
            _ = add(SCNBox(width: 0.24, height: 0.1, length: 0.16, chamferRadius: 0.02), Self.lumber, at: SCNVector3(0.27, 0.05, 0.08), in: root)
            _ = add(SCNCylinder(radius: 0.012, height: 0.08), Self.steel, at: SCNVector3(0.27, 0.13, 0.08), in: root)
            _ = add(SCNCylinder(radius: 0.016, height: 0.2), DesignPalette.walnutMuted, at: SCNVector3(0.17, 0.06, 0.04), in: arm)
            _ = add(SCNBox(width: 0.14, height: 0.07, length: 0.07, chamferRadius: 0.02), DesignPalette.hex(0x5E6B78), at: SCNVector3(0.18, 0.17, 0.04), in: arm)
            arm.eulerAngles.z = 0.35
            swing(arm, -0.9, 0.22)
        case .sawing:
            let log = add(SCNCapsule(capRadius: 0.06, height: 0.34), DesignPalette.wood, at: SCNVector3(0.28, 0.13, 0.08), in: root)
            log.eulerAngles.x = .pi / 2
            _ = add(SCNBox(width: 0.05, height: 0.12, length: 0.2, chamferRadius: 0.01), DesignPalette.walnutMuted, at: SCNVector3(0.28, 0.05, 0.08), in: root)
            _ = add(SCNBox(width: 0.26, height: 0.07, length: 0.015, chamferRadius: 0.005), Self.steel, at: SCNVector3(0.22, -0.08, 0.05), in: arm)
            _ = add(SCNBox(width: 0.07, height: 0.09, length: 0.03, chamferRadius: 0.01), DesignPalette.tangerine, at: SCNVector3(0.11, -0.07, 0.05), in: arm)
            slide(arm, 0.1, 0, 0.32)
        case .painting:
            _ = add(SCNBox(width: 0.05, height: 0.46, length: 0.32, chamferRadius: 0.01), DesignPalette.hex(0xFFF6E3), at: SCNVector3(0.34, 0.23, 0.02), in: root)
            _ = add(SCNBox(width: 0.055, height: 0.22, length: 0.33, chamferRadius: 0.01), DesignPalette.hex(0x3FA7A0), at: SCNVector3(0.34, 0.11, 0.02), in: root)
            _ = add(SCNCylinder(radius: 0.012, height: 0.14), DesignPalette.walnutMuted, at: SCNVector3(0.17, 0.02, 0.05), in: arm)
            let roller = add(SCNCylinder(radius: 0.032, height: 0.14), DesignPalette.hex(0x3FA7A0), at: SCNVector3(0.19, 0.1, 0.05), in: arm)
            roller.eulerAngles.x = .pi / 2
            slide(arm, 0, -0.16, 0.6)
        case .sweeping:
            let broom = SCNNode()
            broom.position = SCNVector3(0.15, 0, 0.05)
            arm.addChildNode(broom)
            _ = add(SCNCylinder(radius: 0.013, height: 0.44), DesignPalette.walnutMuted, at: SCNVector3(0, -0.06, 0), in: broom)
            _ = add(SCNBox(width: 0.15, height: 0.06, length: 0.08, chamferRadius: 0.015), DesignPalette.hex(0xF4B81F), at: SCNVector3(0, -0.27, 0), in: broom)
            for (x, size) in [(0.3, 0.035), (0.36, 0.025), (0.34, 0.02)] as [(Float, CGFloat)] {
                _ = add(SCNSphere(radius: size), Self.lumber, at: SCNVector3(x, 0.02, 0.1), in: root)
            }
            broom.eulerAngles.z = -0.3
            swing(broom, 0.6, 0.45)
        case .drilling:
            _ = add(SCNBox(width: 0.08, height: 0.5, length: 0.1, chamferRadius: 0.01), Self.lumber, at: SCNVector3(0.38, 0.25, 0.06), in: root)
            _ = add(SCNBox(width: 0.12, height: 0.07, length: 0.06, chamferRadius: 0.025), DesignPalette.hex(0xF4B81F), at: SCNVector3(0.17, 0.02, 0.04), in: arm)
            let bit = add(SCNCylinder(radius: 0.012, height: 0.09), Self.steel, at: SCNVector3(0.26, 0.02, 0.04), in: arm)
            bit.eulerAngles.z = .pi / 2
            slide(arm, 0.03, 0.01, 0.07)
        case .carrying:
            // Plank on the shoulder, so the whole worker marches on the spot.
            _ = add(SCNBox(width: 0.7, height: 0.05, length: 0.1, chamferRadius: 0.015), Self.lumber, at: SCNVector3(0, 0.33, 0.14), in: root)
            arm.eulerAngles.z = 0.3
            slide(root, 0.05, 0.05, 0.3)
        case .coffee:
            _ = add(SCNCylinder(radius: 0.04, height: 0.075), DesignPalette.hex(0xD9503F), at: SCNVector3(0.16, 0.03, 0.05), in: arm)
            _ = add(SCNTorus(ringRadius: 0.025, pipeRadius: 0.008), DesignPalette.hex(0xD9503F), at: SCNVector3(0.205, 0.03, 0.05), in: arm)
                .eulerAngles.x = .pi / 2
            swing(arm, 0.5, 1.1)
        }
    }

    private func add(_ geometry: SCNGeometry, _ color: UIColor, at position: SCNVector3, in root: SCNNode) -> SCNNode {
        HelperWorkshopNodes.part(geometry, color, at: position, in: root)
    }
}

/// Decides who changes task, and when. Call it from the idle tick, on the main thread.
/// Never swap tasks from an `SCNAction`: those run on SceneKit's render thread and catch up on missed
/// time, so swaps pile up faster than they are cleaned away and the whole app freezes.
struct WorkerShift {
    private var due: [String: Date] = [:]

    /// Moves at most one worker to a new task, so the work is spread over several ticks.
    mutating func tick(in scene: SCNScene, now: Date) {
        guard let root = scene.rootNode.childNode(withName: HelperWorkshopNodes.rootName, recursively: false) else { return }
        var random = SystemRandomNumberGenerator()
        let workers = root.childNodes.filter { WorkerTask.current(of: $0) != nil }
        var hasSwapped = false
        for worker in workers {
            guard let name = worker.name else { continue }
            if let time = due[name], now < time { continue }
            if due[name] != nil {
                guard !hasSwapped else { continue }
                hasSwapped = true
                let busy = Set(workers.filter { $0 !== worker }.compactMap(WorkerTask.current))
                WorkerTask.next(after: WorkerTask.current(of: worker), busy: busy, using: &random)
                    .start(on: worker, facing: worker.position.x < 0 ? -1 : 1, animated: true)
            }
            due[name] = now.addingTimeInterval(WorkerTask.duration + .random(in: -0.5...0.5) * WorkerTask.spread)
        }
    }
}

/// The little building behind the nail. It goes up piece by piece with the current job.
enum JobsiteProject {
    static let rootName = "jobsiteProject"
    static let pieceCount = 14

    /// Pieces standing at `progress` (0...1). The last one waits for the job to finish.
    static func visiblePieces(progress: Double) -> Int {
        min(pieceCount, max(0, Int(progress * Double(pieceCount + 1))))
    }

    static func sync(in scene: SCNScene, progress: Double) {
        let root = scene.rootNode.childNode(withName: rootName, recursively: false) ?? make(in: scene)
        let visible = visiblePieces(progress: progress)
        for (index, piece) in root.childNodes.enumerated() where piece.isHidden != (index >= visible) {
            piece.isHidden = index >= visible
        }
    }

    private static func make(in scene: SCNScene) -> SCNNode {
        let root = SCNNode()
        root.name = rootName
        root.position = SCNVector3(0, -0.45, -2.6)
        let stud = DesignPalette.hex(0xE8C491), beam = DesignPalette.hex(0xD9A766), roof = DesignPalette.hex(0xE88A76)
        func box(_ w: CGFloat, _ h: CGFloat, _ x: Float, _ y: Float, _ color: UIColor, tilt: Float = 0) {
            let node = HelperWorkshopNodes.part(
                SCNBox(width: w, height: h, length: 0.12, chamferRadius: 0.02), color, at: SCNVector3(x, y, 0), in: root
            )
            node.eulerAngles.z = tilt
            node.isHidden = true
        }
        box(1.5, 0.08, 0, 0.04, beam)
        for x: Float in [-0.7, 0.7, -0.35, 0.35, 0] { box(0.08, 0.84, x, 0.5, stud) }
        box(1.6, 0.08, 0, 0.95, beam)
        box(0.08, 0.5, 0, 1.23, stud)
        box(1.02, 0.08, -0.43, 1.22, beam, tilt: 0.6)
        box(1.02, 0.08, 0.43, 1.22, beam, tilt: -0.6)
        box(1.4, 0.24, 0, 0.2, DesignPalette.hex(0xF3DDB3))
        box(1.4, 0.24, 0, 0.46, DesignPalette.hex(0xF3DDB3))
        box(1.1, 0.12, -0.46, 1.3, roof, tilt: 0.6)
        box(1.1, 0.12, 0.46, 1.3, roof, tilt: -0.6)
        root.enumerateHierarchy { node, _ in node.categoryBitMask = HelperWorkshopNodes.categoryBitMask }
        scene.rootNode.addChildNode(root)
        return root
    }
}
