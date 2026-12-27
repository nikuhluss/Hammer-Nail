#!/usr/bin/env swift
// Generates Shop product artwork in two flavors:
//   1) 512×512 StoreKit promotional PNGs (rounded cream tile, may have transparency)
//      → Shop.storekit/Assets/<assetID>.png  (local Xcode / StoreKit Testing only)
//   2) 1024×1024 App Store Connect IAP images (full-bleed RGB, no alpha, 72 dpi)
//      → ci_scripts/asc_iap_images/<productID>.png
//
// Run from repo root:
//   swift ci_scripts/generate_shop_artwork.swift
//   swift ci_scripts/generate_shop_artwork.swift --asc-only
//   swift ci_scripts/generate_shop_artwork.swift --storekit-only
//
// Mirrors ShopProductArtwork drawing (flat cartoon workshop style).

import AppKit
import Foundation
import ImageIO
import UniformTypeIdentifiers

struct Color {
    let r: CGFloat
    let g: CGFloat
    let b: CGFloat
    var cg: CGColor { CGColor(red: r, green: g, blue: b, alpha: 1) }
    func alpha(_ a: CGFloat) -> CGColor { CGColor(red: r, green: g, blue: b, alpha: a) }
}

let backdrop = Color(r: 0.91, g: 0.86, b: 0.79)
let wood = Color(r: 0.55, g: 0.37, b: 0.24)
let woodDark = Color(r: 0.36, g: 0.22, b: 0.13)
let woodLight = Color(r: 0.72, g: 0.52, b: 0.32)
let slateHead = Color(r: 0.21, g: 0.27, b: 0.31)
let proGold = Color(r: 0.95, g: 0.74, b: 0.18)
let proGoldDark = Color(r: 0.82, g: 0.52, b: 0.10)
let proGoldLight = Color(r: 0.99, g: 0.88, b: 0.40)
let bucksCoin = Color(r: 0.96, g: 0.78, b: 0.18)
let bucksCoinEdge = Color(r: 0.78, g: 0.55, b: 0.10)

let shopColors: [String: Color] = [
    "ht1": Color(r: 0.1, g: 0.7, b: 0.6),
    "ho1": Color(r: 0.9, g: 0.5, b: 0.2),
    "hp1": Color(r: 0.4, g: 0.3, b: 0.7),
    "hy1": Color(r: 1.0, g: 0.9, b: 0.1),
    "hdb1": Color(r: 0.2, g: 0.2, b: 0.4),
    "hw1": Color(r: 0.9, g: 0.3, b: 0.4),
    "hbs1": Color(r: 0.4, g: 0.8, b: 1.0),
    "hsg1": Color(r: 0.8, g: 0.8, b: 0.8)
]

// Keep existing promotional IDs for color packs; mint new IDs for pro + crates.
let assetMap: [(productID: String, assetID: String)] = [
    ("ht1", "BAAD34C0"),
    ("ho1", "D067BB1A"),
    ("hp1", "B572D620"),
    ("hy1", "135FD1C6"),
    ("hdb1", "E6DAD1EF"),
    ("hw1", "FE9D2507"),
    ("hbs1", "89079C91"),
    ("hsg1", "EBEB105B"),
    ("pro1", "PROHAMMER1"),
    ("bb1", "BBCRATE001"),
    ("bb2", "BBCRATE002"),
    ("bb3", "BBCRATE003"),
    ("bb4", "BBCRATE004")
]

enum OutputMode {
    case both
    case storekitOnly
    case ascOnly
}

func parseMode(_ args: [String]) -> OutputMode {
    if args.contains("--asc-only") { return .ascOnly }
    if args.contains("--storekit-only") { return .storekitOnly }
    return .both
}

func fillRounded(_ ctx: CGContext, _ rect: CGRect, radius: CGFloat, color: CGColor) {
    let path = CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)
    ctx.setFillColor(color)
    ctx.addPath(path)
    ctx.fillPath()
}

func strokeRounded(_ ctx: CGContext, _ rect: CGRect, radius: CGFloat, color: CGColor, width: CGFloat) {
    let path = CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)
    ctx.setStrokeColor(color)
    ctx.setLineWidth(width)
    ctx.addPath(path)
    ctx.strokePath()
}

func fillDiamond(_ ctx: CGContext, center: CGPoint, radius: CGFloat, rotated: Bool = false) {
    ctx.saveGState()
    ctx.translateBy(x: center.x, y: center.y)
    if rotated { ctx.rotate(by: .pi / 4) }
    ctx.move(to: CGPoint(x: 0, y: -radius))
    ctx.addLine(to: CGPoint(x: radius * 0.55, y: 0))
    ctx.addLine(to: CGPoint(x: 0, y: radius))
    ctx.addLine(to: CGPoint(x: -radius * 0.55, y: 0))
    ctx.closePath()
    ctx.fillPath()
    ctx.restoreGState()
}

func drawHammer(_ ctx: CGContext, in rect: CGRect, head: Color, handle: Color, accent: Color?, sparkle: Bool) {
    ctx.saveGState()
    ctx.translateBy(x: rect.midX, y: rect.midY)
    ctx.rotate(by: CGFloat.pi / 6)

    let handleW = rect.width * 0.16
    let handleH = rect.height * 0.78
    let handleRect = CGRect(x: -handleW / 2, y: -handleH * 0.42, width: handleW, height: handleH)
    fillRounded(ctx, handleRect, radius: handleW / 2, color: handle.cg)

    let headW = rect.width * 0.62
    let headH = rect.height * 0.28
    let headRect = CGRect(x: -headW / 2, y: handleRect.minY - headH * 0.45, width: headW, height: headH)
    fillRounded(ctx, headRect, radius: min(headW, headH) * 0.22, color: head.cg)

    if let accent {
        let stripe = CGRect(
            x: headRect.minX + headW * 0.12,
            y: headRect.minY + headH * 0.22,
            width: headW * 0.76,
            height: headH * 0.18
        )
        fillRounded(ctx, stripe, radius: stripe.height / 2, color: accent.alpha(0.85))
    }
    ctx.restoreGState()

    if sparkle {
        ctx.setFillColor(proGold.cg)
        for (nx, ny, nr) in [(0.16, 0.18, 0.065), (0.94, 0.08, 0.05), (0.82, 0.76, 0.055)] as [(CGFloat, CGFloat, CGFloat)] {
            let r = rect.width * nr
            let c = CGPoint(x: rect.minX + rect.width * nx, y: rect.minY + rect.height * ny)
            fillDiamond(ctx, center: c, radius: r)
            fillDiamond(ctx, center: c, radius: r * 0.55, rotated: true)
        }
    }
}

func drawCoin(_ ctx: CGContext, center: CGPoint, radius: CGFloat) {
    ctx.setFillColor(bucksCoinEdge.cg)
    ctx.fillEllipse(in: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
    let inner = radius * 0.78
    ctx.setFillColor(bucksCoin.cg)
    ctx.fillEllipse(in: CGRect(x: center.x - inner, y: center.y - inner, width: inner * 2, height: inner * 2))
    ctx.setFillColor(bucksCoinEdge.cg)
    let barW = radius * 0.35
    let barH = radius * 0.9
    ctx.fill(CGRect(x: center.x - barW / 2, y: center.y - barH / 2, width: barW, height: barH))
}

func drawCrate(_ ctx: CGContext, in rect: CGRect, tier: Int) {
    let scale: CGFloat = 0.66 + CGFloat(tier) * 0.07
    let boxSide = min(rect.width, rect.height) * scale
    let coinR = boxSide * (0.14 + CGFloat(tier) * 0.015)
    // Coins sit above the lid; center crate + coins together so they stay inside the frame.
    let coinRise = coinR * 1.15
    let box = CGRect(
        x: rect.midX - boxSide / 2,
        y: rect.midY - (boxSide * 0.82 - coinRise) / 2,
        width: boxSide,
        height: boxSide * 0.82
    )
    fillRounded(ctx, box, radius: box.width * 0.12, color: wood.cg)

    let lid = CGRect(x: box.minX, y: box.minY, width: box.width, height: box.height * 0.18)
    fillRounded(ctx, lid, radius: box.width * 0.12, color: woodDark.cg)

    let bandCount = 1 + tier
    ctx.setFillColor(woodLight.cg)
    for i in 0..<bandCount {
        let t = CGFloat(i + 1) / CGFloat(bandCount + 1)
        let y = box.minY + box.height * (0.28 + t * 0.55)
        ctx.fill(CGRect(x: box.minX, y: y, width: box.width, height: max(2, box.height * 0.07)))
    }
    let strapW = max(2, box.width * 0.08)
    ctx.fill(CGRect(x: box.midX - strapW / 2, y: box.minY + box.height * 0.16, width: strapW, height: box.height * 0.78))

    let coinCount = 1 + tier
    for i in 0..<coinCount {
        let offset = CGFloat(i) - CGFloat(coinCount - 1) / 2
        drawCoin(ctx, center: CGPoint(x: box.midX + offset * coinR * 1.35, y: box.minY - coinR * 0.15), radius: coinR)
    }

    if tier >= 3 {
        ctx.setFillColor(proGold.cg)
        fillDiamond(ctx, center: CGPoint(x: box.midX, y: box.midY + box.height * 0.08), radius: box.width * 0.12)
    }
}

func drawProductArt(_ ctx: CGContext, productID: String, art: CGRect) {
    switch productID {
    case "pro1":
        drawHammer(ctx, in: art, head: proGold, handle: proGoldDark, accent: proGoldLight, sparkle: true)
    case "bb1": drawCrate(ctx, in: art, tier: 0)
    case "bb2": drawCrate(ctx, in: art, tier: 1)
    case "bb3": drawCrate(ctx, in: art, tier: 2)
    case "bb4": drawCrate(ctx, in: art, tier: 3)
    default:
        let head = shopColors[productID] ?? slateHead
        drawHammer(ctx, in: art, head: head, handle: woodDark, accent: nil, sparkle: false)
    }
}

/// StoreKit Testing tile: rounded cream inset on a transparent canvas (Apple rejects this for ASC).
func renderStoreKit(productID: String, pixelSize: Int = 512) -> CGImage {
    let colorSpace = CGColorSpaceCreateDeviceRGB()
    let ctx = CGContext(
        data: nil,
        width: pixelSize,
        height: pixelSize,
        bitsPerComponent: 8,
        bytesPerRow: 0,
        space: colorSpace,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    )!
    // Top-left origin like UIKit.
    ctx.translateBy(x: 0, y: CGFloat(pixelSize))
    ctx.scaleBy(x: 1, y: -1)

    let rect = CGRect(x: 0, y: 0, width: pixelSize, height: pixelSize)
    let inset = rect.insetBy(dx: rect.width * 0.04, dy: rect.height * 0.04)
    fillRounded(ctx, inset, radius: inset.width * 0.22, color: backdrop.cg)
    strokeRounded(ctx, inset, radius: inset.width * 0.22, color: wood.alpha(0.35), width: max(1.5, inset.width * 0.025))

    let art = inset.insetBy(dx: inset.width * 0.10, dy: inset.height * 0.10)
    drawProductArt(ctx, productID: productID, art: art)
    return ctx.makeImage()!
}

/// App Store Connect promo image: full-bleed opaque square (flattened to RGB, no alpha).
func renderASC(productID: String, pixelSize: Int = 1024) -> CGImage {
    let colorSpace = CGColorSpaceCreateDeviceRGB()
    let ctx = CGContext(
        data: nil,
        width: pixelSize,
        height: pixelSize,
        bitsPerComponent: 8,
        bytesPerRow: 0,
        space: colorSpace,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    )!
    ctx.translateBy(x: 0, y: CGFloat(pixelSize))
    ctx.scaleBy(x: 1, y: -1)

    let rect = CGRect(x: 0, y: 0, width: pixelSize, height: pixelSize)
    // Full-bleed square backdrop — Apple applies its own squircle mask.
    ctx.setFillColor(backdrop.cg)
    ctx.fill(rect)

    // Soft wood-edge ring inset from the absolute edge (still fully opaque).
    let ring = rect.insetBy(dx: rect.width * 0.035, dy: rect.height * 0.035)
    ctx.setStrokeColor(wood.alpha(0.35))
    ctx.setLineWidth(max(2, ring.width * 0.025))
    ctx.stroke(ring)

    let art = rect.insetBy(dx: rect.width * 0.14, dy: rect.height * 0.14)
    drawProductArt(ctx, productID: productID, art: art)
    // Backdrop is fully opaque; writeASCPNG strips the alpha channel to 24-bit RGB.
    return ctx.makeImage()!
}

func writeStoreKitPNG(_ image: CGImage, to url: URL) {
    let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(dest, image, nil)
    precondition(CGImageDestinationFinalize(dest), "Failed writing \(url.lastPathComponent)")
}

/// Flatten an opaque RGBA CGImage to a 24-bit RGB CGImage (no alpha), then write PNG @ 72 dpi.
func writeASCPNG(_ image: CGImage, to url: URL, dpi: Double = 72) {
    let width = image.width
    let height = image.height
    let colorSpace = CGColorSpaceCreateDeviceRGB()

    // Read source as RGBA8888.
    var rgba = [UInt8](repeating: 0, count: width * height * 4)
    let srcCtx = CGContext(
        data: &rgba,
        width: width,
        height: height,
        bitsPerComponent: 8,
        bytesPerRow: width * 4,
        space: colorSpace,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    )!
    srcCtx.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))

    // Pack RGB (drop alpha — backdrop is already opaque).
    var rgb = [UInt8](repeating: 0, count: width * height * 3)
    for i in 0..<(width * height) {
        rgb[i * 3 + 0] = rgba[i * 4 + 0]
        rgb[i * 3 + 1] = rgba[i * 4 + 1]
        rgb[i * 3 + 2] = rgba[i * 4 + 2]
    }

    let rgbImage = rgb.withUnsafeBytes { rawBuffer -> CGImage in
        let cfData = Data(rawBuffer) as CFData
        let provider = CGDataProvider(data: cfData)!
        return CGImage(
            width: width,
            height: height,
            bitsPerComponent: 8,
            bitsPerPixel: 24,
            bytesPerRow: width * 3,
            space: colorSpace,
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.none.rawValue),
            provider: provider,
            decode: nil,
            shouldInterpolate: false,
            intent: .defaultIntent
        )!
    }

    let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)!
    let meta: [CFString: Any] = [
        kCGImagePropertyDPIWidth: dpi,
        kCGImagePropertyDPIHeight: dpi
    ]
    CGImageDestinationAddImage(dest, rgbImage, meta as CFDictionary)
    precondition(CGImageDestinationFinalize(dest), "Failed writing \(url.lastPathComponent)")
}

let mode = parseMode(CommandLine.arguments)
let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
let assetsDir = root.appendingPathComponent("Shop.storekit/Assets")
let ascDir = root.appendingPathComponent("ci_scripts/asc_iap_images")

if mode == .both || mode == .storekitOnly {
    try FileManager.default.createDirectory(at: assetsDir, withIntermediateDirectories: true)
    for entry in assetMap {
        let image = renderStoreKit(productID: entry.productID)
        let url = assetsDir.appendingPathComponent("\(entry.assetID).png")
        writeStoreKitPNG(image, to: url)
        print("Wrote StoreKit \(url.path)")
    }
    print("Done — \(assetMap.count) StoreKit promotional images (512×512).")
}

if mode == .both || mode == .ascOnly {
    try FileManager.default.createDirectory(at: ascDir, withIntermediateDirectories: true)
    for entry in assetMap {
        let image = renderASC(productID: entry.productID)
        precondition(image.width == 1024 && image.height == 1024, "ASC image must be 1024×1024")
        let url = ascDir.appendingPathComponent("\(entry.productID).png")
        writeASCPNG(image, to: url, dpi: 72)
        print("Wrote ASC \(url.path)")
    }
    print("Done — \(assetMap.count) App Store Connect IAP images (1024×1024 RGB, 72 dpi).")
}
