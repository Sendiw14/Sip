import SipCore
import SwiftUI
import UIKit

/// One species' Sip 2.0 art, from the manifest (Appendix B). Layers are drawn back to front.
struct SpeciesArt: Sendable {
    enum Faces: Sendable { case right, up }
    enum Motion: Sendable { case fish, jelly, glide }

    let name: String
    /// The SVG view box; pivots are in these units.
    let size: CGSize
    let layers: [String]
    let pivots: [String: CGPoint]
    let faces: Faces
    let motion: Motion
    let reefWidth: CGFloat
    let todayWidth: CGFloat?
    /// Only the not-yet-found ghost is drawn (the Sea Turtle); the found species uses the fallback.
    let ghostOnly: Bool

    func layerName(_ layer: String) -> String { "\(name).\(layer)" }
}

struct SceneryArt: Sendable {
    enum Anchor: Sendable { case bottomCentre, centre }
    let name: String
    let size: CGSize
    let anchor: Anchor
}

/// How a species is drawn (D-23): its 2.0 art, or the paper-cut fallback renderer.
enum ArtRegistry {
    enum Source: Equatable {
        case art(String)
        case fallback
    }

    /// Species ids are the reef engine's camelCase ids; the table is generated from the manifest.
    static func source(for speciesID: String, found: Bool = true) -> Source {
        guard let art = species[speciesID], !(art.ghostOnly && found) else { return .fallback }
        return .art(art.name)
    }

    /// The species still on the fallback when found, for the Gate reports' "art pending" list.
    static var artPending: [Species] {
        ReefCatalog.species.filter { source(for: $0.id) == .fallback }
    }
}

/// Resolves each asset once per size and keeps the bitmap (route A, D-22: vector images in the
/// asset catalog, rasterised at the size they are drawn, never parsed at run time).
@MainActor
final class ArtStore {
    static let shared = ArtStore()

    private struct Key: Hashable {
        let name: String
        let width: Int
        let scale: Int
    }

    private var cache: [Key: Image] = [:]

    /// Widths are rounded to whole points, so a creature changing size by a fraction reuses its bitmap.
    func image(_ name: String, width: CGFloat, scale: CGFloat) -> Image? {
        guard width.isFinite, scale.isFinite else { return nil }
        let key = Key(name: name, width: Int(width.rounded()), scale: Int(scale.rounded()))
        if let hit = cache[key] { return hit }
        guard key.width > 0, let source = UIImage(named: name) else { return nil }
        let height = CGFloat(key.width) * source.size.height / max(source.size.width, 1)
        let format = UIGraphicsImageRendererFormat()
        format.scale = CGFloat(max(key.scale, 1))
        let bitmap = UIGraphicsImageRenderer(size: CGSize(width: CGFloat(key.width), height: height), format: format).image { _ in
            source.draw(in: CGRect(x: 0, y: 0, width: CGFloat(key.width), height: height))
        }
        let image = Image(uiImage: bitmap)
        cache[key] = image
        return image
    }

    /// Every layer of a species at one drawn width.
    func layers(of art: SpeciesArt, width: CGFloat, scale: CGFloat) -> [(String, Image)] {
        art.layers.compactMap { layer in image(art.layerName(layer), width: width, scale: scale).map { (layer, $0) } }
    }

    func removeAll() { cache.removeAll() }

    var count: Int { cache.count }
}
