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
            Placement(position: SCNVector3(-1.72, groundY, 0.5)),
            Placement(position: SCNVector3(1.72, groundY, 0.5)),
        ],
        "pneumatic": [
            Placement(position: SCNVector3(-1.3, boardTopY, -0.3), scale: 0.8),
            Placement(position: SCNVector3(1.3, boardTopY, -0.3), scale: 0.8, yaw: .pi),
        ],
        "crane": [
            Placement(position: SCNVector3(-2.0, groundY, -0.9), scale: 2),
            Placement(position: SCNVector3(2.0, groundY, -0.9), scale: 2, yaw: .pi),
        ],
    ]

    /// One figure once hired, and a second at the first crew milestone.
    static func visibleFigureCount(owned: Int) -> Int {
        guard owned > 0 else { return 0 }
        return GameCatalog.unlockedCrewMilestones(owned: owned).isEmpty ? 1 : 2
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
                    if !UIAccessibility.isReduceMotionEnabled {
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
        default:
            return makeApprentice(tintShift: variant)
        }
    }

    private static func makeApprentice(tintShift: Int) -> SCNNode {
        let root = SCNNode()
        let body = SCNBox(width: 0.22, height: 0.38, length: 0.16, chamferRadius: 0.04)
        let vest = DesignPalette.honey
        let jeans = UIColor(red: 0.32, green: 0.48, blue: 0.62, alpha: 1)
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
            ? UIColor(red: 0.28, green: 0.48, blue: 0.58, alpha: 1)
            : UIColor(red: 0.58, green: 0.40, blue: 0.26, alpha: 1)
        torso.materials = [solid(shirt)]
        let torsoNode = SCNNode(geometry: torso)
        torsoNode.position = SCNVector3(0, 0.22, 0)
        root.addChildNode(torsoNode)

        let head = SCNSphere(radius: 0.1)
        head.materials = [solid(UIColor(red: 0.80, green: 0.60, blue: 0.45, alpha: 1))]
        let headNode = SCNNode(geometry: head)
        headNode.position = SCNVector3(0, 0.52, 0)
        root.addChildNode(headNode)

        let hat = SCNCylinder(radius: 0.11, height: 0.06)
        hat.materials = [solid(ConstructionTheme.hardHat)]
        let hatNode = SCNNode(geometry: hat)
        hatNode.position = SCNVector3(0, 0.61, 0)
        root.addChildNode(hatNode)

        let beam = SCNBox(width: 0.55, height: 0.06, length: 0.08, chamferRadius: 0.01)
        beam.materials = [solid(UIColor(red: 0.72, green: 0.52, blue: 0.28, alpha: 1))]
        let beamNode = SCNNode(geometry: beam)
        beamNode.position = SCNVector3(0, 0.3, 0.13)
        root.addChildNode(beamNode)
        return root
    }

    private static func makePneumaticRig() -> SCNNode {
        let root = SCNNode()
        let tank = SCNCylinder(radius: 0.14, height: 0.36)
        tank.materials = [solid(UIColor(red: 0.62, green: 0.28, blue: 0.24, alpha: 1))]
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
        base.materials = [solid(DesignPalette.honey)]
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
        // Soft ambient so helpers match warm parchment lighting.
        material.ambient.contents = color.withAlphaComponent(0.55)
        material.locksAmbientWithDiffuse = false
        material.specular.contents = UIColor(white: 0.28, alpha: 1)
        material.shininess = 0.08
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
