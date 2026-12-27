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
    /// Cap visible figures per helper type so the board stays readable on phone/iPad.
    private static let maxVisiblePerType = 3

    /// Positions around the board that stay clear of the nail tap target (center).
    private static let slots: [SCNVector3] = [
        SCNVector3(-1.55, -0.35, 0.95),
        SCNVector3(1.55, -0.35, 0.95),
        SCNVector3(-1.55, -0.35, -0.85),
        SCNVector3(1.55, -0.35, -0.85),
        SCNVector3(-1.9, -0.35, 0.1),
        SCNVector3(1.9, -0.35, 0.1),
        SCNVector3(0.0, -0.35, -1.15),
        SCNVector3(-0.85, -0.35, 1.15),
        SCNVector3(0.85, -0.35, 1.15),
        SCNVector3(0.0, -0.35, 1.25),
        SCNVector3(-1.2, -0.35, -1.15),
        SCNVector3(1.2, -0.35, -1.15),
        SCNVector3(-1.9, -0.35, 0.55),
        SCNVector3(1.9, -0.35, -0.55),
        SCNVector3(-0.4, -0.35, -1.2),
    ]

    /// Rebuilds helper visuals from current crew counts. Safe to call every Yard refresh.
    static func sync(in scene: SCNScene, helperCounts: [String: Int]) {
        let root: SCNNode
        if let existing = scene.rootNode.childNode(withName: rootName, recursively: false) {
            existing.childNodes.forEach { $0.removeFromParentNode() }
            root = existing
        } else {
            root = SCNNode()
            root.name = rootName
            scene.rootNode.addChildNode(root)
        }

        var slotIndex = 0
        for helper in GameCatalog.helpers {
            let owned = helperCounts[helper.id] ?? 0
            guard owned > 0 else { continue }
            let visible = min(owned, maxVisiblePerType)
            for copy in 0..<visible {
                guard slotIndex < slots.count else { return }
                let figure = makeFigure(for: helper.id, variant: copy)
                figure.position = slots[slotIndex]
                figure.name = "helper-\(helper.id)-\(copy)"
                applyIdleBob(to: figure, phase: Double(slotIndex) * 0.37)
                root.addChildNode(figure)
                slotIndex += 1
            }
        }
    }

    static func pulseIdleAnimation(in scene: SCNScene) {
        guard let root = scene.rootNode.childNode(withName: rootName, recursively: false) else { return }
        for child in root.childNodes {
            if child.action(forKey: idleActionKey) == nil {
                applyIdleBob(to: child, phase: Double.random(in: 0...1))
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
        default:
            return makeApprentice(tintShift: variant)
        }
    }

    private static func makeApprentice(tintShift: Int) -> SCNNode {
        let root = SCNNode()
        let body = SCNBox(width: 0.22, height: 0.38, length: 0.16, chamferRadius: 0.04)
        let vest = UIColor(red: 0.95, green: 0.72, blue: 0.12, alpha: 1)
        let jeans = UIColor(red: 0.25, green: 0.40, blue: 0.62, alpha: 1)
        body.materials = [solid(tintShift == 0 ? vest : jeans)]
        let bodyNode = SCNNode(geometry: body)
        bodyNode.position = SCNVector3(0, 0.19, 0)
        root.addChildNode(bodyNode)

        let head = SCNSphere(radius: 0.09)
        head.materials = [solid(UIColor(red: 0.92, green: 0.76, blue: 0.62, alpha: 1))]
        let headNode = SCNNode(geometry: head)
        headNode.position = SCNVector3(0, 0.46, 0)
        root.addChildNode(headNode)

        let hat = SCNCylinder(radius: 0.1, height: 0.06)
        hat.materials = [solid(ConstructionTheme.hardHat)]
        let hatNode = SCNNode(geometry: hat)
        hatNode.position = SCNVector3(0, 0.54, 0)
        root.addChildNode(hatNode)
        return root
    }

    private static func makeNailGun() -> SCNNode {
        let root = SCNNode()
        let body = SCNBox(width: 0.34, height: 0.16, length: 0.18, chamferRadius: 0.03)
        body.materials = [solid(UIColor(red: 0.25, green: 0.28, blue: 0.32, alpha: 1))]
        let bodyNode = SCNNode(geometry: body)
        bodyNode.position = SCNVector3(0, 0.12, 0)
        root.addChildNode(bodyNode)

        let nose = SCNBox(width: 0.18, height: 0.08, length: 0.08, chamferRadius: 0.02)
        nose.materials = [solid(ConstructionTheme.safetyOrange)]
        let noseNode = SCNNode(geometry: nose)
        noseNode.position = SCNVector3(0.22, 0.12, 0)
        root.addChildNode(noseNode)
        return root
    }

    private static func makeFramingCrew(tintShift: Int) -> SCNNode {
        let root = SCNNode()
        let torso = SCNBox(width: 0.28, height: 0.42, length: 0.18, chamferRadius: 0.04)
        let shirt = tintShift % 2 == 0
            ? UIColor(red: 0.20, green: 0.45, blue: 0.55, alpha: 1)
            : UIColor(red: 0.55, green: 0.35, blue: 0.20, alpha: 1)
        torso.materials = [solid(shirt)]
        let torsoNode = SCNNode(geometry: torso)
        torsoNode.position = SCNVector3(0, 0.22, 0)
        root.addChildNode(torsoNode)

        let beam = SCNBox(width: 0.55, height: 0.06, length: 0.08, chamferRadius: 0.01)
        beam.materials = [solid(UIColor(red: 0.72, green: 0.52, blue: 0.28, alpha: 1))]
        let beamNode = SCNNode(geometry: beam)
        beamNode.position = SCNVector3(0, 0.48, 0)
        root.addChildNode(beamNode)
        return root
    }

    private static func makePneumaticRig() -> SCNNode {
        let root = SCNNode()
        let tank = SCNCylinder(radius: 0.14, height: 0.36)
        tank.materials = [solid(UIColor(red: 0.55, green: 0.10, blue: 0.12, alpha: 1))]
        let tankNode = SCNNode(geometry: tank)
        tankNode.position = SCNVector3(0, 0.18, 0)
        root.addChildNode(tankNode)

        let hose = SCNTorus(ringRadius: 0.16, pipeRadius: 0.025)
        hose.materials = [solid(UIColor(red: 0.15, green: 0.15, blue: 0.18, alpha: 1))]
        let hoseNode = SCNNode(geometry: hose)
        hoseNode.position = SCNVector3(0.18, 0.22, 0)
        hoseNode.eulerAngles = SCNVector3(0, 0, Float.pi / 2)
        root.addChildNode(hoseNode)
        return root
    }

    private static func makeCraneCrew() -> SCNNode {
        let root = SCNNode()
        let base = SCNBox(width: 0.3, height: 0.12, length: 0.3, chamferRadius: 0.02)
        base.materials = [solid(UIColor(red: 0.85, green: 0.65, blue: 0.10, alpha: 1))]
        let baseNode = SCNNode(geometry: base)
        baseNode.position = SCNVector3(0, 0.06, 0)
        root.addChildNode(baseNode)

        let mast = SCNBox(width: 0.06, height: 0.55, length: 0.06, chamferRadius: 0.01)
        mast.materials = [solid(UIColor(red: 0.35, green: 0.35, blue: 0.38, alpha: 1))]
        let mastNode = SCNNode(geometry: mast)
        mastNode.position = SCNVector3(0, 0.35, 0)
        root.addChildNode(mastNode)

        let boom = SCNBox(width: 0.5, height: 0.05, length: 0.05, chamferRadius: 0.01)
        boom.materials = [solid(ConstructionTheme.safetyOrange)]
        let boomNode = SCNNode(geometry: boom)
        boomNode.position = SCNVector3(0.2, 0.58, 0)
        root.addChildNode(boomNode)
        return root
    }

    private static func solid(_ color: UIColor) -> SCNMaterial {
        let material = SCNMaterial()
        material.diffuse.contents = color
        material.lightingModel = .blinn
        material.locksAmbientWithDiffuse = true
        return material
    }

    private static func applyIdleBob(to node: SCNNode, phase: Double) {
        node.removeAction(forKey: idleActionKey)
        let up = SCNAction.moveBy(x: 0, y: 0.04, z: 0, duration: 0.9)
        up.timingMode = .easeInEaseOut
        let down = up.reversed()
        let sequence = SCNAction.sequence([up, down])
        let loop = SCNAction.repeatForever(sequence)
        let wait = SCNAction.wait(duration: phase.truncatingRemainder(dividingBy: 1.2))
        node.runAction(SCNAction.sequence([wait, loop]), forKey: idleActionKey)
    }
}
