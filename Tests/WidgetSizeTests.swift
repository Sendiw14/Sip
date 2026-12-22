import SipCore
import SwiftUI
import XCTest
@testable import Sip

/// The widget surfaces at the smallest sizes iOS uses, at the default and the largest standard text size, with a full day.
/// The pictures are attached to the result to look at.
@MainActor
final class WidgetSizeTests: XCTestCase {
    private var full: LedgerSnapshot {
        var s = LedgerSnapshot.placeholder
        s.countedML = 2_500
        return s
    }

    private func image(_ view: some View, _ size: CGSize, _ type: DynamicTypeSize) throws {
        let renderer = ImageRenderer(content: view.frame(width: size.width, height: size.height).environment(\.dynamicTypeSize, type))
        renderer.scale = 3
        let image = try XCTUnwrap(renderer.uiImage)
        let shot = XCTAttachment(image: image)
        shot.lifetime = .keepAlways
        add(shot)
    }

    func testMediumAndStandByRender() throws {
        for type in [DynamicTypeSize.large, .xxxLarge] {
            try image(MediumSurface(s: full, style: SurfaceStyle(accented: false)), CGSize(width: 321, height: 148), type)
            try image(StandBySurface(s: full, style: SurfaceStyle(accented: false)), CGSize(width: 148, height: 148), type)
        }
    }
}
