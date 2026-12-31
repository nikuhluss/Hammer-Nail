import UIKit
import Testing
@testable import HammerAndNail

struct BoardCameraTests {
    @Test func theNailIsNearTheMiddleAndSinksDownTheScreen() {
        let screen = CGSize(width: 393, height: 852)
        let raised = BoardCamera.screenPoint(worldY: NailProgressDepth.worldY(progress: 0), in: screen)
        let driven = BoardCamera.screenPoint(worldY: NailProgressDepth.worldY(progress: 1), in: screen)
        #expect(raised.x == 196.5)
        #expect(raised.y < driven.y)
        #expect((250...520).contains(raised.y) && (250...520).contains(driven.y))
    }
}
