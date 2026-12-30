//
//  HelperWorkshopNodes.swift
//  Hammer + Nail
//
//  Lightweight stylized SceneKit figures for hired helpers around the board.
//

import UIKit
import SceneKit

enum HelperWorkshopNodes {
    static let rootName = "helpersRoot"
    private static let idleActionKey = "helperIdleBob"
    /// Figures carry only this bit, so tap hit-tests that skip it reach the nail and board behind them.
    static let categoryBitMask = 1 << 1

    private struct Placement {
        let position: SCNVector3
        var scale: Float = 1
        var yaw: Float = 0
    }

    private static let boardTopY: Float = -0.25
    private static let groundY: Float = -1.75

    /// Fixed spots per helper type: behind and beside the nail, never between it and the camera.
    private static let placements: [String: [Placement]] = [
        "apprentice": [
            Placement(position: SCNVector3(-1.0, boardTopY, -0.7), scale: 0.85),
            Placement(position: SCNVector3(1.0, boardTopY, -0.7), scale: 0.85),
        ],
        "nailgun": [
            Placement(position: SCNVector3(-0.65, boardTopY, -0.4), scale: 0.8),
            Placement(position: SCNVector3(0.65, boardTopY, -0.4), scale: 0.8, yaw: .pi),
        ],
        "framing": [
            Placement(position: SCNVector3(-0.8, -0.35, -1.6), scale: 0.9),
            Placement(position: SCNVector3(0.8, -0.35, -1.6), scale: 0.9),
        ],
        "pneumatic": [
            Placement(position: SCNVector3(-1.3, boardTopY, -0.3), scale: 0.8),
            Placement(position: SCNVector3(1.3, boardTopY, -0.3), scale: 0.8, yaw: .pi),
        ],
        "crane": [
            Placement(position: SCNVector3(-2.0, groundY, -0.9), scale: 2),
            Placement(position: SCNVector3(2.0, groundY, -0.9), scale: 2, yaw: .pi),
        ],
        // Behind the board, tall enough to show over it.
        "sawmill": [
            Placement(position: SCNVector3(-1.45, -0.55, -2.7), scale: 1.2),
            Placement(position: SCNVector3(1.45, -0.55, -2.7), scale: 1.2),
        ],
        "prefab": [
            Placement(position: SCNVector3(-1.75, -0.2, -4), scale: 1.6),
            Placement(position: SCNVector3(1.75, -0.2, -4), scale: 1.6),
        ],
        "robots": [
            Placement(position: SCNVector3(-1.5, -0.35, -1.4), scale: 0.95),
            Placement(position: SCNVector3(1.5, -0.35, -1.4), scale: 0.95),
        ],
    ]

    /// The helpers with hands. Everyone else is a machine and just hums along.
    static let people = ["apprentice", "framing", "robots"]

    /// One figure once hired, and a second at 10.
    static func visibleFigureCount(owned: Int) -> Int {
        guard owned > 0 else { return 0 }
        return owned < 10 ? 1 : 2
    }

    /// Adds and removes only what changed. This runs on every hit and idle tick, so existing
    /// figures must be left alone or their animation would keep restarting.
    static func sync(in scene: SCNScene, helperCounts: [String: Int]) {
        let root: SCNNode
        if let existing = scene.rootNode.childNode(withName: rootName, recursively: false) {
            root = existing
        } else {
            root = SCNNode()
            root.name = rootName
            scene.rootNode.addChildNode(root)
        }

        for (typeIndex, helper) in GameCatalog.helpers.enumerated() {
            let visible = visibleFigureCount(owned: helperCounts[helper.id] ?? 0)
            for (copy, placement) in (placements[helper.id] ?? []).enumerated() {
                let name = "helper-\(helper.id)-\(copy)"
                let existing = root.childNode(withName: name, recursively: false)
                if copy >= visible {
                    existing?.removeFromParentNode()
                } else if existing == nil {
                    let figure = makeFigure(for: helper.id, variant: copy)
                    figure.name = name
                    figure.position = placement.position
                    figure.scale = SCNVector3(placement.scale, placement.scale, placement.scale)
                    figure.eulerAngles.y = placement.yaw
                    figure.enumerateHierarchy { node, _ in node.categoryBitMask = categoryBitMask }
                    let isMoving = !UIAccessibility.isReduceMotionEnabled
                    if let person = people.firstIndex(of: helper.id) {
                        // Tools point away from the nail, so nothing is held in front of it.
                        let facing: Float = placement.position.x < 0 ? -1 : 1
                        let tasks = WorkerTask.allCases
                        tasks[(person * 2 + copy) % tasks.count].start(on: figure, facing: facing, animated: isMoving)
                        if isMoving { WorkerTask.keepBusy(figure, facing: facing) }
                    } else if isMoving {
                        applyIdleBob(to: figure, phase: Double(typeIndex * 2 + copy) * 0.37)
                    }
                    root.addChildNode(figure)
                }
            }
        }
    }

    // MARK: - Figures

    private static func makeFigure(for helperID: String, variant: Int) -> SCNNode {
        switch helperID {
        case "apprentice":
            return makeApprentice(tintShift: variant)
        case "nailgun":
            return makeNailGun()
        case "framing":
            return makeFramingCrew(tintShift: variant)
        case "pneumatic":
            return makePneumaticRig()
        case "crane":
            return makeCraneCrew()
        case "sawmill":
            return makeSawmill()
        case "prefab":
            return makePrefabFactory()
        case "robots":
            return makeRobot(tintShift: variant)
        default:
            return makeApprentice(tintShift: variant)
        }
    }

    static func part(_ geometry: SCNGeometry, _ color: UIColor, at position: SCNVector3, in root: SCNNode) -> SCNNode {
        geometry.materials = [solid(color)]
        let node = SCNNode(geometry: geometry)
        node.position = position
        root.addChildNode(node)
        return node
    }

    private static func sphere(_ radius: CGFloat) -> SCNSphere {
        let sphere = SCNSphere(radius: radius)
        sphere.segmentCount = 16
        return sphere
    }

    /// Round-headed worker with a domed hard hat and two dot eyes.
    private static func makeWorker(body: UIColor, skin: UIColor, hat: UIColor, size: Float) -> SCNNode {
        let root = SCNNode()
        let s = CGFloat(size)
        _ = part(SCNCapsule(capRadius: 0.11 * s, height: 0.36 * s), body, at: SCNVector3(0, 0.18 * size, 0), in: root)
        _ = part(sphere(0.12 * s), skin, at: SCNVector3(0, 0.43 * size, 0), in: root)
        let dome = part(sphere(0.125 * s), hat, at: SCNVector3(0, 0.49 * size, 0), in: root)
        dome.scale = SCNVector3(1, 0.7, 1)
        _ = part(SCNCylinder(radius: 0.145 * s, height: 0.025 * s), hat, at: SCNVector3(0, 0.485 * size, 0.01), in: root)
        for x: Float in [-0.042, 0.042] {
            _ = part(sphere(0.016 * s), DesignPalette.outline, at: SCNVector3(x * size, 0.43 * size, 0.11 * size), in: root)
        }
        return root
    }

    private static func makeApprentice(tintShift: Int) -> SCNNode {
        makeWorker(
            body: tintShift == 0 ? DesignPalette.blueprintSoft : DesignPalette.sageSoft,
            skin: DesignPalette.hex(0xF2C9A0), hat: DesignPalette.hex(0xF4B81F), size: 1
        )
    }

    private static func makeNailGun() -> SCNNode {
        let root = SCNNode()
        _ = part(SCNBox(width: 0.34, height: 0.16, length: 0.18, chamferRadius: 0.07), DesignPalette.hex(0xF4B81F), at: SCNVector3(0, 0.12, 0), in: root)
        _ = part(SCNBox(width: 0.18, height: 0.08, length: 0.08, chamferRadius: 0.035), DesignPalette.tangerine, at: SCNVector3(0.22, 0.12, 0), in: root)
        return root
    }

    private static func makeFramingCrew(tintShift: Int) -> SCNNode {
        makeWorker(
            body: tintShift % 2 == 0 ? DesignPalette.tangerine : DesignPalette.blueprintSoft,
            skin: DesignPalette.hex(0xD9A47C), hat: DesignPalette.hex(0xF4B81F), size: 1.15
        )
    }

    private static func makePneumaticRig() -> SCNNode {
        let root = SCNNode()
        _ = part(SCNCapsule(capRadius: 0.14, height: 0.38), DesignPalette.hex(0xE8735F), at: SCNVector3(0, 0.19, 0), in: root)
        let hose = part(SCNTorus(ringRadius: 0.16, pipeRadius: 0.025), DesignPalette.walnutMuted, at: SCNVector3(0.18, 0.22, 0), in: root)
        hose.eulerAngles = SCNVector3(0, 0, Float.pi / 2)
        return root
    }

    private static func makeCraneCrew() -> SCNNode {
        let root = SCNNode()
        _ = part(SCNBox(width: 0.3, height: 0.12, length: 0.3, chamferRadius: 0.05), DesignPalette.hex(0xF4B81F), at: SCNVector3(0, 0.06, 0), in: root)
        _ = part(SCNBox(width: 0.07, height: 0.55, length: 0.07, chamferRadius: 0.025), DesignPalette.honeyShade, at: SCNVector3(0, 0.35, 0), in: root)
        _ = part(SCNBox(width: 0.5, height: 0.06, length: 0.06, chamferRadius: 0.025), DesignPalette.tangerine, at: SCNVector3(0.2, 0.58, 0), in: root)
        return root
    }

    private static func makeSawmill() -> SCNNode {
        let root = SCNNode()
        _ = part(SCNBox(width: 0.8, height: 0.1, length: 0.35, chamferRadius: 0.03), DesignPalette.hex(0xF4B81F), at: SCNVector3(0, 0.3, 0), in: root)
        for x: Float in [-0.3, 0.3] {
            _ = part(SCNBox(width: 0.08, height: 0.3, length: 0.3, chamferRadius: 0.02), DesignPalette.hex(0x7D8994), at: SCNVector3(x, 0.15, 0), in: root)
        }
        let blade = part(SCNCylinder(radius: 0.24, height: 0.03), DesignPalette.hex(0xB9C3CC), at: SCNVector3(0, 0.42, 0), in: root)
        blade.eulerAngles = SCNVector3(Float.pi / 2, 0, 0)
        let log = part(SCNCapsule(capRadius: 0.09, height: 0.75), DesignPalette.wood, at: SCNVector3(0, 0.43, 0.13), in: root)
        log.eulerAngles = SCNVector3(0, 0, Float.pi / 2)
        return root
    }

    private static func makePrefabFactory() -> SCNNode {
        let root = SCNNode()
        _ = part(SCNBox(width: 0.9, height: 0.42, length: 0.4, chamferRadius: 0.03), DesignPalette.hex(0x7D8994), at: SCNVector3(0, 0.21, 0), in: root)
        _ = part(SCNBox(width: 0.3, height: 0.26, length: 0.04, chamferRadius: 0.02), DesignPalette.hex(0x3F7CC4), at: SCNVector3(0.2, 0.13, 0.2), in: root)
        _ = part(SCNBox(width: 0.2, height: 0.12, length: 0.04, chamferRadius: 0.02), DesignPalette.hex(0xFFF3C4), at: SCNVector3(-0.22, 0.26, 0.2), in: root)
        for x: Float in [-0.3, 0, 0.3] {
            let roof = part(SCNPyramid(width: 0.3, height: 0.16, length: 0.4), DesignPalette.honeyShade, at: SCNVector3(x, 0.42, 0), in: root)
            roof.name = "roof"
        }
        _ = part(SCNCylinder(radius: 0.05, height: 0.4), DesignPalette.hex(0xD9503F), at: SCNVector3(0.38, 0.6, -0.1), in: root)
        return root
    }

    private static func makeRobot(tintShift: Int) -> SCNNode {
        let root = SCNNode()
        let body = tintShift == 0 ? DesignPalette.blueprintSoft : DesignPalette.sageSoft
        _ = part(SCNBox(width: 0.24, height: 0.22, length: 0.18, chamferRadius: 0.05), body, at: SCNVector3(0, 0.19, 0), in: root)
        _ = part(SCNBox(width: 0.28, height: 0.18, length: 0.2, chamferRadius: 0.06), DesignPalette.hex(0xB9C3CC), at: SCNVector3(0, 0.41, 0), in: root)
        _ = part(SCNCylinder(radius: 0.012, height: 0.1), DesignPalette.outline, at: SCNVector3(0, 0.55, 0), in: root)
        _ = part(sphere(0.03), DesignPalette.hex(0xD9503F), at: SCNVector3(0, 0.61, 0), in: root)
        for x: Float in [-0.06, 0.06] {
            _ = part(sphere(0.025), DesignPalette.hex(0xFFE27A), at: SCNVector3(x, 0.42, 0.1), in: root)
            _ = part(SCNBox(width: 0.07, height: 0.09, length: 0.1, chamferRadius: 0.02), DesignPalette.outline, at: SCNVector3(x, 0.045, 0), in: root)
        }
        return root
    }

    private static func solid(_ color: UIColor) -> SCNMaterial {
        let material = SCNMaterial()
        material.diffuse.contents = color
        material.lightingModel = .lambert
        return material
    }

    private static func applyIdleBob(to node: SCNNode, phase: Double) {
        let up = SCNAction.moveBy(x: 0, y: 0.04, z: 0, duration: 0.9)
        up.timingMode = .easeInEaseOut
        let down = up.reversed()
        let sequence = SCNAction.sequence([up, down])
        let loop = SCNAction.repeatForever(sequence)
        let wait = SCNAction.wait(duration: phase.truncatingRemainder(dividingBy: 1.2))
        node.runAction(SCNAction.sequence([wait, loop]), forKey: idleActionKey)
    }
}
