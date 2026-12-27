import Foundation
import Testing
import UIKit
@testable import HammerAndNail

/// Renders Shop-style product cards offscreen for walkthrough screenshots (no StoreKit required).
@MainActor
struct ShopScreenshotHarnessTests {

    @Test func exportShopWalkthroughScreenshots() throws {
        // Prefer cloud-agent walkthrough folder; fall back to temp (CI-safe).
        let preferred = URL(fileURLWithPath: "/opt/cursor/artifacts", isDirectory: true)
        let artifacts: URL
        do {
            try FileManager.default.createDirectory(at: preferred, withIntermediateDirectories: true)
            artifacts = preferred
        } catch {
            artifacts = FileManager.default.temporaryDirectory
                .appendingPathComponent("HammerNailShopScreenshots", isDirectory: true)
            try FileManager.default.createDirectory(at: artifacts, withIntermediateDirectories: true)
        }

        let top = try renderShopCanvas(
            title: "Jobsite Shop",
            rows: [
                PreviewRow(id: ProductIDs.proHammer, name: "Pro Hammer",
                           detail: ShopProductCopy.proHammerShopDescription(),
                           price: "$2.99", featured: true, owned: false),
                PreviewRow(id: ProductIDs.crateSmall, name: "Small Supply Crate",
                           detail: "+500 Builder Bucks", price: "$1.99", featured: false, owned: false),
                PreviewRow(id: ProductIDs.crateMedium, name: "Medium Supply Crate",
                           detail: "+1,500 Builder Bucks", price: "$4.99", featured: false, owned: false),
                PreviewRow(id: ProductIDs.crateLarge, name: "Large Supply Crate",
                           detail: "+4,000 Builder Bucks", price: "$9.99", featured: false, owned: false)
            ],
            sectionHeader: "PRO TOOLS / SUPPLY CRATES",
            darkMode: false,
            size: CGSize(width: 390, height: 844)
        )
        try writePNG(top, to: artifacts.appendingPathComponent("shop-top-pro-crates.png"))

        let colors = try renderShopCanvas(
            title: "Jobsite Shop",
            rows: ProductIDs.colorIDs.sorted().map { id in
                let name: String = {
                    switch id {
                    case ProductIDs.teal: return "Teal"
                    case ProductIDs.orange: return "Orange"
                    case ProductIDs.purple: return "Purple"
                    case ProductIDs.yellow: return "Yellow"
                    case ProductIDs.darkBlue: return "Indigo"
                    case ProductIDs.watermelon: return "Watermelon"
                    case ProductIDs.brightSky: return "Bright Sky"
                    case ProductIDs.softGray: return "Soft Gray"
                    default: return id
                    }
                }()
                return PreviewRow(
                    id: id,
                    name: name,
                    detail: "Hammer color pack",
                    price: "$0.99",
                    featured: false,
                    owned: id == ProductIDs.teal
                )
            },
            sectionHeader: "HAMMER COLOR PACKS",
            darkMode: false,
            size: CGSize(width: 390, height: 844)
        )
        try writePNG(colors, to: artifacts.appendingPathComponent("shop-scrolled-color-packs.png"))

        let dark = try renderShopCanvas(
            title: "Jobsite Shop",
            rows: [
                PreviewRow(id: ProductIDs.proHammer, name: "Pro Hammer",
                           detail: ShopProductCopy.proHammerShopDescription(),
                           price: "$2.99", featured: true, owned: true),
                PreviewRow(id: ProductIDs.crateMega, name: "Mega Supply Crate",
                           detail: "+10,000 Builder Bucks", price: "$19.99", featured: false, owned: false),
                PreviewRow(id: ProductIDs.orange, name: "Orange",
                           detail: "A nice citrus color!", price: "$0.99", featured: false, owned: false)
            ],
            sectionHeader: "PRO TOOLS",
            darkMode: true,
            size: CGSize(width: 390, height: 844)
        )
        try writePNG(dark, to: artifacts.appendingPathComponent("shop-dark-mode.png"))

        // Sanity: files exist and are non-trivial PNGs.
        for name in ["shop-top-pro-crates.png", "shop-scrolled-color-packs.png", "shop-dark-mode.png"] {
            let url = artifacts.appendingPathComponent(name)
            let attrs = try FileManager.default.attributesOfItem(atPath: url.path)
            let size = attrs[.size] as? NSNumber
            #expect((size?.intValue ?? 0) > 20_000, "Screenshot \(name) looks too small")
        }
    }

    // MARK: - Preview model / rendering

    private struct PreviewRow {
        let id: String
        let name: String
        let detail: String
        let price: String
        let featured: Bool
        let owned: Bool
    }

    private func renderShopCanvas(
        title: String,
        rows: [PreviewRow],
        sectionHeader: String,
        darkMode: Bool,
        size: CGSize
    ) throws -> UIImage {
        let root = UIView(frame: CGRect(origin: .zero, size: size))
        // Outer chrome follows system appearance; cards stay workshop-light (matches production).
        root.backgroundColor = darkMode
            ? UIColor(red: 0.12, green: 0.11, blue: 0.10, alpha: 1)
            : ConstructionTheme.sawdust

        let nav = UIView(frame: CGRect(x: 0, y: 0, width: size.width, height: 96))
        nav.backgroundColor = ConstructionTheme.cardFill
        root.addSubview(nav)

        let titleLabel = UILabel(frame: CGRect(x: 16, y: 52, width: size.width - 32, height: 28))
        titleLabel.text = title
        titleLabel.font = ConstructionTheme.navigationTitleFont()
        titleLabel.textColor = ConstructionTheme.ink
        titleLabel.textAlignment = .center
        nav.addSubview(titleLabel)

        let restore = UILabel(frame: CGRect(x: 16, y: 54, width: 80, height: 24))
        restore.text = "Restore"
        restore.font = ConstructionTheme.yardBodyFont()
        restore.textColor = ConstructionTheme.blueprint
        nav.addSubview(restore)

        let done = UILabel(frame: CGRect(x: size.width - 72, y: 54, width: 56, height: 24))
        done.text = "Done"
        done.font = ConstructionTheme.yardBodyFont()
        done.textColor = ConstructionTheme.blueprint
        done.textAlignment = .right
        nav.addSubview(done)

        var y: CGFloat = 112
        let header = UILabel(frame: CGRect(x: 20, y: y, width: size.width - 40, height: 22))
        header.text = sectionHeader
        header.font = ConstructionTheme.yardSectionFont()
        header.textColor = darkMode ? UIColor(white: 0.92, alpha: 1) : ConstructionTheme.ink
        root.addSubview(header)
        y += 28

        let rule = UIView(frame: CGRect(x: 20, y: y, width: size.width - 40, height: 2))
        rule.backgroundColor = ConstructionTheme.wood.withAlphaComponent(0.35)
        root.addSubview(rule)
        y += 14

        for row in rows {
            let cardHeight = layoutCard(row, in: root, originY: y, width: size.width)
            y += cardHeight + 12
            if y > size.height - 40 { break }
        }

        root.setNeedsLayout()
        root.layoutIfNeeded()

        let format = UIGraphicsImageRendererFormat()
        format.scale = 2
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: size, format: format)
        return renderer.image { ctx in
            root.layer.render(in: ctx.cgContext)
        }
    }

    private func layoutCard(_ row: PreviewRow, in root: UIView, originY: CGFloat, width: CGFloat) -> CGFloat {
        let margin: CGFloat = 16
        let card = UIView(frame: CGRect(x: margin, y: originY, width: width - margin * 2, height: 140))
        card.backgroundColor = row.featured
            ? UIColor(red: 0.995, green: 0.975, blue: 0.90, alpha: 1)
            : ConstructionTheme.cardFill
        card.layer.cornerRadius = 16
        card.layer.borderWidth = row.featured ? 2.5 : 1.5
        card.layer.borderColor = (row.featured ? ConstructionTheme.hardHat : ConstructionTheme.wood.withAlphaComponent(0.28)).cgColor
        root.addSubview(card)

        if row.featured {
            let bar = UIView(frame: CGRect(x: 0, y: 0, width: card.bounds.width, height: 5))
            bar.backgroundColor = ConstructionTheme.hardHat
            bar.layer.cornerRadius = 2
            bar.layer.maskedCorners = [.layerMinXMinYCorner, .layerMaxXMinYCorner]
            card.addSubview(bar)
        }

        let icon = UIImageView(frame: CGRect(x: 14, y: 16, width: 72, height: 72))
        icon.image = ShopProductArtwork.image(forProductID: row.id, pointSize: 72)
        icon.layer.cornerRadius = 14
        icon.clipsToBounds = true
        icon.contentMode = .scaleAspectFit
        card.addSubview(icon)

        let name = UILabel(frame: CGRect(x: 100, y: 16, width: card.bounds.width - 114, height: 24))
        name.text = row.name
        name.font = ConstructionTheme.yardTitleFont()
        name.textColor = ConstructionTheme.ink
        card.addSubview(name)

        let detail = UILabel(frame: CGRect(x: 100, y: 42, width: card.bounds.width - 114, height: 44))
        detail.text = row.detail
        detail.font = ConstructionTheme.yardBodyFont()
        detail.textColor = ConstructionTheme.inkSecondary
        detail.numberOfLines = 3
        card.addSubview(detail)

        if row.owned {
            let owned = UILabel(frame: CGRect(x: card.bounds.width - 110, y: 98, width: 96, height: 32))
            owned.text = "✓ Owned"
            owned.textAlignment = .center
            owned.font = ConstructionTheme.yardBuyFont()
            owned.textColor = ShopRowCopy.ownedBadgeForegroundColor()
            owned.backgroundColor = ShopRowCopy.ownedBadgeBackgroundColor()
            owned.layer.cornerRadius = 16
            owned.clipsToBounds = true
            card.addSubview(owned)
        } else {
            let price = UILabel(frame: CGRect(x: 14, y: 98, width: 90, height: 32))
            price.text = "  \(row.price)  "
            price.font = ConstructionTheme.shopPriceFont()
            price.textColor = ConstructionTheme.ink
            price.backgroundColor = ConstructionTheme.sawdust
            price.layer.cornerRadius = 10
            price.clipsToBounds = true
            price.textAlignment = .center
            card.addSubview(price)

            let buy = UILabel(frame: CGRect(x: card.bounds.width - 100, y: 98, width: 86, height: 32))
            buy.text = "Buy"
            buy.textAlignment = .center
            buy.font = ConstructionTheme.yardBuyFont()
            buy.textColor = ShopRowCopy.buyButtonForegroundColor()
            buy.backgroundColor = ShopRowCopy.buyButtonBackgroundColor()
            buy.layer.cornerRadius = 10
            buy.clipsToBounds = true
            card.addSubview(buy)
        }

        return card.bounds.height
    }

    private func writePNG(_ image: UIImage, to url: URL) throws {
        guard let data = image.pngData() else {
            throw NSError(domain: "ShopScreenshot", code: 1, userInfo: [NSLocalizedDescriptionKey: "pngData failed"])
        }
        try data.write(to: url)
    }
}
