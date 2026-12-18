//
//  PlanetGame.swift
//  Timber Orbit Pro
//
//  All 3D game code sits behind this class, so a later move to RealityKit only
//  touches the game layer. Movement is pure vector maths on a sphere (no
//  physics engine): the truck keeps a position and a forward direction, turns
//  around its up axis, and slides along the surface each frame.
//

import SceneKit
import UIKit
import simd

protocol PlanetGameDelegate: AnyObject {
    func game(_ game: PlanetGame, didTrigger event: PlanetGame.Event)
    func gameDidReachGoal(_ game: PlanetGame)
}

final class PlanetGame {

    enum Event {
        case chopped(wood: Int, combo: Int, at: SIMD3<Float>, kind: TreeKind)
        case delivered(amount: Int, at: SIMD3<Float>)
        case planted(at: SIMD3<Float>)
        case cargoFull
        case noStumpNearby
        case bumped
    }

    struct Stats {
        var delivered = 0
        var cargo = 0
        var combo = 0
        var bestCombo = 0
        var comboCrystals = 0
        var chopped = 0
        var planted = 0
        var elapsed: Double = 0
        var eco: Double = 1
    }

    // MARK: Public state

    let level: Level
    let theme: PlanetTheme
    let scene = SCNScene()
    let cameraNode = SCNNode()
    weak var delegate: PlanetGameDelegate?

    /// −1 (left) … 1 (right)
    var steerInput: Float = 0
    /// −1 (reverse) … 1 (forward)
    var throttleInput: Float = 0

    private(set) var stats = Stats()
    let capacity: Int
    private(set) var isFinished = false
    private var introDone = false
    private var paused = false
    var isRunning: Bool { introDone && !paused && !isFinished }

    // MARK: World

    private final class TreeEntity {
        enum State { case standing, stump, sapling }
        let direction: SIMD3<Float>
        let yaw: Float
        let scale: Float
        var kind: TreeKind
        var node: SCNNode?
        var stump: SCNNode?
        var state: State = .standing
        var growRemaining: Float = 0

        init(spot: TreeSpot) {
            direction = spot.direction
            yaw = spot.yaw
            scale = spot.scale
            kind = spot.kind
        }
    }

    private struct RockEntity {
        let direction: SIMD3<Float>
        let radius: Float
    }

    static let regrowTime: Float = 10
    static let comboWindow: Double = 1.5
    private static let plantRange: Float = 6.5

    private let radius: Float
    private let layout: PlanetLayout
    private let sawLevel: Int
    private let worldNode = SCNNode()
    private var trees: [TreeEntity] = []
    private var rocks: [RockEntity] = []
    private let truck: TruckRig
    private let pad: NodeFactory.Pad
    private let sunNode = SCNNode()

    // MARK: Truck state

    private var position: SIMD3<Float>
    private var forward: SIMD3<Float>
    private var travel: SIMD3<Float>
    private var speed: Float = 0
    private var steer: Float = 0
    private let maxSpeed: Float
    private let sawReach: Float
    private let bladeOffset: Float
    private var lastChopTime: Double = -10
    private var lastBumpTime: Double = -10
    private var lastFullWarning: Double = -10

    // MARK: Camera state

    private enum CameraMode {
        case intro(t: Float)
        case chase
        case finish(t: Float)
        case pan(t: Float)
        case hold
    }

    private struct CameraRig {
        var position: SIMD3<Float>
        var target: SIMD3<Float>
        var up: SIMD3<Float>
    }

    private var cameraMode: CameraMode = .chase
    private var rig: CameraRig
    private var transitionStart: CameraRig
    private let introDuration: Float = 1.6
    private var panEnd: CameraRig?
    private var introCompletion: (() -> Void)?
    private var finishCompletion: (() -> Void)?

    // MARK: Init

    init(level: Level, upgrades: [UpgradeKind: Int], highQuality: Bool) {
        self.level = level
        theme = level.planet
        radius = level.radius
        layout = PlanetLayout.make(for: level)
        let saw = upgrades[.saw] ?? 0
        sawLevel = saw
        capacity = UpgradeStats.capacity(level: upgrades[.cargo] ?? 0)
        maxSpeed = 5.2 * UpgradeStats.speedMultiplier(level: upgrades[.engine] ?? 0) * level.planet.speedFactor
        sawReach = UpgradeStats.sawReach(level: saw)
        bladeOffset = TruckRig.bladeReachOffset(sawScale: UpgradeStats.sawScale(level: saw))
        truck = TruckRig(upgrades: upgrades)
        pad = NodeFactory.launchPad()

        let start = TruckStart.make(radius: level.radius)
        position = start.position
        forward = start.forward
        travel = start.forward

        let initial = CameraRig(position: start.position * level.radius * 3, target: .zero, up: start.forward)
        rig = initial
        transitionStart = initial

        buildScene(highQuality: highQuality)
        stats.eco = 1
    }

    private func buildScene(highQuality: Bool) {
        scene.background.contents = Theme.backgroundImage
        scene.rootNode.addChildNode(worldNode)

        // Planet
        worldNode.addChildNode(NodeFactory.planetNode(for: level))

        // Trees
        for spot in layout.trees {
            let entity = TreeEntity(spot: spot)
            let node = makeTreeNode(kind: spot.kind)
            NodeFactory.place(node, direction: spot.direction, radius: radius, yaw: spot.yaw, scale: spot.scale)
            worldNode.addChildNode(node)
            entity.node = node
            trees.append(entity)
        }

        // Rocks
        for spot in layout.rocks {
            let node = NodeFactory.rock(spot, theme: theme)
            NodeFactory.place(node, direction: spot.direction, radius: radius, yaw: spot.yaw, sink: 0.1)
            worldNode.addChildNode(node)
            rocks.append(RockEntity(direction: spot.direction, radius: spot.radius))
        }

        // Pad
        NodeFactory.place(pad.node, direction: layout.padDirection, radius: radius, yaw: 0, sink: 0)
        worldNode.addChildNode(pad.node)

        // Truck
        worldNode.addChildNode(truck.root)
        placeTruck()

        // Camera: chase camera, 60° field of view, HDR with bloom on capable phones.
        let camera = SCNCamera()
        camera.fieldOfView = 60
        camera.zNear = 0.3
        camera.zFar = 400
        if highQuality {
            camera.wantsHDR = true
            camera.wantsExposureAdaptation = false
            camera.bloomIntensity = 0.7
            camera.bloomThreshold = 0.8
            camera.bloomBlurRadius = 10
        }
        cameraNode.camera = camera
        scene.rootNode.addChildNode(cameraNode)

        // Weather
        switch theme {
        case .frost:
            let emitter = SCNNode()
            emitter.simdPosition = SIMD3(0, 7, -9)
            emitter.addParticleSystem(ParticleFactory.snow())
            cameraNode.addChildNode(emitter)
        case .ember:
            let emitter = SCNNode()
            emitter.simdPosition = SIMD3(0, -8, -10)
            emitter.addParticleSystem(ParticleFactory.embers())
            cameraNode.addChildNode(emitter)
        default:
            break
        }

        // Lighting: soft ambient plus a directional "sun" that follows the camera.
        let ambient = SCNNode()
        let ambientLight = SCNLight()
        ambientLight.type = .ambient
        ambientLight.color = theme.ambientColor
        ambientLight.intensity = 520
        ambient.light = ambientLight
        scene.rootNode.addChildNode(ambient)

        let sun = SCNLight()
        sun.type = .directional
        sun.color = UIColor(hex: 0xFFF3E0)
        sun.intensity = 950
        if highQuality {
            sun.castsShadow = true
            sun.shadowMode = .forward
            sun.shadowColor = UIColor(white: 0, alpha: 0.35)
            sun.shadowSampleCount = 8
            sun.shadowRadius = 3
            sun.shadowMapSize = CGSize(width: 2048, height: 2048)
            sun.orthographicScale = 13
            sun.zNear = 1
            sun.zFar = 60
        }
        sunNode.light = sun
        scene.rootNode.addChildNode(sunNode)

        rig = CameraRig(position: position * radius * 3.2, target: .zero, up: forward)
        applyCamera()
    }

    private func makeTreeNode(kind: TreeKind) -> SCNNode {
        let node = NodeFactory.tree(kind, theme: theme)
        if kind == .golden {
            let sparkle = SCNNode()
            sparkle.simdPosition = SIMD3(0, 1.3, 0)
            sparkle.addParticleSystem(ParticleFactory.sparkle())
            sparkle.name = "sparkle"
            node.addChildNode(sparkle)
        }
        return node
    }

    // MARK: Control

    /// Zoom-into-the-planet intro; driving starts when it ends.
    func playIntro(completion: @escaping () -> Void) {
        transitionStart = CameraRig(position: position * radius * 3.4 - forward * radius * 0.6,
                                    target: .zero, up: forward)
        rig = transitionStart
        cameraMode = .intro(t: 0)
        introCompletion = completion
        applyCamera()
    }

    func setPaused(_ value: Bool) {
        paused = value
        scene.isPaused = value
        if value {
            steerInput = 0
            throttleInput = 0
        }
    }

    /// Plant button: drops a sapling on the nearest stump.
    @discardableResult
    func plant() -> Bool {
        guard isRunning else { return false }
        let truckPoint = position * radius
        var best: TreeEntity?
        var bestDistance = PlanetGame.plantRange
        for tree in trees where tree.state == .stump {
            let d = simd_distance(truckPoint, tree.direction * radius)
            if d < bestDistance {
                bestDistance = d
                best = tree
            }
        }
        guard let tree = best else {
            delegate?.game(self, didTrigger: .noStumpNearby)
            return false
        }
        tree.stump?.runAction(.sequence([.scale(to: 0, duration: 0.2), .removeFromParentNode()]))
        tree.stump = nil
        let sapling = NodeFactory.tree(.normal, theme: theme)
        NodeFactory.place(sapling, direction: tree.direction, radius: radius, yaw: tree.yaw, scale: tree.scale * 0.15)
        worldNode.addChildNode(sapling)
        tree.node = sapling
        tree.kind = .normal
        tree.state = .sapling
        tree.growRemaining = PlanetGame.regrowTime
        stats.planted += 1
        stats.eco = ecoBalance()

        let point = tree.direction * (radius + 0.3)
        ParticleFactory.spawn(ParticleFactory.leafBurst(gravity: -tree.direction, color: theme.canopyColors[1]),
                              in: scene, at: point, up: tree.direction)
        delegate?.game(self, didTrigger: .planted(at: point))
        return true
    }

    /// Pulls the camera back to show the whole planet, then calls `completion`.
    func playFinishCamera(completion: @escaping () -> Void) {
        transitionStart = rig
        cameraMode = .finish(t: 0)
        finishCompletion = completion
    }

    /// Slides the camera sideways so the planet sits on the left of a screen
    /// with the given aspect ratio (width / height), making room for the results card.
    func panForResults(aspect: Float) {
        let viewDir = simd_normalize(rig.target - rig.position)
        var right = simd_cross(viewDir, rig.up)
        if simd_length(right) < 1e-4 { right = rig.up.anyPerpendicular }
        right = simd_normalize(right)
        let distance = simd_distance(rig.position, rig.target)
        let shift = 0.48 * distance * tan(Float.pi / 6) * aspect
        transitionStart = rig
        let offset: SIMD3<Float> = right * shift
        panEnd = CameraRig(position: rig.position + offset, target: rig.target + offset, up: rig.up)
        cameraMode = .pan(t: 0)
    }

    func summary(completed: Bool) -> RunSummary {
        RunSummary(level: level, completed: completed, time: stats.elapsed, wood: stats.delivered,
                   eco: stats.eco, chopped: stats.chopped, planted: stats.planted,
                   bestCombo: stats.bestCombo, comboCrystals: stats.comboCrystals)
    }

    // MARK: Frame update (called 60× a second from a CADisplayLink on the main thread)

    func update(dt rawDt: Double) {
        let dt = Float(clamp(rawDt, 0, 1.0 / 20))
        if isRunning {
            stats.elapsed += Double(dt)
            drive(dt)
            growSaplings(dt)
            checkChops()
            checkDelivery()
            if stats.combo > 0 && stats.elapsed - lastChopTime > PlanetGame.comboWindow {
                stats.combo = 0
            }
        }
        placeTruck()
        updateCamera(dt)
    }

    // MARK: Driving

    private func drive(_ dt: Float) {
        // Throttle
        let target = throttleInput >= 0 ? throttleInput * maxSpeed : throttleInput * maxSpeed * 0.55
        let rate: Float = abs(target) > abs(speed) ? 2.4 : 4.0
        speed += (target - speed) * min(1, dt * rate)

        // Steering (Frost: steering lags behind the stick)
        steer += (steerInput - steer) * min(1, dt * theme.steerResponse)
        let speedFactor = min(1, abs(speed) / max(maxSpeed, 0.1))
        let turnRate: Float = 2.3 * (0.45 + 0.55 * speedFactor)
        let direction: Float = speed < -0.3 ? -1 : 1
        let yaw = -steer * turnRate * direction * dt
        forward = rotate(forward, around: position, by: yaw)

        // Direction of travel follows the heading (slowly on ice = drift)
        let grip = min(1, dt * theme.grip)
        travel = simd_normalize(travel + (forward - travel) * grip)
        travel = simd_normalize(travel - position * simd_dot(travel, position))

        // Slide along the surface
        let distance = speed * dt
        if abs(distance) > 1e-5 {
            let axis = simd_normalize(simd_cross(position, travel))
            let q = simd_quatf(angle: distance / radius, axis: axis)
            let next = simd_normalize(q.act(position))
            if isBlocked(from: position, to: next) {
                speed *= -0.3
                if stats.elapsed - lastBumpTime > 0.5 {
                    lastBumpTime = stats.elapsed
                    delegate?.game(self, didTrigger: .bumped)
                }
            } else {
                position = next
                forward = q.act(forward)
                travel = q.act(travel)
                truck.roll(distance: distance)
            }
        }
        forward = simd_normalize(forward - position * simd_dot(forward, position))
    }

    /// Rocks block the truck by distance check (only when moving closer).
    private func isBlocked(from current: SIMD3<Float>, to next: SIMD3<Float>) -> Bool {
        let a = current * radius
        let b = next * radius
        for rock in rocks {
            let c = rock.direction * radius
            let limit = rock.radius + 0.8
            let dNext = simd_distance(b, c)
            if dNext < limit && dNext < simd_distance(a, c) { return true }
        }
        return false
    }

    private func placeTruck() {
        truck.root.simdTransform = surfaceTransform(position: position * radius, up: position, forward: forward)
    }

    // MARK: Chopping

    private func checkChops() {
        let saw = position * (radius + 0.55) + forward * bladeOffset
        for tree in trees where tree.state == .standing {
            let trunk = tree.direction * (radius + 0.6)
            if simd_distance(saw, trunk) < sawReach * max(1, tree.scale * 0.9) {
                chop(tree)
            }
        }
    }

    private func chop(_ tree: TreeEntity) {
        // A tree is only felled when all of its wood fits; nothing is ever lost.
        guard stats.cargo + tree.kind.wood <= capacity else {
            if stats.elapsed - lastFullWarning > 2.5 {
                lastFullWarning = stats.elapsed
                delegate?.game(self, didTrigger: .cargoFull)
            }
            return
        }
        let wood = tree.kind.wood
        let kind = tree.kind
        stats.cargo += wood
        stats.chopped += 1
        stats.combo = stats.elapsed - lastChopTime < PlanetGame.comboWindow ? stats.combo + 1 : 1
        lastChopTime = stats.elapsed
        stats.bestCombo = max(stats.bestCombo, stats.combo)
        if stats.combo >= 2 { stats.comboCrystals += stats.combo }
        truck.setCargo(stats.cargo)

        // Fell: the tree tips away from the truck, fades and is removed.
        if let node = tree.node {
            node.enumerateChildNodes { child, _ in child.removeAllParticleSystems() }
            var axis = simd_cross(tree.direction, forward)
            if simd_length(axis) < 1e-4 { axis = tree.direction.anyPerpendicular }
            let q = simd_quatf(angle: .pi / 2 * 0.92, axis: simd_normalize(axis))
            SCNTransaction.begin()
            SCNTransaction.animationDuration = 0.45
            SCNTransaction.animationTimingFunction = CAMediaTimingFunction(name: .easeIn)
            node.simdOrientation = q * node.simdOrientation
            SCNTransaction.commit()
            node.runAction(.sequence([.wait(duration: 0.5), .fadeOut(duration: 0.35), .removeFromParentNode()]))
        }
        tree.node = nil

        // Stump pops up.
        let holder = SCNNode()
        NodeFactory.place(holder, direction: tree.direction, radius: radius, yaw: tree.yaw, scale: tree.scale)
        let stump = NodeFactory.stump(theme: theme)
        stump.scale = SCNVector3(0.01, 0.01, 0.01)
        holder.addChildNode(stump)
        worldNode.addChildNode(holder)
        stump.runAction(.sequence([.wait(duration: 0.25), .scale(to: 1.25, duration: 0.12), .scale(to: 1, duration: 0.15)]))
        tree.stump = holder
        tree.state = .stump
        stats.eco = ecoBalance()

        let point = tree.direction * (radius + 0.6)
        ParticleFactory.spawn(ParticleFactory.woodChips(gravity: -tree.direction, golden: kind == .golden),
                              in: scene, at: point, up: tree.direction)
        delegate?.game(self, didTrigger: .chopped(wood: wood, combo: stats.combo, at: point + tree.direction * 1.4, kind: kind))
    }

    // MARK: Replanting

    private func growSaplings(_ dt: Float) {
        for tree in trees where tree.state == .sapling {
            tree.growRemaining -= dt
            let progress = clamp(1 - tree.growRemaining / PlanetGame.regrowTime, 0, 1)
            let eased = 1 - pow(1 - progress, 2)
            if let node = tree.node {
                NodeFactory.place(node, direction: tree.direction, radius: radius, yaw: tree.yaw,
                                  scale: tree.scale * (0.15 + 0.85 * eased))
            }
            if tree.growRemaining <= 0 {
                tree.state = .standing
                tree.node?.runAction(.sequence([.scale(by: 1.12, duration: 0.1), .scale(by: 1 / 1.12, duration: 0.15)]))
            }
        }
    }

    /// Standing trees + saplings vs the planet's start.
    private func ecoBalance() -> Double {
        let alive = trees.filter { $0.state != .stump }.count
        return Double(alive) / Double(max(1, trees.count))
    }

    // MARK: Delivery

    private func checkDelivery() {
        guard stats.cargo > 0 else { return }
        let padCenter = layout.padDirection * radius
        guard simd_distance(position * radius, padCenter) < PlanetLayout.padRadius else { return }
        let amount = stats.cargo
        stats.delivered += amount
        stats.cargo = 0
        truck.setCargo(0)
        launchRocket()
        pad.ring.runAction(.sequence([.scale(to: 1.35, duration: 0.15), .scale(to: 1, duration: 0.4)]))
        ParticleFactory.spawn(ParticleFactory.deliveryBurst(), in: scene, at: padCenter + layout.padDirection * 0.3,
                              up: layout.padDirection)
        delegate?.game(self, didTrigger: .delivered(amount: amount, at: padCenter + layout.padDirection * 2.2))
        if stats.delivered >= level.goal { finish() }
    }

    private func launchRocket() {
        let rocket = pad.rocket
        let flying = NodeFactory.rocketNode()
        flying.simdTransform = rocket.simdWorldTransform
        let smoke = SCNNode()
        smoke.addParticleSystem(ParticleFactory.rocketSmoke())
        flying.addChildNode(smoke)
        scene.rootNode.addChildNode(flying)
        rocket.isHidden = true

        let rise = SCNAction.move(by: SCNVector3(layout.padDirection * 16), duration: 1.8)
        rise.timingMode = .easeIn
        let spin = SCNAction.rotateBy(x: 0, y: CGFloat.pi * 2, z: 0, duration: 1.8)
        flying.runAction(.sequence([
            .group([rise, spin, .sequence([.wait(duration: 1.3), .fadeOut(duration: 0.5)])]),
            .removeFromParentNode()
        ]))
        rocket.runAction(.sequence([
            .wait(duration: 1.6),
            .run { node in
                node.isHidden = false
                node.scale = SCNVector3(0.01, 0.01, 0.01)
            },
            .scale(to: 1.1, duration: 0.2),
            .scale(to: 1, duration: 0.1)
        ]))
    }

    private func finish() {
        isFinished = true
        speed = 0
        steerInput = 0
        throttleInput = 0
        stats.combo = 0
        stats.eco = ecoBalance()
        delegate?.gameDidReachGoal(self)
    }

    // MARK: Camera

    private func chaseRig() -> CameraRig {
        let base = position * radius
        let height: SIMD3<Float> = position * Float(10.0)
        let back: SIMD3<Float> = forward * Float(4.5)
        let ahead: SIMD3<Float> = forward * Float(5.0)
        // Aiming a little below the surface tilts the view down, so the planet and
        // truck sit higher on screen (about two-thirds down instead of near the bottom).
        let below: SIMD3<Float> = position * Float(4.0)
        return CameraRig(position: base + height - back, target: base + ahead - below, up: position)
    }

    private func smooth(_ t: Float) -> Float {
        let x = clamp(t, 0, 1)
        return x * x * (3 - 2 * x)
    }

    private func lerp(_ a: SIMD3<Float>, _ b: SIMD3<Float>, _ t: Float) -> SIMD3<Float> {
        a + (b - a) * t
    }

    private func blend(_ a: CameraRig, _ b: CameraRig, _ t: Float) -> CameraRig {
        CameraRig(position: lerp(a.position, b.position, t),
                  target: lerp(a.target, b.target, t),
                  up: simd_normalize(lerp(a.up, b.up, t)))
    }

    private func updateCamera(_ dt: Float) {
        switch cameraMode {
        case .intro(let t0):
            let t = t0 + dt / introDuration
            rig = blend(transitionStart, chaseRig(), smooth(t))
            if t >= 1 {
                cameraMode = .chase
                introDone = true
                let completion = introCompletion
                introCompletion = nil
                completion?()
            } else {
                cameraMode = .intro(t: t)
            }
        case .chase:
            let goal = chaseRig()
            let k = 1 - exp(-dt * 6)
            rig.position = lerp(rig.position, goal.position, k)
            rig.target = lerp(rig.target, goal.target, min(1, k * 1.3))
            rig.up = simd_normalize(lerp(rig.up, goal.up, k))
        case .finish(let t0):
            let t = t0 + dt / 1.6
            let side = simd_cross(forward, position)
            let end = CameraRig(position: simd_normalize(position - forward * 0.3 + side * 0.25) * radius * 3.0,
                                target: .zero, up: forward)
            rig = blend(transitionStart, end, smooth(t))
            if t >= 1 {
                cameraMode = .hold
                let completion = finishCompletion
                finishCompletion = nil
                completion?()
            } else {
                cameraMode = .finish(t: t)
            }
        case .pan(let t0):
            let t = t0 + dt / 0.7
            if let end = panEnd { rig = blend(transitionStart, end, smooth(t)) }
            cameraMode = t >= 1 ? .hold : .pan(t: t)
        case .hold:
            break
        }
        applyCamera()
    }

    private func applyCamera() {
        cameraNode.simdPosition = rig.position
        cameraNode.simdLook(at: rig.target, up: rig.up, localFront: SCNNode.simdLocalFront)

        // Sun shines from above-left of the camera onto the truck.
        let viewDir = simd_normalize(rig.target - rig.position)
        var right = simd_cross(viewDir, rig.up)
        if simd_length(right) < 1e-4 { right = rig.up.anyPerpendicular }
        right = simd_normalize(right)
        let focus = isFinished ? SIMD3<Float>(0, 0, 0) : position * radius
        let along: SIMD3<Float> = viewDir * Float(0.55)
        let down: SIMD3<Float> = rig.up * Float(-0.75)
        let side: SIMD3<Float> = right * Float(0.45)
        let lightDir = simd_normalize(along + down + side)
        sunNode.simdPosition = focus - lightDir * 25
        sunNode.simdLook(at: focus, up: rig.up, localFront: SCNNode.simdLocalFront)
    }
}
