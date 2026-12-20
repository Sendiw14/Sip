import SwiftUI
import UIKit
import XCTest

/// D-22 route A and the art match test of the upgrade prompt (11.1): every asset in
/// design/sip2/art/manifest.json, drawn from the asset catalog's vector data, matches its
/// 3x reference render. Species are drawn by stacking their layer images in manifest order.
/// Writes the scores and the Blue Tang comparison to docs/evidence/sip2/spikes/.
@MainActor
final class ArtRouteTests: XCTestCase {
    private static let repo = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
    private static let pack = repo.appending(path: "design/sip2")
    private static let evidence = repo.appending(path: "docs/evidence/sip2/spikes")

    private struct Entry: Decodable {
        let viewBox: [Double]
        let layers: [String]?
        let reference: String
    }

    private struct Manifest: Decodable {
        let species: [String: Entry]
        let scenery: [String: Entry]
    }

    /// Mean absolute difference over all RGBA channels, 0 to 1 (`[sample]` limit 0.02).
    private let limit = 0.02

    func testEveryAssetMatchesItsReference() throws {
        let data = try Data(contentsOf: Self.pack.appending(path: "art/manifest.json"))
        let manifest = try JSONDecoder().decode(Manifest.self, from: data)
        try FileManager.default.createDirectory(at: Self.evidence, withIntermediateDirectories: true)

        var lines = ["asset | layers | mean difference | result"]
        let all = manifest.species.map { ($0.key, $0.value, true) } + manifest.scenery.map { ($0.key, $0.value, false) }
        for (name, entry, isSpecies) in all.sorted(by: { $0.0 < $1.0 }) {
            let names = isSpecies ? (entry.layers ?? []).map { "\(name).\($0)" } : [name]
            let size = CGSize(width: entry.viewBox[0], height: entry.viewBox[1])
            let rendered = try XCTUnwrap(render(names, size: size), "\(name) did not render")
            let reference = try XCTUnwrap(UIImage(contentsOfFile: Self.pack.appending(path: entry.reference).path)?.cgImage)
            let w = reference.width, h = reference.height
            let a = pixels(rendered, w, h), b = pixels(reference, w, h)
            let diff = zip(a, b).reduce(0.0) { $0 + abs(Double($1.0) - Double($1.1)) } / Double(a.count) / 255
            let ok = diff < limit
            lines.append("\(name) | \(names.count) | \(String(format: "%.4f", diff)) | \(ok ? "pass" : "FAIL")")
            XCTAssertLessThan(diff, limit, "\(name) differs from its reference")
            if name == "blue-tang" {
                try UIImage(cgImage: rendered).pngData()?.write(to: Self.evidence.appending(path: "blue-tang-routeA@3x.png"))
                try diffImage(a, b, w, h).pngData()?.write(to: Self.evidence.appending(path: "blue-tang-routeA-diff@3x.png"))
            }
        }
        try (lines.joined(separator: "\n") + "\n").write(to: Self.evidence.appending(path: "art-route.txt"), atomically: true, encoding: .utf8)
    }

    private func render(_ names: [String], size: CGSize) -> CGImage? {
        let view = ZStack {
            ForEach(names, id: \.self) { Image($0).resizable() }
        }
        .frame(width: size.width, height: size.height)
        let renderer = ImageRenderer(content: view)
        renderer.scale = 3
        return renderer.cgImage
    }

    /// Premultiplied RGBA bytes of the image drawn at w by h.
    private func pixels(_ image: CGImage, _ w: Int, _ h: Int) -> [UInt8] {
        var bytes = [UInt8](repeating: 0, count: w * h * 4)
        bytes.withUnsafeMutableBytes { buffer in
            let context = CGContext(data: buffer.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                    space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
            context?.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        }
        return bytes
    }

    /// Red where the two differ, scaled so a 10 percent channel difference is full red.
    private func diffImage(_ a: [UInt8], _ b: [UInt8], _ w: Int, _ h: Int) -> UIImage {
        var out = [UInt8](repeating: 255, count: w * h * 4)
        for i in stride(from: 0, to: a.count, by: 4) {
            let d = (0..<4).map { abs(Int(a[i + $0]) - Int(b[i + $0])) }.max() ?? 0
            let v = UInt8(min(255, d * 10))
            out[i] = 255; out[i + 1] = 255 - v; out[i + 2] = 255 - v; out[i + 3] = 255
        }
        let provider = CGDataProvider(data: Data(out) as CFData)!
        let image = CGImage(width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: w * 4,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!,
                            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                            provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent)!
        return UIImage(cgImage: image)
    }
}
