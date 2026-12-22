import SipCore
import SwiftUI
import XCTest
@testable import Sip

/// The widget surfaces at the smallest sizes iOS uses, at the largest standard text size, with a full day.
@MainActor
final class WidgetSizeTests: XCTestCase {
    private var full: LedgerSnapshot {
        var s = LedgerSnapshot.placeholder
        s.countedML = 2_500
        return s
    }

    private func image(_ view: some View, _ size: CGSize) throws -> UIImage {
        let renderer = ImageRenderer(content: view.frame(width: size.width, height: size.height).environment(\.dynamicTypeSize, .xxxLarge))
        renderer.scale = 3
        let image = try XCTUnwrap(renderer.uiImage)
        let shot = XCTAttachment(image: image)
        shot.lifetime = .keepAlways
        add(shot)
        return image
    }

    func testMediumAndStandByRender() throws {
        _ = try image(MediumSurface(s: full, style: SurfaceStyle(accented: false)), CGSize(width: 321, height: 148))
        _ = try image(StandBySurface(s: full, style: SurfaceStyle(accented: false)), CGSize(width: 148, height: 148))
    }
}
