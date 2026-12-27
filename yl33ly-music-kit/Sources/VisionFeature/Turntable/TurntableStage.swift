#if os(visionOS)
import RealityKit
import UIKit
import yl33lyMusicCore

final class TurntableStage {
    struct Playing {
        var hasTrack: Bool
        var isRunning: Bool
        var progress: Float
        var levels: [Float]
    }

    enum Part {
        case record
        case tonearm
    }

    let root = Entity()
    let deck = Entity()
    var isMotionReduced = false

    private let disc: VinylDisc
    private let arm = Entity()
    private let sleeve: ModelEntity
    private var bars: [ModelEntity] = []
    private var motor = TurntableMotor()
    private var levels = [Float](repeating: 0, count: 5)
    private var yaw = Tonearm.restYaw
    private var lift = TurntableStage.raised
    private var draggedYaw: Float?
    private var artworkID: String?
    private let geometry = Tonearm.standard

    init(grooves: TextureResource?) {
        disc = VinylDisc(radius: Self.recordRadius, grooves: grooves)
        sleeve = ModelEntity(
            mesh: .generatePlane(width: Self.sleeveSide, height: Self.sleeveSide, cornerRadius: 0.004),
            materials: [UnlitMaterial(color: UIColor(white: 0.2, alpha: 1))]
        )
        root.position.y = Self.floor
        deck.position = [Self.discOffset, Self.plinthSize.y, 0]
        root.addChild(deck)
        buildPlinth()
        buildRecord()
        buildArm()
        buildBars()
        buildSleeve()
    }

    func part(of entity: Entity) -> Part? {
        if entity == disc.entity { return .record }
        if entity == arm { return .tonearm }
        return nil
    }

    func show(_ artwork: VisionModel.Artwork?) {
        guard artwork?.coverID != artworkID else { return }
        artworkID = artwork?.coverID
        disc.show(artwork?.texture)
        sleeve.isEnabled = artwork != nil
        if let artwork { sleeve.model?.materials = [UnlitMaterial(texture: artwork.texture)] }
        let glow = UnlitMaterial(color: artwork?.lightColor ?? UIColor(white: 0.6, alpha: 1))
        for bar in bars { bar.model?.materials = [glow] }
    }

    func drag(toward point: SIMD3<Float>) {
        draggedYaw = geometry.yaw(toward: SIMD2(point.x, point.z))
    }

    func drop() -> Tonearm.Placement? {
        defer { draggedYaw = nil }
        return draggedYaw.map { geometry.placement(at: $0) }
    }

    func advance(by seconds: Double, playing: Playing) {
        motor.advance(by: seconds, isRunning: playing.isRunning && draggedYaw == nil && !isMotionReduced)
        disc.turn(to: motor.angle)

        let target = draggedYaw ?? (playing.hasTrack ? geometry.yaw(at: playing.progress) : Tonearm.restYaw)
        yaw = draggedYaw ?? Easing.approach(yaw, target, over: seconds, timeConstant: Self.armTime)
        let isLowered = playing.isRunning && draggedYaw == nil && abs(yaw - target) < Self.settled
        lift = Easing.approach(lift, isLowered ? 0 : Self.raised, over: seconds, timeConstant: Self.liftTime)
        arm.orientation = simd_quatf(angle: yaw, axis: [0, 1, 0]) * simd_quatf(angle: -lift, axis: [1, 0, 0])

        for index in levels.indices {
            let level = isMotionReduced || !playing.levels.indices.contains(index) ? 0 : playing.levels[index]
            levels[index] = Easing.approach(levels[index], level, over: seconds, timeConstant: Self.levelTime)
        }
        for (index, bar) in bars.enumerated() {
            let turn = Float(index) / Float(bars.count)
            let height = Self.barMinimum + Self.barRange * CoverWallLayout.level(at: abs(2 * turn - 1), in: levels)
            bar.scale.y = height
            bar.position.y = height / 2
        }
    }

    private func buildPlinth() {
        let plinth = ModelEntity(
            mesh: .generateBox(size: Self.plinthSize, cornerRadius: 0.012),
            materials: [SimpleMaterial(color: UIColor(white: 0.09, alpha: 1), roughness: 0.25, isMetallic: false)]
        )
        plinth.position.y = Self.plinthSize.y / 2
        plinth.components.set(GroundingShadowComponent(castsShadow: true))
        root.addChild(plinth)
    }

    private func buildRecord() {
        let platter = ModelEntity(
            mesh: .generateCylinder(height: Self.platterHeight, radius: Self.recordRadius - 0.004),
            materials: [Self.metal]
        )
        platter.position.y = Self.platterHeight / 2
        deck.addChild(platter)
        disc.entity.position.y = Self.platterHeight + VinylDisc.thickness / 2
        disc.entity.components.set(CollisionComponent(shapes: [
            .generateBox(size: [Self.recordRadius * 2, 0.01, Self.recordRadius * 2]),
        ]))
        disc.entity.components.set(InputTargetComponent())
        disc.entity.components.set(HoverEffectComponent(.highlight(.default)))
        deck.addChild(disc.entity)
        let spindle = ModelEntity(mesh: .generateCylinder(height: 0.012, radius: 0.003), materials: [Self.metal])
        spindle.position.y = Self.platterHeight + 0.006
        deck.addChild(spindle)
    }

    private func buildArm() {
        let base = ModelEntity(mesh: .generateCylinder(height: Self.armHeight, radius: 0.02), materials: [Self.metal])
        base.position = [geometry.pivot.x, Self.armHeight / 2, geometry.pivot.y]
        deck.addChild(base)

        let tube = ModelEntity(
            mesh: .generateBox(size: [0.007, 0.007, geometry.length], cornerRadius: 0.003), materials: [Self.metal]
        )
        tube.position.z = geometry.length / 2
        let weight = ModelEntity(
            mesh: .generateBox(size: [0.026, 0.026, 0.034], cornerRadius: 0.008), materials: [Self.metal]
        )
        weight.position.z = -0.03
        let head = ModelEntity(
            mesh: .generateBox(size: [0.018, Self.headHeight, 0.03], cornerRadius: 0.003),
            materials: [SimpleMaterial(color: .black, roughness: 0.4, isMetallic: false)]
        )
        head.position = [0, -Self.headHeight / 2, geometry.length]
        for part in [tube, weight, head] { arm.addChild(part) }

        arm.position = [geometry.pivot.x, Self.armHeight, geometry.pivot.y]
        arm.components.set(CollisionComponent(shapes: [
            .generateBox(size: [0.04, 0.04, geometry.length + 0.04]).offsetBy(translation: [0, 0, geometry.length / 2]),
        ]))
        arm.components.set(InputTargetComponent())
        arm.components.set(HoverEffectComponent(.highlight(.default)))
        deck.addChild(arm)
    }

    private func buildBars() {
        let mesh = MeshResource.generateBox(size: [0.004, 1, 0.004])
        bars = (0..<Self.barCount).map { index in
            let bar = ModelEntity(mesh: mesh, materials: [UnlitMaterial(color: UIColor(white: 0.6, alpha: 1))])
            let angle = Float(index) / Float(Self.barCount) * 2 * .pi
            bar.position = [sin(angle) * Self.barRadius, 0, cos(angle) * Self.barRadius]
            bar.scale.y = Self.barMinimum
            deck.addChild(bar)
            return bar
        }
    }

    private func buildSleeve() {
        sleeve.position = [Self.discOffset, Self.plinthSize.y + Self.sleeveSide / 2, -Self.plinthSize.z / 2 - 0.02]
        sleeve.orientation = simd_quatf(angle: -0.12, axis: [1, 0, 0])
        sleeve.isEnabled = false
        root.addChild(sleeve)
    }

    private static var metal: SimpleMaterial {
        SimpleMaterial(color: UIColor(white: 0.8, alpha: 1), roughness: 0.2, isMetallic: true)
    }

    private static let floor: Float = -0.2
    private static let plinthSize: SIMD3<Float> = [0.48, 0.05, 0.38]
    private static let discOffset: Float = -0.06
    private static let recordRadius: Float = 0.15
    private static let platterHeight: Float = 0.012
    private static let armHeight: Float = 0.035
    private static let headHeight: Float = 0.02
    private static let sleeveSide: Float = 0.3
    private static let barCount = 40
    private static let barRadius: Float = 0.163
    private static let barMinimum: Float = 0.002
    private static let barRange: Float = 0.022
    private static let raised: Float = 0.06
    private static let settled: Float = 0.02
    private static let armTime = 0.35
    private static let liftTime = 0.18
    private static let levelTime = 0.07
}
#endif
