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

    private static func drawBackground(in rect: CGRect, context: CGContext) {
        let colors = [
            UIColor(red: 0.93, green: 0.88, blue: 0.78, alpha: 1).cgColor,
            UIColor(red: 0.86, green: 0.74, blue: 0.55, alpha: 1).cgColor,
            UIColor(red: 0.72, green: 0.52, blue: 0.30, alpha: 1).cgColor
        ]
        let gradient = CGGradient(
            colorsSpace: CGColorSpaceCreateDeviceRGB(),
            colors: colors as CFArray,
            locations: [0, 0.55, 1]
        )!
        context.drawLinearGradient(
            gradient,
            start: CGPoint(x: 0, y: 0),
            end: CGPoint(x: 0, y: rect.height),
            options: []
        )

        // Parchment certificate panel
        let panel = rect.insetBy(dx: 48, dy: 56)
        let path = UIBezierPath(roundedRect: panel, cornerRadius: 28)
        UIColor(red: 0.99, green: 0.97, blue: 0.93, alpha: 0.96).setFill()
        path.fill()
        UIColor(red: 0.32, green: 0.20, blue: 0.10, alpha: 0.35).setStroke()
        path.lineWidth = 3
        path.stroke()

        // Inner brass rule
        let inner = panel.insetBy(dx: 14, dy: 14)
        let innerPath = UIBezierPath(roundedRect: inner, cornerRadius: 18)
        UIColor(red: 0.72, green: 0.52, blue: 0.18, alpha: 0.55).setStroke()
        innerPath.lineWidth = 2
        innerPath.stroke()
    }

    private static func drawHeader(in rect: CGRect) {
        let title = "Hammer + Nail" as NSString
        let titleAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 64, weight: .bold),
            .foregroundColor: UIColor(red: 0.14, green: 0.09, blue: 0.05, alpha: 1)
        ]
        let titleSize = title.size(withAttributes: titleAttrs)
        title.draw(
            at: CGPoint(x: (rect.width - titleSize.width) / 2, y: 110),
            withAttributes: titleAttrs
        )

        let subtitle = "Workshop Build Card" as NSString
        let subAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 28, weight: .semibold),
            .foregroundColor: UIColor(red: 0.10, green: 0.28, blue: 0.48, alpha: 1)
        ]
        let subSize = subtitle.size(withAttributes: subAttrs)
        subtitle.draw(
            at: CGPoint(x: (rect.width - subSize.width) / 2, y: 185),
            withAttributes: subAttrs
        )
    }

    private static func drawHammer(snapshot: Snapshot, in rect: CGRect) {
        let centerX = rect.width / 2
        let top = CGFloat(260)

        // Board stain swatch behind hammer
        let boardRect = CGRect(x: centerX - 220, y: top + 210, width: 440, height: 90)
        UIColor(red: 0.55, green: 0.36, blue: 0.20, alpha: 1).setFill()
        UIBezierPath(roundedRect: boardRect, cornerRadius: 12).fill()

        // Handle
        let handleRect = CGRect(x: centerX - 28, y: top + 40, width: 56, height: 260)
        snapshot.handleColor.setFill()
        UIBezierPath(roundedRect: handleRect, cornerRadius: 14).fill()

        // Head
        let headRect = CGRect(x: centerX - 110, y: top, width: 220, height: 70)
        snapshot.headColor.setFill()
        UIBezierPath(roundedRect: headRect, cornerRadius: 10).fill()

        // Nail finish accent
        let nailRect = CGRect(x: centerX + 90, y: top + 160, width: 18, height: 120)
        snapshot.nailFinishColor.setFill()
        UIBezierPath(roundedRect: nailRect, cornerRadius: 4).fill()
        let nailHead = CGRect(x: centerX + 82, y: top + 148, width: 34, height: 16)
        snapshot.nailFinishColor.setFill()
        UIBezierPath(ovalIn: nailHead).fill()
    }

    private static func drawStats(snapshot: Snapshot, in rect: CGRect) {
        let ink = UIColor(red: 0.14, green: 0.09, blue: 0.05, alpha: 1)
        let secondary = UIColor(red: 0.28, green: 0.20, blue: 0.14, alpha: 1)
        var y: CGFloat = 640

        func line(_ text: String, size: CGFloat = 30, weight: UIFont.Weight = .medium, color: UIColor = ink) {
            let ns = text as NSString
            let attrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: size, weight: weight),
                .foregroundColor: color
            ]
            let sizeValue = ns.size(withAttributes: attrs)
            ns.draw(at: CGPoint(x: (rect.width - sizeValue.width) / 2, y: y), withAttributes: attrs)
            y += sizeValue.height + 14
        }

        line("Latest build: \(snapshot.latestTrophyTitle)", size: 28, weight: .semibold)
        line(
            "Trophy Shelf \(snapshot.trophyCount)/\(snapshot.trophyTotal)",
            size: 24,
            color: secondary
        )
        y += 8
        line("Lifetime nails: \(format(snapshot.totalNails))")
        line("Blueprints: \(snapshot.blueprintsUnspent) unspent · \(snapshot.blueprintsEarned) lifetime")
        line("Crew: \(snapshot.crewSize) · Renovations: \(snapshot.renovationCount)")
        line("Chapter: \(snapshot.currentJobName)", size: 26, color: secondary)
        y += 6
        line("Handle: \(snapshot.handleName)", size: 26)
        line("Nail: \(snapshot.nailFinishName) · Board: \(snapshot.boardStainName)", size: 24, color: secondary)
    }

    private static func drawFooter(in rect: CGRect) {
        let footer = "Jobsite showcase · Built with pride" as NSString
        let attrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 22, weight: .medium),
            .foregroundColor: UIColor(red: 0.32, green: 0.20, blue: 0.10, alpha: 0.75)
        ]
        let size = footer.size(withAttributes: attrs)
        footer.draw(
            at: CGPoint(x: (rect.width - size.width) / 2, y: rect.height - 120),
            withAttributes: attrs
        )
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
        metadata.title = "Hammer + Nail Build Card"
        metadata.imageProvider = NSItemProvider(object: image)
        if let fileURL {
            metadata.url = fileURL
        }
        return metadata
    }
}
