//
//  MapleWoodStyle.swift
//  Hammer + Nail
//
//  Cartoon wood tones + procedural grain for the gameplay board.
//  Maple remains the default; Phase 2 advances species across chapters.
//

import UIKit
import SceneKit

/// Palette + procedural textures for one workshop wood species.
struct WoodSpeciesPalette: Equatable {
    let faceBase: UIColor
    let grainLine: UIColor
    let swirl: UIColor
    let endGrainLight: UIColor
    let endGrainDark: UIColor
    let edgeShade: UIColor
}

/// Cartoon wood palettes and procedural textures (not photorealistic).
enum MapleWoodStyle {

    /// Warm creamy pale-golden maple face tone (legacy entry point).
    static let faceBase = palette(for: .maple).faceBase
    static let grainLine = palette(for: .maple).grainLine
    static let swirl = palette(for: .maple).swirl
    static let endGrainLight = palette(for: .maple).endGrainLight
    static let endGrainDark = palette(for: .maple).endGrainDark
    static let edgeShade = palette(for: .maple).edgeShade

    static func palette(for species: WoodSpecies) -> WoodSpeciesPalette {
        switch species {
        case .maple:
            return WoodSpeciesPalette(
                faceBase: UIColor(red: 0.97, green: 0.86, blue: 0.58, alpha: 1),
                grainLine: UIColor(red: 0.80, green: 0.55, blue: 0.26, alpha: 1),
                swirl: UIColor(red: 0.94, green: 0.74, blue: 0.40, alpha: 1),
                endGrainLight: UIColor(red: 0.98, green: 0.90, blue: 0.68, alpha: 1),
                endGrainDark: UIColor(red: 0.74, green: 0.50, blue: 0.24, alpha: 1),
                edgeShade: UIColor(red: 0.64, green: 0.42, blue: 0.20, alpha: 1)
            )
        case .pine:
            return WoodSpeciesPalette(
                faceBase: UIColor(red: 0.96, green: 0.90, blue: 0.70, alpha: 1),
                grainLine: UIColor(red: 0.72, green: 0.58, blue: 0.28, alpha: 1),
                swirl: UIColor(red: 0.92, green: 0.82, blue: 0.52, alpha: 1),
                endGrainLight: UIColor(red: 0.97, green: 0.92, blue: 0.78, alpha: 1),
                endGrainDark: UIColor(red: 0.68, green: 0.52, blue: 0.26, alpha: 1),
                edgeShade: UIColor(red: 0.58, green: 0.44, blue: 0.22, alpha: 1)
            )
        case .oak:
            return WoodSpeciesPalette(
                faceBase: UIColor(red: 0.86, green: 0.68, blue: 0.42, alpha: 1),
                grainLine: UIColor(red: 0.55, green: 0.34, blue: 0.16, alpha: 1),
                swirl: UIColor(red: 0.78, green: 0.56, blue: 0.30, alpha: 1),
                endGrainLight: UIColor(red: 0.90, green: 0.74, blue: 0.50, alpha: 1),
                endGrainDark: UIColor(red: 0.48, green: 0.30, blue: 0.14, alpha: 1),
                edgeShade: UIColor(red: 0.42, green: 0.26, blue: 0.12, alpha: 1)
            )
        case .walnut:
            return WoodSpeciesPalette(
                faceBase: UIColor(red: 0.52, green: 0.34, blue: 0.22, alpha: 1),
                grainLine: UIColor(red: 0.28, green: 0.16, blue: 0.10, alpha: 1),
                swirl: UIColor(red: 0.62, green: 0.42, blue: 0.28, alpha: 1),
                endGrainLight: UIColor(red: 0.60, green: 0.42, blue: 0.30, alpha: 1),
                endGrainDark: UIColor(red: 0.24, green: 0.14, blue: 0.08, alpha: 1),
                edgeShade: UIColor(red: 0.20, green: 0.12, blue: 0.08, alpha: 1)
            )
        case .cherry:
            return WoodSpeciesPalette(
                faceBase: UIColor(red: 0.78, green: 0.42, blue: 0.32, alpha: 1),
                grainLine: UIColor(red: 0.48, green: 0.20, blue: 0.14, alpha: 1),
                swirl: UIColor(red: 0.86, green: 0.52, blue: 0.38, alpha: 1),
                endGrainLight: UIColor(red: 0.84, green: 0.52, blue: 0.42, alpha: 1),
                endGrainDark: UIColor(red: 0.40, green: 0.16, blue: 0.12, alpha: 1),
                edgeShade: UIColor(red: 0.36, green: 0.14, blue: 0.10, alpha: 1)
            )
        }
    }

    /// Six materials for an `SCNBox` using maple (Customize preview + default).
    static func boxMaterials() -> [SCNMaterial] {
        boxMaterials(for: .maple)
    }

    /// Six materials for an `SCNBox` in the given species.
    /// SceneKit maps materials as: front, right, back, left, top, bottom.
    static func boxMaterials(for species: WoodSpecies) -> [SCNMaterial] {
        let face = faceMaterial(for: species)
        let end = endGrainMaterial(for: species)
        return [face, end, face, end, face, face]
    }

    static func faceMaterial() -> SCNMaterial {
        faceMaterial(for: .maple)
    }

    static func faceMaterial(for species: WoodSpecies) -> SCNMaterial {
        makeMaterial(contents: cachedFaceGrainImage(for: species), species: species)
    }

    static func endGrainMaterial() -> SCNMaterial {
        endGrainMaterial(for: .maple)
    }

    static func endGrainMaterial(for species: WoodSpecies) -> SCNMaterial {
        makeMaterial(contents: cachedEndGrainImage(for: species), species: species)
    }

    // Parallel XCTest suites can call boxMaterials() concurrently; Swift
    // dictionaries are not thread-safe (same class of crash as MockiCloud KVS).
    private static let cacheLock = NSLock()
    private static var faceGrainCache: [WoodSpecies: UIImage] = [:]
    private static var endGrainCache: [WoodSpecies: UIImage] = [:]

    private static func cachedFaceGrainImage(for species: WoodSpecies) -> UIImage {
        cacheLock.lock()
        defer { cacheLock.unlock() }
        if let cached = faceGrainCache[species] { return cached }
        let image = faceGrainImage(for: species)
        faceGrainCache[species] = image
        return image
    }

    private static func cachedEndGrainImage(for species: WoodSpecies) -> UIImage {
        cacheLock.lock()
        defer { cacheLock.unlock() }
        if let cached = endGrainCache[species] { return cached }
        let image = endGrainImage(for: species)
        endGrainCache[species] = image
        return image
    }

    private static func makeMaterial(contents: Any, species: WoodSpecies) -> SCNMaterial {
        let colors = palette(for: species)
        let material = SCNMaterial()
        material.diffuse.contents = contents
        material.lightingModel = .blinn
        material.specular.contents = UIColor(white: 0.35, alpha: 1)
        material.shininess = 0.12
        material.ambient.contents = colors.faceBase.withAlphaComponent(0.55)
        material.locksAmbientWithDiffuse = false
        return material
    }

    // MARK: - Procedural textures

    static func faceGrainImage(size: CGFloat = 256) -> UIImage {
        faceGrainImage(for: .maple, size: size)
    }

    static func faceGrainImage(for species: WoodSpecies, size: CGFloat = 256) -> UIImage {
        let colors = palette(for: species)
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: size, height: size))
        return renderer.image { ctx in
            let cg = ctx.cgContext
            colors.faceBase.setFill()
            cg.fill(CGRect(x: 0, y: 0, width: size, height: size))

            for i in 0..<5 {
                let y = size * (0.08 + CGFloat(i) * 0.18)
                cg.setFillColor(colors.swirl.withAlphaComponent(0.16 + CGFloat(i % 2) * 0.06).cgColor)
                cg.fill(CGRect(x: 0, y: y, width: size, height: size * 0.1))
            }

            cg.setStrokeColor(colors.grainLine.withAlphaComponent(0.68).cgColor)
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

            cg.setStrokeColor(colors.grainLine.withAlphaComponent(0.36).cgColor)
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

            cg.setStrokeColor(colors.edgeShade.withAlphaComponent(0.35).cgColor)
            cg.setLineWidth(max(3, size / 40))
            cg.stroke(CGRect(x: 2, y: 2, width: size - 4, height: size - 4))
        }
    }

    static func endGrainImage(size: CGFloat = 256) -> UIImage {
        endGrainImage(for: .maple, size: size)
    }

    static func endGrainImage(for species: WoodSpecies, size: CGFloat = 256) -> UIImage {
        let colors = palette(for: species)
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: size, height: size))
        return renderer.image { ctx in
            let cg = ctx.cgContext
            colors.endGrainLight.setFill()
            cg.fill(CGRect(x: 0, y: 0, width: size, height: size))

            let center = CGPoint(x: size * 0.5, y: size * 0.5)
            let rings = 7
            for i in 0..<rings {
                let t = CGFloat(i + 1) / CGFloat(rings)
                let radius = size * 0.12 + t * size * 0.38
                let color = (i % 2 == 0) ? colors.endGrainDark : colors.grainLine
                cg.setStrokeColor(color.withAlphaComponent(0.45 + t * 0.2).cgColor)
                cg.setLineWidth(max(2, size / 55))
                cg.strokeEllipse(in: CGRect(
                    x: center.x - radius,
                    y: center.y - radius,
                    width: radius * 2,
                    height: radius * 2
                ))
            }

            cg.setFillColor(colors.edgeShade.withAlphaComponent(0.7).cgColor)
            let pith: CGFloat = size * 0.04
            cg.fillEllipse(in: CGRect(x: center.x - pith, y: center.y - pith, width: pith * 2, height: pith * 2))
        }
    }

    static func faceBaseLuminance() -> CGFloat {
        faceBaseLuminance(for: .maple)
    }

    static func faceBaseLuminance(for species: WoodSpecies) -> CGFloat {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        guard palette(for: species).faceBase.getRed(&r, green: &g, blue: &b, alpha: &a) else { return 0 }
        return 0.2126 * r + 0.7152 * g + 0.0722 * b
    }
}
