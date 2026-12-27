import Foundation
import Testing
import UIKit
@testable import HammerAndNail

struct ShopProductArtworkTests {

    @Test func everyCatalogProductResolvesAConcreteKind() {
        for id in ProductIDs.allProductIDs {
            let kind = ShopProductArtwork.kind(forProductID: id)
            #expect(kind != .unknown, "Missing artwork kind for \(id)")
        }
    }

    @Test func crateTiersEscalateFromSmallToMega() {
        #expect(ShopProductArtwork.crateTier(forProductID: ProductIDs.crateSmall) == 0)
        #expect(ShopProductArtwork.crateTier(forProductID: ProductIDs.crateMedium) == 1)
        #expect(ShopProductArtwork.crateTier(forProductID: ProductIDs.crateLarge) == 2)
        #expect(ShopProductArtwork.crateTier(forProductID: ProductIDs.crateMega) == 3)
        #expect(ShopProductArtwork.crateTier(forProductID: ProductIDs.proHammer) == nil)
    }

    @Test func colorPacksUseShopColorMapHeads() {
        for id in ProductIDs.colorIDs {
            guard case .colorPack(let head, _) = ShopProductArtwork.kind(forProductID: id) else {
                Issue.record("Expected color pack kind for \(id)")
                continue
            }
            #expect(head == shopColorMap[id])
        }
    }

    @Test func renderedImagesAreNonEmptyAndOpaqueEnough() {
        for id in ProductIDs.allProductIDs {
            let image = ShopProductArtwork.image(forProductID: id, pointSize: 64)
            #expect(image.size.width == 64)
            #expect(image.size.height == 64)

            guard let cg = image.cgImage else {
                Issue.record("No CGImage for \(id)")
                continue
            }
            #expect(cg.width >= 64)
            #expect(cg.height >= 64)

            // Sample center pixel — must not be fully transparent (empty square).
            let alpha = averageCenterAlpha(cg)
            #expect(alpha > 0.5, "Artwork for \(id) looks empty (alpha \(alpha))")
        }
    }

    @Test func pixelExportProducesSquareRGBAImages() {
        for id in [ProductIDs.proHammer, ProductIDs.crateMega, ProductIDs.teal] {
            guard let cg = ShopProductArtwork.cgImage(forProductID: id, pixelSize: 128) else {
                Issue.record("cgImage export failed for \(id)")
                continue
            }
            #expect(cg.width == 128)
            #expect(cg.height == 128)
            #expect(averageCenterAlpha(cg) > 0.5)
        }
    }

    @Test func unknownProductStillDrawsFallbackNotBlank() {
        let image = ShopProductArtwork.render(.unknown, pointSize: 48, scale: 2)
        #expect(image.size.width == 48)
        guard let cg = image.cgImage else {
            Issue.record("Fallback artwork missing CGImage")
            return
        }
        #expect(averageCenterAlpha(cg) > 0.5)
    }

    @Test func hammerHeadIsAtTheTopLikeTheAppIcon() throws {
        let side = 200
        let cg = try #require(ShopProductArtwork.cgImage(forProductID: ProductIDs.teal, pixelSize: side))
        let data = try #require(cg.dataProvider?.data as Data?)
        func pixel(_ x: Double, _ y: Double) -> [Int] {
            let offset = Int(y * Double(side)) * cg.bytesPerRow + Int(x * Double(side)) * 4
            return (0..<3).map { Int(data[offset + $0]) }
        }
        // Teal is (0.1, 0.7, 0.6).
        let head = pixel(0.615, 0.30)
        for (actual, expected) in zip(head, [26, 179, 153]) {
            #expect(abs(actual - expected) <= 3)
        }
        #expect(pixel(0.385, 0.70) != head)
    }

    // MARK: - Helpers

    private func averageCenterAlpha(_ image: CGImage) -> CGFloat {
        let width = image.width
        let height = image.height
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        var pixel = [UInt8](repeating: 0, count: 4)
        guard let ctx = CGContext(
            data: &pixel,
            width: 1,
            height: 1,
            bitsPerComponent: 8,
            bytesPerRow: 4,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return 0 }

        ctx.draw(
            image,
            in: CGRect(
                x: -CGFloat(width) / 2 + 0.5,
                y: -CGFloat(height) / 2 + 0.5,
                width: CGFloat(width),
                height: CGFloat(height)
            )
        )
        return CGFloat(pixel[3]) / 255
    }
}
