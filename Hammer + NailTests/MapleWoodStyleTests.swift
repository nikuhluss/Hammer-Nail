import Foundation
import Testing
import UIKit
import SceneKit
@testable import HammerAndNail

struct MapleWoodStyleTests {

    @Test func maplePaletteIsWarmCreamyHoney() {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        #expect(MapleWoodStyle.faceBase.getRed(&r, green: &g, blue: &b, alpha: &a))
        #expect(r > 0.85)
        #expect(g > 0.70)
        #expect(b > 0.45)
        #expect(b < g)
        #expect(g < r || abs(g - r) < 0.2)

        // Distinctly lighter / creamier than the old flat brown board (0.6, 0.4, 0.2).
        #expect(MapleWoodStyle.faceBaseLuminance() > 0.55)
    }

    @Test func boxMaterialsProvideFaceAndEndGrain() {
        let materials = MapleWoodStyle.boxMaterials()
        #expect(materials.count == 6)
        // SceneKit order: front, right, back, left, top, bottom.
        // Faces use maple grain; short ±X sides use end-grain rings.
        #expect(materials[0].diffuse.contents is UIImage) // front face
        #expect(materials[1].diffuse.contents is UIImage) // right end
        #expect(materials[2].diffuse.contents is UIImage) // back face
        #expect(materials[3].diffuse.contents is UIImage) // left end
        #expect(materials[4].diffuse.contents is UIImage) // top face
        #expect(materials[5].diffuse.contents is UIImage) // bottom face
    }

    @Test func proceduralTexturesRenderNonEmptyImages() {
        let face = MapleWoodStyle.faceGrainImage(size: 64)
        let end = MapleWoodStyle.endGrainImage(size: 64)
        #expect(face.size.width == 64)
        #expect(face.size.height == 64)
        #expect(end.size.width == 64)
        #expect(end.size.height == 64)
    }

    @Test func mapleBoardStaysReadableAgainstDarkNails() {
        // Dark nail shaft should keep strong contrast on pale maple.
        let nail = UIColor.darkGray
        let contrast = ShopRowCopy.contrastRatio(foreground: nail, background: MapleWoodStyle.faceBase)
        #expect(contrast >= 3.0)
    }
}
