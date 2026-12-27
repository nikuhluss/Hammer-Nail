//
//  ShopProductArtwork.swift
//  Hammer + Nail
//
//  Flat cartoon shop icons matching the App Icon / maple workshop style.
//

import UIKit

/// Procedural Shop product icons — crisp at any scale, no empty placeholder squares.
enum ShopProductArtwork {

    /// Cream workshop backdrop shared with the App Icon.
    static let backdrop = UIColor(red: 0.91, green: 0.86, blue: 0.79, alpha: 1)
    /// Maple / oak wood used for crates and hammer handles.
    static let wood = UIColor(red: 0.55, green: 0.37, blue: 0.24, alpha: 1)
    static let woodDark = UIColor(red: 0.36, green: 0.22, blue: 0.13, alpha: 1)
    static let woodLight = UIColor(red: 0.72, green: 0.52, blue: 0.32, alpha: 1)
    /// Default slate hammer head (matches App Icon charcoal).
    static let slateHead = UIColor(red: 0.21, green: 0.27, blue: 0.31, alpha: 1)
    /// Pro Hammer gold palette.
    static let proGold = UIColor(red: 0.95, green: 0.74, blue: 0.18, alpha: 1)
    static let proGoldDark = UIColor(red: 0.82, green: 0.52, blue: 0.10, alpha: 1)
    static let proGoldLight = UIColor(red: 0.99, green: 0.88, blue: 0.40, alpha: 1)
    /// Builder Bucks coin.
    static let bucksCoin = UIColor(red: 0.96, green: 0.78, blue: 0.18, alpha: 1)
    static let bucksCoinEdge = UIColor(red: 0.78, green: 0.55, blue: 0.10, alpha: 1)
    static let steel = UIColor(red: 0.78, green: 0.80, blue: 0.82, alpha: 1)

    enum Kind: Equatable {
        case proHammer
        case crate(tier: Int) // 0...3 → bb1...bb4
        case colorPack(head: UIColor, handle: UIColor)
        case unknown
    }

    /// Resolve artwork kind for a catalog product ID.
    static func kind(forProductID id: String) -> Kind {
        if id == ProductIDs.proHammer { return .proHammer }
        if let tier = crateTier(forProductID: id) { return .crate(tier: tier) }
        if let color = shopColorMap[id] {
            // Color packs: painted head in the pack color, warm wood handle.
            return .colorPack(head: color, handle: woodDark)
        }
        return .unknown
    }

    static func crateTier(forProductID id: String) -> Int? {
        switch id {
        case ProductIDs.crateSmall: return 0
        case ProductIDs.crateMedium: return 1
        case ProductIDs.crateLarge: return 2
        case ProductIDs.crateMega: return 3
        default: return nil
        }
    }

    /// High-DPI shop row icon. Always returns a non-empty image (never a blank square).
    static func image(forProductID id: String, pointSize: CGFloat = 72) -> UIImage {
        let kind = kind(forProductID: id)
        return render(kind, pointSize: pointSize)
    }

    static func render(_ kind: Kind, pointSize: CGFloat, scale: CGFloat = UIScreen.main.scale) -> UIImage {
        let size = CGSize(width: pointSize, height: pointSize)
        let format = UIGraphicsImageRendererFormat()
        format.scale = max(scale, 2)
        format.opaque = false
        let renderer = UIGraphicsImageRenderer(size: size, format: format)
        return renderer.image { ctx in
            let cg = ctx.cgContext
            draw(kind, in: CGRect(origin: .zero, size: size), context: cg)
        }
    }

    /// Pixel-exact render used when exporting StoreKit / asset-catalog PNGs.
    static func cgImage(forProductID id: String, pixelSize: Int) -> CGImage? {
        let kind = kind(forProductID: id)
        let size = CGSize(width: pixelSize, height: pixelSize)
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: nil,
            width: pixelSize,
            height: pixelSize,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }

        // UIKit-style top-left origin.
        ctx.translateBy(x: 0, y: CGFloat(pixelSize))
        ctx.scaleBy(x: 1, y: -1)
        draw(kind, in: CGRect(origin: .zero, size: size), context: ctx)
        return ctx.makeImage()
    }

    // MARK: - Drawing

    static func draw(_ kind: Kind, in rect: CGRect, context: CGContext) {
        let inset = rect.insetBy(dx: rect.width * 0.04, dy: rect.height * 0.04)
        drawRoundedBackdrop(in: inset, cornerRadius: inset.width * 0.22, context: context)

        let art = inset.insetBy(dx: inset.width * 0.10, dy: inset.height * 0.10)
        switch kind {
        case .proHammer:
            drawHammer(
                in: art,
                head: proGold,
                handle: proGoldDark,
                accent: proGoldLight,
                showSparkle: true,
                context: context
            )
        case .crate(let tier):
            drawCrate(in: art, tier: max(0, min(tier, 3)), context: context)
        case .colorPack(let head, let handle):
            drawHammer(
                in: art,
                head: head,
                handle: handle,
                accent: nil,
                showSparkle: false,
                context: context
            )
        case .unknown:
            // Friendly fallback — wood block + nail — never an empty square.
            drawFallbackBlock(in: art, context: context)
        }
    }

    private static func drawRoundedBackdrop(in rect: CGRect, cornerRadius: CGFloat, context: CGContext) {
        let path = CGPath(
            roundedRect: rect,
            cornerWidth: cornerRadius,
            cornerHeight: cornerRadius,
            transform: nil
        )
        context.setFillColor(backdrop.cgColor)
        context.addPath(path)
        context.fillPath()

        // Soft wood-edge ring so the icon reads on light & dark shop cards.
        context.setStrokeColor(wood.withAlphaComponent(0.35).cgColor)
        context.setLineWidth(max(1.5, rect.width * 0.025))
        context.addPath(path)
        context.strokePath()
    }

    /// Flat cartoon hammer matching the App Icon silhouette (tilted head + capsule handle).
    private static func drawHammer(
        in rect: CGRect,
        head: UIColor,
        handle: UIColor,
        accent: UIColor?,
        showSparkle: Bool,
        context: CGContext
    ) {
        context.saveGState()
        let center = CGPoint(x: rect.midX, y: rect.midY)
        context.translateBy(x: center.x, y: center.y)
        // Match App Icon ~30° swing pose.
        context.rotate(by: CGFloat.pi / 6)

        let handleW = rect.width * 0.16
        let handleH = rect.height * 0.78
        let handleRect = CGRect(x: -handleW / 2, y: -handleH * 0.42, width: handleW, height: handleH)
        let handlePath = CGPath(
            roundedRect: handleRect,
            cornerWidth: handleW / 2,
            cornerHeight: handleW / 2,
            transform: nil
        )
        context.setFillColor(handle.cgColor)
        context.addPath(handlePath)
        context.fillPath()

        let headW = rect.width * 0.62
        let headH = rect.height * 0.28
        let headRect = CGRect(
            x: -headW / 2,
            y: handleRect.minY - headH * 0.45,
            width: headW,
            height: headH
        )
        let headRadius = min(headW, headH) * 0.22
        let headPath = CGPath(
            roundedRect: headRect,
            cornerWidth: headRadius,
            cornerHeight: headRadius,
            transform: nil
        )
        context.setFillColor(head.cgColor)
        context.addPath(headPath)
        context.fillPath()

        if let accent {
            // Slim highlight stripe across the head (Pro polish).
            let stripe = CGRect(
                x: headRect.minX + headW * 0.12,
                y: headRect.minY + headH * 0.22,
                width: headW * 0.76,
                height: headH * 0.18
            )
            let stripePath = CGPath(
                roundedRect: stripe,
                cornerWidth: stripe.height / 2,
                cornerHeight: stripe.height / 2,
                transform: nil
            )
            context.setFillColor(accent.withAlphaComponent(0.85).cgColor)
            context.addPath(stripePath)
            context.fillPath()
        }

        context.restoreGState()

        if showSparkle {
            drawSparkles(around: rect, context: context)
        }
    }

    private static func drawSparkles(around rect: CGRect, context: CGContext) {
        let points: [(CGFloat, CGFloat, CGFloat)] = [
            (0.16, 0.18, 0.065),
            (0.94, 0.08, 0.05),
            (0.82, 0.76, 0.055)
        ]
        context.setFillColor(proGold.cgColor)
        for (nx, ny, nr) in points {
            let r = rect.width * nr
            let cx = rect.minX + rect.width * nx
            let cy = rect.minY + rect.height * ny
            // Four-point star via two overlapping diamonds.
            fillDiamond(center: CGPoint(x: cx, y: cy), radius: r, context: context)
            fillDiamond(center: CGPoint(x: cx, y: cy), radius: r * 0.55, rotated: true, context: context)
        }
    }

    private static func fillDiamond(
        center: CGPoint,
        radius: CGFloat,
        rotated: Bool = false,
        context: CGContext
    ) {
        context.saveGState()
        context.translateBy(x: center.x, y: center.y)
        if rotated { context.rotate(by: .pi / 4) }
        context.move(to: CGPoint(x: 0, y: -radius))
        context.addLine(to: CGPoint(x: radius * 0.55, y: 0))
        context.addLine(to: CGPoint(x: 0, y: radius))
        context.addLine(to: CGPoint(x: -radius * 0.55, y: 0))
        context.closePath()
        context.fillPath()
        context.restoreGState()
    }

    /// Escalating supply crates — larger tier ⇒ bigger box, more bands, more coins.
    private static func drawCrate(in rect: CGRect, tier: Int, context: CGContext) {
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
        let radius = box.width * 0.12
        let boxPath = CGPath(
            roundedRect: box,
            cornerWidth: radius,
            cornerHeight: radius,
            transform: nil
        )
        context.setFillColor(wood.cgColor)
        context.addPath(boxPath)
        context.fillPath()

        // Lid lip.
        let lid = CGRect(x: box.minX, y: box.minY, width: box.width, height: box.height * 0.18)
        let lidPath = CGPath(
            roundedRect: lid,
            cornerWidth: radius,
            cornerHeight: radius,
            transform: nil
        )
        context.setFillColor(woodDark.cgColor)
        context.addPath(lidPath)
        context.fillPath()

        // Horizontal banding — more bands on higher tiers.
        let bandCount = 1 + tier
        context.setFillColor(woodLight.cgColor)
        for i in 0..<bandCount {
            let t = CGFloat(i + 1) / CGFloat(bandCount + 1)
            let y = box.minY + box.height * (0.28 + t * 0.55)
            let band = CGRect(x: box.minX, y: y, width: box.width, height: max(2, box.height * 0.07))
            context.fill(band)
        }

        // Vertical center strap.
        let strapW = max(2, box.width * 0.08)
        context.fill(CGRect(x: box.midX - strapW / 2, y: box.minY + box.height * 0.16, width: strapW, height: box.height * 0.78))

        // Builder Bucks coins peeking out — count scales with tier.
        let coinCount = 1 + tier
        for i in 0..<coinCount {
            let offset = CGFloat(i) - CGFloat(coinCount - 1) / 2
            let cx = box.midX + offset * coinR * 1.35
            let cy = box.minY - coinR * 0.15
            drawCoin(center: CGPoint(x: cx, y: cy), radius: coinR, context: context)
        }

        // Mega crate gets a hard-hat star stamp.
        if tier >= 3 {
            context.setFillColor(proGold.cgColor)
            fillDiamond(
                center: CGPoint(x: box.midX, y: box.midY + box.height * 0.08),
                radius: box.width * 0.12,
                context: context
            )
        }
    }

    private static func drawCoin(center: CGPoint, radius: CGFloat, context: CGContext) {
        context.setFillColor(bucksCoinEdge.cgColor)
        context.fillEllipse(in: CGRect(
            x: center.x - radius,
            y: center.y - radius,
            width: radius * 2,
            height: radius * 2
        ))
        let inner = radius * 0.78
        context.setFillColor(bucksCoin.cgColor)
        context.fillEllipse(in: CGRect(
            x: center.x - inner,
            y: center.y - inner,
            width: inner * 2,
            height: inner * 2
        ))
        // Tiny “B” mark via a short bar (readable at small sizes).
        context.setFillColor(bucksCoinEdge.cgColor)
        let barW = radius * 0.35
        let barH = radius * 0.9
        context.fill(CGRect(x: center.x - barW / 2, y: center.y - barH / 2, width: barW, height: barH))
    }

    private static func drawFallbackBlock(in rect: CGRect, context: CGContext) {
        let blockH = rect.height * 0.28
        let block = CGRect(
            x: rect.minX + rect.width * 0.12,
            y: rect.maxY - blockH - rect.height * 0.12,
            width: rect.width * 0.76,
            height: blockH
        )
        let path = CGPath(
            roundedRect: block,
            cornerWidth: blockH * 0.25,
            cornerHeight: blockH * 0.25,
            transform: nil
        )
        context.setFillColor(wood.cgColor)
        context.addPath(path)
        context.fillPath()

        let nailW = rect.width * 0.07
        let nailH = rect.height * 0.42
        let nail = CGRect(x: rect.midX - nailW / 2, y: block.minY - nailH * 0.7, width: nailW, height: nailH)
        context.setFillColor(steel.cgColor)
        context.fill(nail)
        let head = CGRect(
            x: rect.midX - nailW * 1.6,
            y: nail.minY - nailW * 0.5,
            width: nailW * 3.2,
            height: nailW * 1.1
        )
        context.fillEllipse(in: head)
    }
}
