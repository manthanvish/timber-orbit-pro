//
//  SeedDropGame.swift
//  Timber Orbit Pro
//
//  Seed Drop: a small planet spins in front of the camera with stumps, trees
//  and rocks standing around its rim. A drone hovers above it; each tap drops a
//  seed that takes a moment to fall. A seed that lands on a stump grows a tree
//  (which then becomes an obstacle), one that hits a tree or rock bounces off,
//  and one that lands on bare ground is wasted. Replant every stump to restore
//  the planet; run out of seeds and the run is over.
//

import SceneKit
import UIKit
import simd

protocol SeedDropGameDelegate: AnyObject {
    func seedDrop(_ game: SeedDropGame, didTrigger event: SeedDropGame.Event)
}

final class SeedDropGame {

    enum Event {
        case planted(points: Int, combo: Int, golden: Bool, at: SIMD3<Float>)
        case wasted(at: SIMD3<Float>)
        case bounced(at: SIMD3<Float>)
        case planetRestored(bonus: Int)
        case newPlanet(Int)
        case outOfSeeds
    }

    struct Stats {
        var score = 0
        var planet = 1
        var seeds = 0
        var stumpsLeft = 0
        var combo = 0
        var planted = 0
        var planetsRestored = 0
    }

    let scene = SCNScene()
    let cameraNode = SCNNode()
    weak var delegate: SeedDropGameDelegate?
    private(set) var stats = Stats()
    private(set) var isOver = false
    private(set) var isPaused = false

    // MARK: World

    private enum ItemKind { case stump, goldenStump, tree, rock }

    private final class Item {
        var kind: ItemKind
        let angle: Float
        var node: SCNNode
        init(kind: ItemKind, angle: Float, node: SCNNode) {
            self.kind = kind
            self.angle = angle
            self.node = node
        }
    }

    private struct FallingSeed {
        let node: SCNNode
        var progress: Float
    }

    private static let radius: Float = 5
    private static let slotCount = 14
    /// Drop start and landing heights (world space, above the planet's top).
    private static let dropY: Float = radius + 2.6
    private static let landY: Float = radius + 0.2

    private let spinPivot = SCNNode()
    private var planetContent: SCNNode?
    private let drone = SCNNode()
    private let seedTemplate: SCNNode
    private var items: [Item] = []
    private var falling: [FallingSeed] = []
    private var rotation: Float = 0
    private var planetTime: Float = 0
    private var cooldown: Float = 0
    /// Counts down while one planet hands over to the next.
    private var transition: Float = 0
    private var rng: SeededRandom

    // MARK: Init

    init(highQuality: Bool) {
        rng = SeededRandom(seed: UInt64(Date().timeIntervalSince1970))
        seedTemplate = SeedDropGame.makeSeed()
        scene.background.contents = Theme.backgroundImage
        scene.rootNode.addChildNode(spinPivot)

        let camera = SCNCamera()
        camera.fieldOfView = 46
        camera.zNear = 0.5
        camera.zFar = 200
        if highQuality {
            camera.wantsHDR = true
            camera.wantsExposureAdaptation = false
            camera.bloomIntensity = 0.6
            camera.bloomThreshold = 0.8
        }
        cameraNode.camera = camera
        // Straight-on view keeps the rim in clean profile; the planet sits low so
        // the drone stays clear of the HUD.
        cameraNode.simdPosition = SIMD3(0, 3.9, 19.4)
        cameraNode.simdLook(at: SIMD3(0, 3.9, 0))
        scene.rootNode.addChildNode(cameraNode)

        addLights()
        buildDrone()
        buildPlanet(number: 1, animated: false)
    }

    private func addLights() {
        let ambient = SCNNode()
        ambient.light = SCNLight()
        ambient.light?.type = .ambient
        ambient.light?.color = UIColor(hex: 0x9C95D8)
        ambient.light?.intensity = 560
        scene.rootNode.addChildNode(ambient)

        let sun = SCNNode()
        sun.light = SCNLight()
        sun.light?.type = .directional
        sun.light?.intensity = 1050
        sun.light?.color = UIColor(hex: 0xFFF3E0)
        sun.simdPosition = SIMD3(-10, 14, 14)
        sun.simdLook(at: .zero)
        scene.rootNode.addChildNode(sun)

        let rim = SCNNode()
        rim.light = SCNLight()
        rim.light?.type = .directional
        rim.light?.intensity = 380
        rim.light?.color = UIColor(hex: 0x2CB1FF)
        rim.simdPosition = SIMD3(12, -4, -10)
        rim.simdLook(at: .zero)
        scene.rootNode.addChildNode(rim)
    }

    // MARK: Models

    private func buildDrone() {
        var mb = MeshBuilder()
        let pink = UIColor(hex: 0xFF6CAB).vec
        let steel = UIColor(hex: 0x6B6F80).vec
        mb.icosphere(radius: 0.55, subdivisions: 1, scale: SIMD3(1.35, 0.75, 1.0)) { _ in pink }
        mb.icosphere(center: SIMD3(0, 0.26, 0.18), radius: 0.3, subdivisions: 1) { _ in UIColor(hex: 0x2CB1FF).vec }
        for x: Float in [-1, 1] {
            mb.box(center: SIMD3(0.75 * x, 0.05, 0), size: SIMD3(0.7, 0.12, 0.16), color: steel)
            mb.prism(sides: 6, radiusBottom: 0.09, radiusTop: 0.09, height: 0.14, y0: 0.05,
                     color: steel, offset: SIMD3(1.1 * x, 0, 0))
        }
        // Seed hopper underneath
        mb.prism(sides: 8, radiusBottom: 0.08, radiusTop: 0.3, height: 0.42, y0: -0.78, color: UIColor(hex: 0x56AB2F).vec)
        mb.box(center: SIMD3(0.28, -0.05, 0.5), size: SIMD3(0.14, 0.08, 0.04), color: UIColor(hex: 0xFFE259).vec)
        mb.box(center: SIMD3(-0.28, -0.05, 0.5), size: SIMD3(0.14, 0.08, 0.04), color: UIColor(hex: 0xFFE259).vec)
        drone.addChildNode(mb.node())

        var rotor = MeshBuilder()
        rotor.prism(sides: 12, radiusBottom: 0.45, radiusTop: 0.45, height: 0.03, color: UIColor(hex: 0xD6DCE5).vec)
        let rotorGeometry = rotor.geometry()
        for x: Float in [-1, 1] {
            let r = SCNNode(geometry: rotorGeometry)
            r.simdPosition = SIMD3(1.1 * x, 0.2, 0)
            r.runAction(.repeatForever(.rotateBy(x: 0, y: CGFloat.pi * 2, z: 0, duration: 0.25)))
            drone.addChildNode(r)
        }
        drone.simdPosition = SIMD3(0, SeedDropGame.dropY + 0.55, 0)
        drone.runAction(.repeatForever(.sequence([
            .moveBy(x: 0, y: 0.15, z: 0, duration: 0.8),
            .moveBy(x: 0, y: -0.15, z: 0, duration: 0.8)
        ])))
        scene.rootNode.addChildNode(drone)
    }

    private static func makeSeed() -> SCNNode {
        var mb = MeshBuilder()
        mb.icosphere(radius: 0.2, subdivisions: 1, scale: SIMD3(0.9, 1.1, 0.9)) { _ in UIColor(hex: 0x8B5A2B).vec }
        mb.cone(sides: 5, radius: 0.08, height: 0.24, y0: 0.16, color: UIColor(hex: 0x66C24A).vec)
        return mb.node()
    }

    private func direction(_ angle: Float) -> SIMD3<Float> {
        SIMD3(sin(angle), cos(angle), 0)
    }

    private func makeNode(for kind: ItemKind, theme: PlanetTheme, angle: Float) -> SCNNode {
        let holder = SCNNode()
        let yaw = rng.float(in: 0...(2 * .pi))
        NodeFactory.place(holder, direction: direction(angle), radius: SeedDropGame.radius, yaw: yaw, sink: 0.05)
        switch kind {
        case .stump:
            let stump = NodeFactory.stump(theme: theme)
            stump.scale = SCNVector3(2.3, 2.3, 2.3)
            holder.addChildNode(stump)
        case .goldenStump:
            let stump = NodeFactory.stump(theme: theme)
            stump.scale = SCNVector3(2.3, 2.3, 2.3)
            holder.addChildNode(stump)
            let ring = SCNNode(geometry: SCNTorus(ringRadius: 0.55, pipeRadius: 0.05))
            ring.geometry?.firstMaterial = Materials.glow(UIColor(hex: 0xFFC94F))
            ring.simdPosition = SIMD3(0, 0.25, 0)
            holder.addChildNode(ring)
            let sparkle = SCNNode()
            sparkle.simdPosition = SIMD3(0, 0.6, 0)
            sparkle.addParticleSystem(ParticleFactory.sparkle())
            holder.addChildNode(sparkle)
        case .tree:
            let tree = NodeFactory.tree(rng.chanceOf(0.35) ? .big : .normal, theme: theme)
            holder.addChildNode(tree)
        case .rock:
            let rock = NodeFactory.rock(RockSpot(direction: direction(angle), radius: 0.75, yaw: 0, seed: rng.next()), theme: theme)
            holder.addChildNode(rock)
        }
        return holder
    }

    // MARK: Planets

    private func buildPlanet(number n: Int, animated: Bool) {
        let theme = SeedDropRules.theme(planet: n)
        let level = Level(id: "seeddrop-\(theme.rawValue)", planet: theme, index: 1, goal: 0, treeCount: 0,
                          rockCount: 0, parTime: 0, radius: SeedDropGame.radius, seed: UInt64(700 + theme.rawValue))
        let content = SCNNode()
        content.addChildNode(NodeFactory.planetNode(for: level))

        // Evenly spaced slots around the rim, a little jittered; unused slots are bare ground.
        let step = 2 * Float.pi / Float(SeedDropGame.slotCount)
        var slots = (0..<SeedDropGame.slotCount).map { Float($0) * step + rng.float(in: -0.08...0.08) }
        slots.shuffle(using: &rng)
        var kinds = [ItemKind](repeating: .stump, count: SeedDropRules.stumps(planet: n))
        if SeedDropRules.hasGoldenStump(planet: n) { kinds[0] = .goldenStump }
        kinds += [ItemKind](repeating: .rock, count: SeedDropRules.rocks(planet: n))
        kinds += [ItemKind](repeating: .tree, count: SeedDropRules.trees(planet: n))

        items = zip(kinds, slots).map { kind, angle in
            let node = makeNode(for: kind, theme: theme, angle: angle)
            content.addChildNode(node)
            return Item(kind: kind, angle: angle, node: node)
        }

        if let old = planetContent {
            old.runAction(.sequence([.scale(to: 0.01, duration: 0.3), .removeFromParentNode()]))
        }
        spinPivot.addChildNode(content)
        planetContent = content
        if animated {
            content.scale = SCNVector3(0.01, 0.01, 0.01)
            let grow = SCNAction.scale(to: 1, duration: 0.45)
            grow.timingMode = .easeOut
            content.runAction(.sequence([.wait(duration: 0.3), grow]))
        }

        stats.planet = n
        stats.seeds = SeedDropRules.seeds(planet: n)
        stats.stumpsLeft = SeedDropRules.stumps(planet: n)
        planetTime = 0
    }

    // MARK: Control

    /// Drops a seed from the drone. Returns false if one can't be dropped right now.
    @discardableResult
    func drop() -> Bool {
        guard !isOver, !isPaused, transition <= 0, cooldown <= 0, stats.seeds > 0 else { return false }
        stats.seeds -= 1
        cooldown = SeedDropRules.dropCooldown
        let seed = seedTemplate.clone()
        seed.simdPosition = SIMD3(0, SeedDropGame.dropY, 0)
        scene.rootNode.addChildNode(seed)
        falling.append(FallingSeed(node: seed, progress: 0))
        drone.runAction(.sequence([.moveBy(x: 0, y: 0.18, z: 0, duration: 0.06),
                                   .moveBy(x: 0, y: -0.18, z: 0, duration: 0.14)]))
        return true
    }

    func setPaused(_ value: Bool) {
        isPaused = value
        scene.isPaused = value
    }

    // MARK: Frame update

    func update(dt raw: Double) {
        guard !isPaused else { return }
        let dt = Float(clamp(raw, 0, 1.0 / 20))
        planetTime += dt
        // The planet keeps turning after a run ends, as a backdrop for the results.
        let speed = isOver ? 0.4 : SeedDropRules.spin(planet: stats.planet, time: planetTime)
        rotation += speed * dt
        spinPivot.simdOrientation = simd_quatf(angle: rotation, axis: SIMD3(0, 0, 1))
        cooldown -= dt

        for i in falling.indices.reversed() {
            falling[i].progress += dt / SeedDropRules.fallTime
            let p = min(falling[i].progress, 1)
            let y = SeedDropGame.dropY + (SeedDropGame.landY - SeedDropGame.dropY) * p * p
            falling[i].node.simdPosition = SIMD3(0, y, 0)
            falling[i].node.simdLocalRotate(by: simd_quatf(angle: dt * 6, axis: SIMD3(0, 0, 1)))
            if falling[i].progress >= 1 {
                let seed = falling.remove(at: i)
                land(seed.node)
            }
        }

        if transition > 0 {
            transition -= dt
            if transition <= 0 {
                buildPlanet(number: stats.planet + 1, animated: true)
                cooldown = 0.6
                delegate?.seedDrop(self, didTrigger: .newPlanet(stats.planet))
            }
        } else if !isOver && falling.isEmpty && stats.seeds == 0 && stats.stumpsLeft > 0 {
            isOver = true
            delegate?.seedDrop(self, didTrigger: .outOfSeeds)
        }
    }

    // MARK: Landing

    /// Angle in −π…π.
    private func wrapped(_ a: Float) -> Float {
        var x = a.truncatingRemainder(dividingBy: 2 * .pi)
        if x > .pi { x -= 2 * .pi }
        if x < -.pi { x += 2 * .pi }
        return x
    }

    private func tolerance(_ kind: ItemKind) -> Float {
        switch kind {
        case .stump, .goldenStump: return 0.13
        case .tree: return 0.11
        case .rock: return 0.12
        }
    }

    private func land(_ seed: SCNNode) {
        // The seed lands at the very top of the planet; whatever has turned there is hit.
        var hit: Item?
        var best = Float.greatestFiniteMagnitude
        for item in items {
            let d = abs(wrapped(item.angle - rotation))
            if d < tolerance(item.kind) && d < best {
                best = d
                hit = item
            }
        }
        let point = SIMD3<Float>(0, SeedDropGame.landY, 0)
        guard let item = hit else {
            waste(seed, at: point)
            return
        }
        switch item.kind {
        case .stump, .goldenStump: plant(item, seed: seed, at: point)
        case .tree, .rock: bounce(seed, at: point)
        }
    }

    private func plant(_ item: Item, seed: SCNNode, at point: SIMD3<Float>) {
        seed.removeFromParentNode()
        let golden = item.kind == .goldenStump
        let theme = SeedDropRules.theme(planet: stats.planet)
        item.node.runAction(.sequence([.scale(to: 0.01, duration: 0.12), .removeFromParentNode()]))

        let holder = SCNNode()
        NodeFactory.place(holder, direction: direction(item.angle), radius: SeedDropGame.radius,
                          yaw: rng.float(in: 0...(2 * .pi)), sink: 0.05)
        let tree = NodeFactory.tree(golden ? .golden : .normal, theme: theme)
        tree.scale = SCNVector3(0.1, 0.1, 0.1)
        holder.addChildNode(tree)
        planetContent?.addChildNode(holder)
        tree.runAction(.sequence([.scale(to: 1.15, duration: 0.22), .scale(to: 1, duration: 0.12)]))
        // A new tree is an obstacle from now on.
        item.kind = .tree
        item.node = holder

        stats.combo += 1
        var points = SeedDropRules.plantPoints(combo: stats.combo)
        if golden {
            points += SeedDropRules.goldenBonus
            stats.seeds += 1
        }
        stats.score += points
        stats.planted += 1
        stats.stumpsLeft -= 1
        ParticleFactory.spawn(ParticleFactory.leafBurst(gravity: SIMD3(0, -1, 0), color: theme.canopyColors[1]),
                              in: scene, at: point, up: SIMD3(0, 1, 0))
        delegate?.seedDrop(self, didTrigger: .planted(points: points, combo: stats.combo, golden: golden,
                                                       at: point + SIMD3(0, 1.6, 0)))
        if stats.stumpsLeft == 0 { restorePlanet() }
    }

    private func bounce(_ seed: SCNNode, at point: SIMD3<Float>) {
        stats.combo = 0
        let side: CGFloat = rng.chanceOf(0.5) ? 1 : -1
        let fly = SCNAction.moveBy(x: 3.2 * side, y: 2.2, z: 1.5, duration: 0.55)
        fly.timingMode = .easeOut
        seed.runAction(.sequence([
            .group([fly, .rotateBy(x: 0, y: 0, z: 6 * side, duration: 0.55), .fadeOut(duration: 0.55)]),
            .removeFromParentNode()
        ]))
        let shake = SCNAction.sequence([
            .moveBy(x: 0.18, y: 0, z: 0, duration: 0.04), .moveBy(x: -0.36, y: 0, z: 0, duration: 0.08),
            .moveBy(x: 0.18, y: 0, z: 0, duration: 0.04)
        ])
        cameraNode.runAction(shake)
        delegate?.seedDrop(self, didTrigger: .bounced(at: point + SIMD3(0, 1.4, 0)))
    }

    private func waste(_ seed: SCNNode, at point: SIMD3<Float>) {
        stats.combo = 0
        seed.runAction(.sequence([.scale(to: 0.01, duration: 0.2), .removeFromParentNode()]))
        ParticleFactory.spawn(ParticleFactory.woodChips(gravity: SIMD3(0, -1, 0), golden: false),
                              in: scene, at: point, up: SIMD3(0, 1, 0), lifetime: 1.2)
        delegate?.seedDrop(self, didTrigger: .wasted(at: point + SIMD3(0, 1.4, 0)))
    }

    private func restorePlanet() {
        let bonus = SeedDropRules.clearBonus(seedsLeft: stats.seeds)
        stats.score += bonus
        stats.planetsRestored += 1
        transition = 1.8
        // A rocket lifts off from the restored planet.
        let rocket = NodeFactory.rocketNode()
        rocket.simdPosition = SIMD3(0, SeedDropGame.radius, 0)
        let smoke = SCNNode()
        smoke.addParticleSystem(ParticleFactory.rocketSmoke())
        rocket.addChildNode(smoke)
        scene.rootNode.addChildNode(rocket)
        let rise = SCNAction.moveBy(x: 1.5, y: 14, z: 0, duration: 1.6)
        rise.timingMode = .easeIn
        rocket.runAction(.sequence([.group([rise, .sequence([.wait(duration: 1.1), .fadeOut(duration: 0.5)])]),
                                    .removeFromParentNode()]))
        ParticleFactory.spawn(ParticleFactory.deliveryBurst(), in: scene, at: SIMD3(0, SeedDropGame.radius, 0),
                              up: SIMD3(0, 1, 0))
        delegate?.seedDrop(self, didTrigger: .planetRestored(bonus: bonus))
    }
}

private extension SeededRandom {
    mutating func chanceOf(_ probability: Float) -> Bool {
        float(in: 0...1) < probability
    }
}
