#if os(visionOS)
import CoreGraphics
import RealityKit
import UIKit
import yl33lyMusicCore

final class VinylDisc {
    let entity = Entity()
    let radius: Float

    private let label: ModelEntity

    init(radius: Float, grooves: TextureResource?) {
        self.radius = radius
        let body = ModelEntity(
            mesh: .generateCylinder(height: Self.thickness, radius: radius),
            materials: [SimpleMaterial(color: UIColor(white: 0.03, alpha: 1), roughness: 0.35, isMetallic: false)]
        )
        let surface = ModelEntity(
            mesh: .generatePlane(width: radius * 2, depth: radius * 2, cornerRadius: radius),
            materials: [Self.surface(grooves)]
        )
        surface.position.y = Self.thickness / 2 + Self.gap
        let labelSide = radius * Self.labelShare * 2
        label = ModelEntity(
            mesh: .generatePlane(width: labelSide, depth: labelSide, cornerRadius: labelSide / 2),
            materials: [Self.blank]
        )
        label.position.y = Self.thickness / 2 + Self.gap * 2
        for part in [body, surface, label] {
            entity.addChild(part)
        }
    }

    func show(_ texture: TextureResource?) {
        label.model?.materials = [texture.map { UnlitMaterial(texture: $0) } ?? Self.blank]
    }

    func turn(to angle: Float) {
        entity.orientation = simd_quatf(angle: -angle, axis: [0, 1, 0])
    }

    static func grooves() async -> TextureResource? {
        guard let image = await drawGrooves() else { return nil }
        return try? await TextureResource(image: image, options: .init(semantic: .color))
    }

    private static func surface(_ grooves: TextureResource?) -> PhysicallyBasedMaterial {
        var material = PhysicallyBasedMaterial()
        material.baseColor = .init(tint: .white, texture: grooves.map { .init($0) })
        if grooves == nil { material.baseColor = .init(tint: UIColor(white: 0.05, alpha: 1)) }
        material.roughness = 0.3
        material.metallic = 0.2
        material.clearcoat = 0.8
        return material
    }

    @concurrent
    private nonisolated static func drawGrooves() async -> CGImage? {
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let context = CGContext(
                  data: nil, width: textureSide, height: textureSide, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
              ) else { return nil }
        let side = CGFloat(textureSide)
        context.setFillColor(red: 0.03, green: 0.03, blue: 0.035, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: side, height: side))
        context.setLineWidth(1)
        var radius = side / 2 * grooveStart
        var index = 0
        while radius < side / 2 * grooveEnd {
            let isTrackGap = index % ringsPerTrack == 0
            let shade: CGFloat = isTrackGap ? 0.015 : 0.05 + 0.04 * CGFloat(index % 5) / 4
            context.setStrokeColor(red: shade, green: shade, blue: shade, alpha: 1)
            context.strokeEllipse(in: CGRect(x: side / 2 - radius, y: side / 2 - radius, width: radius * 2, height: radius * 2))
            radius += ringStep
            index += 1
        }
        return context.makeImage()
    }

    private static var blank: UnlitMaterial { UnlitMaterial(color: UIColor(white: 0.75, alpha: 1)) }

    static let thickness: Float = 0.003
    private static let gap: Float = 0.0004
    private static let labelShare: Float = 0.34
    private nonisolated static let textureSide = 1024
    private nonisolated static let grooveStart: CGFloat = 0.36
    private nonisolated static let grooveEnd: CGFloat = 0.97
    private nonisolated static let ringStep: CGFloat = 1.5
    private nonisolated static let ringsPerTrack = 38
}
#endif
