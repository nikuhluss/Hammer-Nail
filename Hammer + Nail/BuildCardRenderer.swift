//
//  BuildCardRenderer.swift
//  Hammer + Nail
//
//  Renders a warm woodshop certificate / Build Card for Share.
//

import UIKit
import LinkPresentation

enum BuildCardRenderer {
    static let cardSize = CGSize(width: 1080, height: 1350)

    struct Snapshot: Equatable {
        var totalNails: Int
        var blueprintsEarned: Int
        var blueprintsUnspent: Int
        var renovationCount: Int
        var crewSize: Int
        var currentJobName: String
        var handleName: String
        var headColor: UIColor
        var handleColor: UIColor
        var nailFinishName: String
        var nailFinishColor: UIColor
        var boardStainName: String
        var latestTrophyTitle: String
        var trophyCount: Int
        var trophyTotal: Int
    }

    static func snapshot(
        state: GameState,
        headColor: UIColor,
        handleColor: UIColor
    ) -> Snapshot {
        let nail = EarnableCosmeticCatalog.nailFinish(id: state.equippedNailFinishID)
        let stain = EarnableCosmeticCatalog.boardStain(id: state.equippedBoardStainID)
        let unlockedTrophies = WorkshopTrophyCatalog.plaques.filter {
            WorkshopTrophyCatalog.isUnlocked($0, state: state)
        }
        let latest = unlockedTrophies.last
        let jobName = GameCatalog.activeJob(at: state.currentJobIndex)?.name ?? "Workshop Ready"
        return Snapshot(
            totalNails: state.totalNailsHammered,
            blueprintsEarned: state.totalBlueprintsEarned,
            blueprintsUnspent: state.blueprints,
            renovationCount: state.renovationCount,
            crewSize: state.totalCrewOwned,
            currentJobName: jobName,
            handleName: GameCatalog.handle(at: state.handleTier).name,
            headColor: headColor,
            handleColor: handleColor,
            nailFinishName: nail.name,
            nailFinishColor: nail.color,
            boardStainName: stain.name,
            latestTrophyTitle: latest?.title ?? "No builds yet",
            trophyCount: unlockedTrophies.count,
            trophyTotal: WorkshopTrophyCatalog.plaques.count
        )
    }

    static func render(_ snapshot: Snapshot) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: cardSize, format: format)
        return renderer.image { ctx in
            let rect = CGRect(origin: .zero, size: cardSize)
            drawBackground(in: rect, context: ctx.cgContext)
            drawHeader(in: rect)
            drawHammer(snapshot: snapshot, in: rect)
            drawStats(snapshot: snapshot, in: rect)
            drawFooter(in: rect)
        }
    }

    // MARK: - Drawing

    private static func shape(_ rect: CGRect, radius: CGFloat, fill: UIColor, stroke: UIColor = DesignPalette.outline, width: CGFloat = 7) {
        let path = UIBezierPath(roundedRect: rect, cornerRadius: radius)
        fill.setFill()
        path.fill()
        stroke.setStroke()
        path.lineWidth = width
        path.stroke()
    }

    private static func text(_ string: String, in box: CGRect, size: CGFloat, weight: UIFont.Weight = .semibold, color: UIColor = DesignPalette.walnut) {
        var font = DesignTypography.roundedFixed(size: size, weight: weight)
        let ns = string as NSString
        let measured = ns.size(withAttributes: [.font: font]).width
        if measured > box.width {
            font = DesignTypography.roundedFixed(size: max(size * 0.6, size * box.width / measured), weight: weight)
        }
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .center
        paragraph.lineBreakMode = .byTruncatingTail
        let y = box.midY - font.lineHeight / 2
        ns.draw(in: CGRect(x: box.minX, y: y, width: box.width, height: font.lineHeight + 2),
                withAttributes: [.font: font, .foregroundColor: color, .paragraphStyle: paragraph])
    }

    private static func doodle(_ doodle: DesignDoodle, x: CGFloat, y: CGFloat, size: CGFloat) {
        UIImage(named: doodle.assetName)?.draw(in: CGRect(x: x - size / 2, y: y - size / 2, width: size, height: size))
    }

    private static func drawBackground(in rect: CGRect, context: CGContext) {
        DesignPalette.wood.setFill()
        context.fill(rect)
        let panel = rect.insetBy(dx: 40, dy: 40)
        shape(panel, radius: 72, fill: DesignPalette.card, width: 8)

        let stitch = UIBezierPath(roundedRect: panel.insetBy(dx: 20, dy: 20), cornerRadius: 54)
        stitch.setLineDash([16, 16], count: 2, phase: 0)
        stitch.lineCapStyle = .round
        stitch.lineWidth = 4
        DesignPalette.wood.setStroke()
        stitch.stroke()
    }

    private static func drawHeader(in rect: CGRect) {
        text("Hammer!", in: CGRect(x: 100, y: 84, width: rect.width - 200, height: 100), size: 84, weight: .heavy)
        let ribbon = CGRect(x: rect.midX - 230, y: 192, width: 460, height: 60)
        shape(ribbon, radius: 30, fill: DesignPalette.warmOrange, stroke: DesignPalette.warmOrangeShade, width: 5)
        text("Workshop Build Card", in: ribbon.insetBy(dx: 20, dy: 0), size: 32, weight: .heavy, color: DesignPalette.onAccent)
    }

    private static func drawHammer(snapshot: Snapshot, in rect: CGRect) {
        let centerX = rect.width / 2 - 40
        let top: CGFloat = 300
        DesignPalette.honeyWash.setFill()
        UIBezierPath(ovalIn: CGRect(x: rect.midX - 300, y: top - 20, width: 600, height: 340)).fill()
        doodle(.sparkle, x: 250, y: 360, size: 80)
        doodle(.sparkle, x: 830, y: 330, size: 56)
        doodle(.star, x: 800, y: 450, size: 70)

        shape(CGRect(x: rect.midX - 250, y: top + 220, width: 500, height: 84), radius: 28, fill: DesignPalette.wood)
        let nailX = centerX + 170
        shape(CGRect(x: nailX - 11, y: top + 150, width: 22, height: 76), radius: 8, fill: snapshot.nailFinishColor, width: 5)
        shape(CGRect(x: nailX - 28, y: top + 138, width: 56, height: 22), radius: 11, fill: snapshot.nailFinishColor, width: 5)
        shape(CGRect(x: centerX - 28, y: top + 50, width: 56, height: 230), radius: 26, fill: snapshot.handleColor)
        shape(CGRect(x: centerX - 120, y: top, width: 240, height: 88), radius: 30, fill: snapshot.headColor)
    }

    private static func drawStats(snapshot: Snapshot, in rect: CGRect) {
        let width: CGFloat = 420, gap: CGFloat = 24, height: CGFloat = 132
        let left = (rect.width - width * 2 - gap) / 2
        let tiles: [(String, String, UIColor)] = [
            ("Lifetime nails", format(snapshot.totalNails), DesignPalette.honeyWash),
            ("Trophy Shelf", "\(snapshot.trophyCount)/\(snapshot.trophyTotal)", DesignPalette.sageWash),
            ("Blueprints · \(snapshot.blueprintsUnspent) unspent", format(snapshot.blueprintsEarned), DesignPalette.blueprintWash),
            ("Crew · \(snapshot.renovationCount) renovations", format(snapshot.crewSize), DesignPalette.orangeWash)
        ]
        for (index, tile) in tiles.enumerated() {
            let box = CGRect(x: left + CGFloat(index % 2) * (width + gap), y: 650 + CGFloat(index / 2) * (height + gap), width: width, height: height)
            shape(box, radius: 36, fill: tile.2, stroke: DesignPalette.border, width: 4)
            text(tile.1, in: CGRect(x: box.minX + 20, y: box.minY + 16, width: width - 40, height: 64), size: 52, weight: .heavy)
            text(tile.0, in: CGRect(x: box.minX + 20, y: box.minY + 80, width: width - 40, height: 36), size: 27, color: DesignPalette.walnutSoft)
        }

        let lines = [
            "Latest build: \(snapshot.latestTrophyTitle)",
            "Chapter: \(snapshot.currentJobName)",
            "Handle: \(snapshot.handleName)",
            "Nail: \(snapshot.nailFinishName) · Board: \(snapshot.boardStainName)"
        ]
        for (index, line) in lines.enumerated() {
            text(line, in: CGRect(x: left, y: 966 + CGFloat(index) * 52, width: width * 2 + gap, height: 44),
                 size: index == 0 ? 32 : 28, weight: index == 0 ? .heavy : .semibold,
                 color: index == 0 ? DesignPalette.walnut : DesignPalette.walnutSoft)
        }
    }

    private static func drawFooter(in rect: CGRect) {
        text("Built with pride", in: CGRect(x: 100, y: rect.height - 140, width: rect.width - 200, height: 40), size: 26, weight: .bold, color: DesignPalette.orangeInk)
    }

    private static func format(_ value: Int) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        return formatter.string(from: NSNumber(value: value)) ?? "\(value)"
    }
}

/// Primary share payload so the system sheet previews the Build Card image (not just caption text).
final class BuildCardShareItem: NSObject, UIActivityItemSource {
    let image: UIImage
    let caption: String
    let fileURL: URL?

    init(image: UIImage, caption: String, fileURL: URL? = nil) {
        self.image = image
        self.caption = caption
        self.fileURL = fileURL
        super.init()
    }

    func activityViewControllerPlaceholderItem(_ activityViewController: UIActivityViewController) -> Any {
        image
    }

    func activityViewController(
        _ activityViewController: UIActivityViewController,
        itemForActivityType activityType: UIActivity.ActivityType?
    ) -> Any? {
        switch activityType {
        case .message, .mail, .postToTwitter, .postToFacebook:
            // Messaging destinations get the PNG URL when available, plus rely on subject/caption.
            return fileURL ?? image
        default:
            return fileURL ?? image
        }
    }

    func activityViewController(
        _ activityViewController: UIActivityViewController,
        subjectForActivityType activityType: UIActivity.ActivityType?
    ) -> String {
        caption
    }

    func activityViewController(
        _ activityViewController: UIActivityViewController,
        dataTypeIdentifierForActivityType activityType: UIActivity.ActivityType?
    ) -> String {
        "public.png"
    }

    @available(iOS 13.0, *)
    func activityViewControllerLinkMetadata(
        _ activityViewController: UIActivityViewController
    ) -> LPLinkMetadata? {
        let metadata = LPLinkMetadata()
        metadata.title = "Hammer! Build Card"
        metadata.imageProvider = NSItemProvider(object: image)
        if let fileURL {
            metadata.url = fileURL
        }
        return metadata
    }
}
