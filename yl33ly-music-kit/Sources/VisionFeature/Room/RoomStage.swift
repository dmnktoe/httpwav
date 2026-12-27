#if os(visionOS)
import LibraryStore
import RealityKit
import UIKit
import yl33lyMusicCore

final class RoomStage {
    enum Target {
        case album(String)
        case sleeve
    }

    let root = Entity()
    var isMotionReduced = false
    var lightsSurroundings = true {
        didSet {
            if lightsSurroundings != oldValue { applySurroundingsLight() }
        }
    }

    private struct Tile {
        let albumID: String
        let slot: CoverWallLayout.Slot
        let entity: ModelEntity
        var opacity: Float = 0
        var push: Float = 0
    }

    private let layout = CoverWallLayout.standard
    private let wall = Entity()
    private let centerpiece = Entity()
    private let sleeve: ModelEntity
    private let disc: VinylDisc
    private let spot = Entity()
    private let glow = Entity()
    private var tiles: [Tile] = []
    private var motor = TurntableMotor()
    private var bass: Float = 0
    private var artworkID: String?

    init(grooves: TextureResource?) {
        disc = VinylDisc(radius: Self.discRadius, grooves: grooves)
        sleeve = ModelEntity(
            mesh: .generatePlane(width: Self.sleeveSide, height: Self.sleeveSide, cornerRadius: 0.012),
            materials: [UnlitMaterial(color: UIColor(white: 0.2, alpha: 1))]
        )
        root.addChild(wall)
        buildCenterpiece()
        buildLights()
    }

    func target(of entity: Entity) -> Target? {
        if entity == sleeve { return .sleeve }
        return tiles.first { $0.entity == entity }.map { .album($0.albumID) }
    }

    func show(_ artwork: VisionModel.Artwork?) {
        guard artwork?.coverID != artworkID else { return }
        artworkID = artwork?.coverID
        centerpiece.isEnabled = artwork != nil
        spot.isEnabled = artwork != nil
        guard let artwork else { return }
        sleeve.model?.materials = [UnlitMaterial(texture: artwork.texture)]
        disc.show(artwork.texture)
        spot.components.set(SpotLightComponent.ProjectiveTexture(texture: artwork.texture))
        glow.components.set(PointLightComponent(
            cgColor: artwork.lightColor.cgColor, intensity: Self.glowIntensity, attenuationRadius: Self.glowRadius
        ))
    }

    func hang(_ albums: [AlbumRow], covers: CoverArtCache) async {
        for tile in tiles { tile.entity.removeFromParent() }
        tiles = []
        let mesh = MeshResource.generatePlane(width: Self.tileSide, height: Self.tileSide, cornerRadius: 0.012)
        for (album, slot) in zip(albums, layout.slots) {
            guard let coverID = album.coverArt, let image = try? await covers.image(id: coverID, size: .grid),
                  let texture = try? await TextureResource(image: image, options: .init(semantic: .color)) else {
                if Task.isCancelled { return }
                continue
            }
            guard !Task.isCancelled else { return }
            let entity = ModelEntity(mesh: mesh, materials: [UnlitMaterial(texture: texture)])
            entity.position = layout.position(of: slot)
            entity.orientation = simd_quatf(angle: -slot.angle, axis: [0, 1, 0])
            entity.components.set(OpacityComponent(opacity: 0))
            Self.makeSelectable(entity, side: Self.tileSide, label: "\(album.name), \(album.artist)")
            wall.addChild(entity)
            tiles.append(Tile(albumID: album.id, slot: slot, entity: entity))
        }
    }

    func advance(by seconds: Double, isRunning: Bool, levels: [Float]) {
        let levels = isMotionReduced ? [] : levels
        motor.advance(by: seconds, isRunning: isRunning && !isMotionReduced)
        disc.turn(to: motor.angle)

        bass = Easing.approach(bass, levels.first ?? 0, over: seconds, timeConstant: Self.bassTime)
        spot.components[SpotLightComponent.self]?.intensity = Self.spotIntensity * (1 + Self.pulse * bass)

        for index in tiles.indices {
            let slot = tiles[index].slot
            let target = Self.pushRange * CoverWallLayout.level(at: slot.spread, in: levels)
            tiles[index].push = Easing.approach(tiles[index].push, target, over: seconds, timeConstant: Self.pushTime)
            tiles[index].entity.position = layout.position(of: slot, push: tiles[index].push)
            guard tiles[index].opacity < 1 else { continue }
            let opacity = Easing.approach(tiles[index].opacity, 1, over: seconds, timeConstant: Self.fadeTime)
            tiles[index].opacity = opacity > Self.opaque ? 1 : opacity
            if tiles[index].opacity == 1 {
                tiles[index].entity.components.remove(OpacityComponent.self)
            } else {
                tiles[index].entity.components.set(OpacityComponent(opacity: opacity))
            }
        }
    }

    private func buildCenterpiece() {
        centerpiece.position = [-0.13, 1.62, -2.6]
        centerpiece.isEnabled = false
        let stand = Entity()
        stand.position = [Self.sleeveSide / 2, 0, -0.03]
        stand.orientation = simd_quatf(angle: .pi / 2, axis: [1, 0, 0])
        stand.addChild(disc.entity)
        centerpiece.addChild(stand)
        Self.makeSelectable(sleeve, side: Self.sleeveSide, label: String(localized: "Play or Pause"))
        centerpiece.addChild(sleeve)
        root.addChild(centerpiece)
    }

    private func buildLights() {
        spot.position = [0, 2.6, -1.5]
        spot.orientation = simd_quatf(angle: -.pi / 2, axis: [1, 0, 0])
        spot.components.set(SpotLightComponent(
            color: .white, intensity: Self.spotIntensity, innerAngleInDegrees: 28, outerAngleInDegrees: 34,
            attenuationRadius: 4
        ))
        spot.isEnabled = false
        glow.position = [0, 1.6, -2.2]
        glow.components.set(PointLightComponent(
            cgColor: UIColor.white.cgColor, intensity: Self.glowIntensity, attenuationRadius: Self.glowRadius
        ))
        root.addChild(spot)
        root.addChild(glow)
        applySurroundingsLight()
    }

    private func applySurroundingsLight() {
        if lightsSurroundings {
            spot.components.set(SpotLightComponent.SurroundingsLight())
            glow.components.set(PointLightComponent.SurroundingsLight())
        } else {
            spot.components.remove(SpotLightComponent.SurroundingsLight.self)
            glow.components.remove(PointLightComponent.SurroundingsLight.self)
        }
    }

    private static func makeSelectable(_ entity: Entity, side: Float, label: String) {
        entity.components.set(CollisionComponent(shapes: [.generateBox(size: [side, side, 0.01])]))
        entity.components.set(InputTargetComponent())
        entity.components.set(HoverEffectComponent(.highlight(.default)))
        var accessibility = AccessibilityComponent()
        accessibility.isAccessibilityElement = true
        accessibility.label = LocalizedStringResource(stringLiteral: label)
        accessibility.traits = .button
        accessibility.systemActions = .activate
        entity.components.set(accessibility)
    }

    private static let tileSide: Float = 0.36
    private static let sleeveSide: Float = 0.9
    private static let discRadius: Float = 0.42
    private static let spotIntensity: Float = 9000
    private static let glowIntensity: Float = 12000
    private static let glowRadius: Float = 3
    private static let pulse: Float = 0.35
    private static let pushRange: Float = 0.16
    private static let opaque: Float = 0.99
    private static let bassTime = 0.15
    private static let pushTime = 0.1
    private static let fadeTime = 0.3
}
#endif
