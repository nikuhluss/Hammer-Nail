//
//  MapleWoodStyle.swift
//  Hammer + Nail
//
//  Cartoon maple wood tones + procedural grain for the gameplay board.
//

import UIKit
import SceneKit

/// Cartoon maple wood palette and procedural textures (not photorealistic).
enum MapleWoodStyle {

    /// Warm creamy pale-golden maple face tone.
    static let faceBase = UIColor(red: 0.97, green: 0.86, blue: 0.58, alpha: 1)
    /// Slightly deeper honey accent for grain lines.
    static let grainLine = UIColor(red: 0.80, green: 0.55, blue: 0.26, alpha: 1)
    /// Soft amber mid-tone for gentle swirl variation.
    static let swirl = UIColor(red: 0.94, green: 0.74, blue: 0.40, alpha: 1)
    /// End-grain cream ring.
    static let endGrainLight = UIColor(red: 0.98, green: 0.90, blue: 0.68, alpha: 1)
    /// End-grain darker ring.
    static let endGrainDark = UIColor(red: 0.74, green: 0.50, blue: 0.24, alpha: 1)
    /// Soft edge bevel shade so the block reads against sawdust in Light Mode.
    static let edgeShade = UIColor(red: 0.64, green: 0.42, blue: 0.20, alpha: 1)

    /// Six materials for an `SCNBox`.
    /// SceneKit maps materials as: front, right, back, left, top, bottom.
    /// Large faces get maple face-grain; short ±X sides get cartoon end-grain rings.
    static func boxMaterials() -> [SCNMaterial] {
        let face = faceMaterial()
        let end = endGrainMaterial()
        // front, right, back, left, top, bottom
        return [face, end, face, end, face, face]
    }

    static func faceMaterial() -> SCNMaterial {
        makeMaterial(contents: cachedFaceGrainImage())
    }

    static func endGrainMaterial() -> SCNMaterial {
        makeMaterial(contents: cachedEndGrainImage())
    }

    private static var faceGrainCache: UIImage?
    private static var endGrainCache: UIImage?

    private static func cachedFaceGrainImage() -> UIImage {
        if let faceGrainCache { return faceGrainCache }
        let image = faceGrainImage()
        faceGrainCache = image
        return image
    }

    private static func cachedEndGrainImage() -> UIImage {
        if let endGrainCache { return endGrainCache }
        let image = endGrainImage()
        endGrainCache = image
        return image
    }

    private static func makeMaterial(contents: Any) -> SCNMaterial {
        let material = SCNMaterial()
        material.diffuse.contents = contents
        material.lightingModel = .blinn
        material.specular.contents = UIColor(white: 0.35, alpha: 1)
        material.shininess = 0.12
        // Slight ambient lift so nails stay readable in darker system appearances.
        material.ambient.contents = faceBase.withAlphaComponent(0.55)
        material.locksAmbientWithDiffuse = false
        return material
    }

    // MARK: - Procedural textures

    /// Horizontal cartoon grain + soft maple swirls.
    static func faceGrainImage(size: CGFloat = 256) -> UIImage {
        let dimension = Int(size)
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: size, height: size))
        return renderer.image { ctx in
            let cg = ctx.cgContext
            faceBase.setFill()
            cg.fill(CGRect(x: 0, y: 0, width: size, height: size))

            // Soft horizontal honey bands (no ellipses — those read as end-grain on SCNBox tops).
            for i in 0..<5 {
                let y = size * (0.08 + CGFloat(i) * 0.18)
                cg.setFillColor(swirl.withAlphaComponent(0.16 + CGFloat(i % 2) * 0.06).cgColor)
                cg.fill(CGRect(x: 0, y: y, width: size, height: size * 0.1))
            }

            // Characteristic wavy maple grain lines (cartoon, playful).
            cg.setStrokeColor(grainLine.withAlphaComponent(0.68).cgColor)
            cg.setLineWidth(max(2.2, size / 65))
            cg.setLineCap(.round)

            let lineCount = 8
            for i in 0..<lineCount {
                let yBase = size * (0.1 + CGFloat(i) / CGFloat(lineCount - 1) * 0.8)
                cg.beginPath()
                cg.move(to: CGPoint(x: 0, y: yBase))
                var x: CGFloat = 0
                while x <= size {
                    let wave = sin((x / size) * .pi * 2.2 + CGFloat(i) * 0.85) * (size * 0.032)
                    let swirlBump = cos((x / size) * .pi * 4.2 + CGFloat(i) * 0.4) * (size * 0.014)
                    cg.addLine(to: CGPoint(x: x, y: yBase + wave + swirlBump))
                    x += size / 28
                }
                cg.strokePath()
            }

            // Fainter secondary grain for maple figure.
            cg.setStrokeColor(grainLine.withAlphaComponent(0.36).cgColor)
            cg.setLineWidth(max(1.3, size / 100))
            for i in 0..<4 {
                let yBase = size * (0.18 + CGFloat(i) / 3.0 * 0.64)
                cg.beginPath()
                cg.move(to: CGPoint(x: 0, y: yBase))
                var x: CGFloat = 0
                while x <= size {
                    let wave = sin((x / size) * .pi * 3.4 + CGFloat(i) * 1.1) * (size * 0.018)
                    cg.addLine(to: CGPoint(x: x, y: yBase + wave))
                    x += size / 22
                }
                cg.strokePath()
            }

            // Soft edge vignette so the block reads as a solid chunk.
            cg.setStrokeColor(edgeShade.withAlphaComponent(0.35).cgColor)
            cg.setLineWidth(max(3, size / 40))
            cg.stroke(CGRect(x: 2, y: 2, width: size - 4, height: size - 4))

            _ = dimension
        }
    }

    /// Concentric cartoon end-grain rings for the short faces of the board.
    static func endGrainImage(size: CGFloat = 256) -> UIImage {
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: size, height: size))
        return renderer.image { ctx in
            let cg = ctx.cgContext
            endGrainLight.setFill()
            cg.fill(CGRect(x: 0, y: 0, width: size, height: size))

            let center = CGPoint(x: size * 0.5, y: size * 0.5)
            let rings = 7
            for i in 0..<rings {
                let t = CGFloat(i + 1) / CGFloat(rings)
                let radius = size * 0.12 + t * size * 0.38
                let color = (i % 2 == 0) ? endGrainDark : grainLine
                cg.setStrokeColor(color.withAlphaComponent(0.45 + t * 0.2).cgColor)
                cg.setLineWidth(max(2, size / 55))
                cg.strokeEllipse(in: CGRect(
                    x: center.x - radius,
                    y: center.y - radius,
                    width: radius * 2,
                    height: radius * 2
                ))
            }

            // Tiny pith.
            cg.setFillColor(edgeShade.withAlphaComponent(0.7).cgColor)
            let pith: CGFloat = size * 0.04
            cg.fillEllipse(in: CGRect(x: center.x - pith, y: center.y - pith, width: pith * 2, height: pith * 2))
        }
    }

    /// Rough average luminance of the face base — used by contrast tests vs nail/UI colors.
    static func faceBaseLuminance() -> CGFloat {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        guard faceBase.getRed(&r, green: &g, blue: &b, alpha: &a) else { return 0 }
        return 0.2126 * r + 0.7152 * g + 0.0722 * b
    }
}
