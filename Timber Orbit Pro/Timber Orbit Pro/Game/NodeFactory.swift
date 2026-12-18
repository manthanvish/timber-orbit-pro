//
//  NodeFactory.swift
//  Timber Orbit Pro
//
//  Every 3D model in the app, built in code from simple shapes (no asset files).
//  Templates are built once and cloned, so all trees share geometry.
//

import SceneKit
import simd

// MARK: - Matrix helpers

func translation(_ t: SIMD3<Float>) -> simd_float4x4 {
    var m = matrix_identity_float4x4
    m.columns.3 = SIMD4(t, 1)
    return m
}

func rotation(_ angle: Float, _ axis: SIMD3<Float>) -> simd_float4x4 {
    simd_float4x4(simd_quatf(angle: angle, axis: simd_normalize(axis)))
}

/// Cheap deterministic 0…1 hash of a direction (for per-face colour variation).
private func hash01(_ v: SIMD3<Float>) -> Float {
    let d = simd_dot(v, SIMD3<Float>(12.9898, 78.233, 37.719))
    let s = sin(d) * 43758.5453
    return s - floor(s)
}

// MARK: - Truck rig

/// The saw-truck: chassis, cab, wheels, a spinning saw blade and a log stack
/// that fills up as cargo grows. Front faces local −Z.
final class TruckRig {
    let root = SCNNode()
    private let bodyNode = SCNNode()
    private let bladePivot = SCNNode()
    private let blade = SCNNode()
    private(set) var wheels: [SCNNode] = []
    private let bedNode = SCNNode()
    private let logsNode = SCNNode()
    private let flamesNode = SCNNode()
    private var bedLength: Float = 1.1
    private var logCount = 0
    private static let logGeometry: SCNGeometry = {
        var mb = MeshBuilder()
        mb.transform = rotation(.pi / 2, SIMD3(0, 0, 1))
        mb.prism(sides: 6, radiusBottom: 0.105, radiusTop: 0.105, height: 0.9, y0: -0.45,
                 color: UIColor(hex: 0x9A6A3A).vec, capColor: UIColor(hex: 0xEBC79A).vec)
        return mb.geometry()
    }()

    init(upgrades: [UpgradeKind: Int]) {
        root.name = "truck"
        root.addChildNode(bodyNode)
        root.addChildNode(bedNode)
        root.addChildNode(logsNode)
        root.addChildNode(bladePivot)
        bladePivot.addChildNode(blade)
        root.addChildNode(flamesNode)
        buildBody()
        buildWheels()
        buildBlade()
        apply(upgrades: upgrades, animated: false)
        blade.runAction(.repeatForever(.rotateBy(x: 0, y: CGFloat.pi * 2, z: 0, duration: 0.35)), forKey: "spin")
    }

    private func buildBody() {
        var mb = MeshBuilder()
        let orange = UIColor(hex: 0xFF8A3D).vec
        let orangeTop = UIColor(hex: 0xFFB067).vec
        let cab = UIColor(hex: 0xFF6CAB).vec
        let glass = UIColor(hex: 0x2C3E73).vec
        let dark = UIColor(hex: 0x2B2840).vec
        // Chassis
        mb.box(center: SIMD3(0, 0.52, 0.05), size: SIMD3(1.1, 0.28, 2.1), color: orange, topColor: orangeTop)
        // Bumper
        mb.box(center: SIMD3(0, 0.42, -1.02), size: SIMD3(1.0, 0.14, 0.1), color: dark)
        // Cab
        mb.box(center: SIMD3(0, 0.98, -0.55), size: SIMD3(0.98, 0.64, 0.78), color: cab, topColor: cab.lightened(0.25))
        // Windows
        mb.box(center: SIMD3(0, 1.06, -0.945), size: SIMD3(0.82, 0.32, 0.02), color: glass)
        mb.box(center: SIMD3(0.495, 1.06, -0.55), size: SIMD3(0.02, 0.3, 0.6), color: glass)
        mb.box(center: SIMD3(-0.495, 1.06, -0.55), size: SIMD3(0.02, 0.3, 0.6), color: glass)
        // Roof light bar
        mb.box(center: SIMD3(0, 1.33, -0.55), size: SIMD3(0.5, 0.06, 0.14), color: UIColor(hex: 0x00F5A0).vec)
        // Headlights
        mb.box(center: SIMD3(0.36, 0.6, -1.01), size: SIMD3(0.18, 0.1, 0.04), color: UIColor(hex: 0xFFF4C2).vec)
        mb.box(center: SIMD3(-0.36, 0.6, -1.01), size: SIMD3(0.18, 0.1, 0.04), color: UIColor(hex: 0xFFF4C2).vec)
        // Saw arm: runs forward under the bumper, low over the ground.
        let boom = UIColor(hex: 0x6B6F80).vec
        mb.box(center: SIMD3(0, 0.42, -1.33), size: SIMD3(0.16, 0.1, 0.62), color: boom, topColor: boom.lightened(0.25))
        mb.box(center: SIMD3(0, 0.42, -1.0), size: SIMD3(0.36, 0.14, 0.12), color: boom, topColor: boom.lightened(0.25))
        // Exhaust pipe
        mb.transform = translation(SIMD3(0.36, 0.66, -0.08))
        mb.prism(sides: 6, radiusBottom: 0.06, radiusTop: 0.06, height: 0.7, color: UIColor(hex: 0x8D93A6).vec)
        bodyNode.geometry = mb.geometry()
    }

    private func buildWheels() {
        var mb = MeshBuilder()
        mb.transform = rotation(.pi / 2, SIMD3(0, 0, 1))
        mb.prism(sides: 7, radiusBottom: 0.32, radiusTop: 0.32, height: 0.26, y0: -0.13,
                 color: UIColor(hex: 0x2B2840).vec, capColor: UIColor(hex: 0xB9B4E8).vec)
        let geometry = mb.geometry()
        for (x, z) in [(Float(0.6), Float(-0.62)), (-0.6, -0.62), (0.6, 0.72), (-0.6, 0.72)] {
            let w = SCNNode(geometry: geometry)
            w.simdPosition = SIMD3(x, 0.32, z)
            root.addChildNode(w)
            wheels.append(w)
        }
    }

    /// Flat circular saw (spins around the vertical axis) under the tip of the low front arm.
    private func buildBlade() {
        var mb = MeshBuilder()
        let steel = UIColor(hex: 0xD6DCE5).vec
        mb.prism(sides: 14, radiusBottom: 0.4, radiusTop: 0.4, height: 0.05, y0: -0.025,
                 color: steel, capColor: steel.lightened(0.3))
        // Teeth
        for i in 0..<14 {
            let a = Float(i) / 14 * 2 * .pi
            let p0 = SIMD3<Float>(cos(a) * 0.4, -0.02, sin(a) * 0.4)
            let p1 = SIMD3<Float>(cos(a + 0.22) * 0.4, -0.02, sin(a + 0.22) * 0.4)
            let tip = SIMD3<Float>(cos(a + 0.05) * 0.52, 0, sin(a + 0.05) * 0.52)
            mb.triangle(p0, p1, tip, color: UIColor(hex: 0xFFE259).vec, outwardFrom: SIMD3(0, 1, 0))
            mb.triangle(p0, p1, tip, color: UIColor(hex: 0xFFA751).vec, outwardFrom: SIMD3(0, -1, 0))
        }
        // Hub and motor cap
        mb.prism(sides: 6, radiusBottom: 0.1, radiusTop: 0.1, height: 0.1, y0: -0.05, color: UIColor(hex: 0xFF6CAB).vec)
        mb.prism(sides: 6, radiusBottom: 0.13, radiusTop: 0.1, height: 0.12, y0: 0.04, color: UIColor(hex: 0x4A4580).vec)
        blade.geometry = mb.geometry()
        bladePivot.simdPosition = TruckRig.bladePosition(sawScale: 1)
    }

    private func buildBed(length: Float) {
        var mb = MeshBuilder()
        let wall = UIColor(hex: 0x7F5AF0).vec
        let floor = UIColor(hex: 0x4A4580).vec
        let start: Float = -0.12
        let zc = start + length / 2
        mb.box(center: SIMD3(0, 0.7, zc), size: SIMD3(1.06, 0.08, length), color: floor)
        mb.box(center: SIMD3(0.5, 0.86, zc), size: SIMD3(0.06, 0.26, length), color: wall, topColor: wall.lightened(0.3))
        mb.box(center: SIMD3(-0.5, 0.86, zc), size: SIMD3(0.06, 0.26, length), color: wall, topColor: wall.lightened(0.3))
        mb.box(center: SIMD3(0, 0.86, start + length), size: SIMD3(1.06, 0.26, 0.06), color: wall, topColor: wall.lightened(0.3))
        bedNode.geometry = mb.geometry()
        logsNode.simdPosition = SIMD3(0, 0.84, start + 0.14)
    }

    private func buildFlames(level: Int) {
        flamesNode.childNodes.forEach { $0.removeFromParentNode() }
        flamesNode.removeAllActions()
        guard level > 0 else { return }
        let size = 0.12 + 0.07 * Float(level)
        var outer = MeshBuilder()
        outer.cone(sides: 6, radius: size * 0.7, height: size * 2.6, color: SIMD3(1, 1, 1))
        let outerNode = outer.node(material: Materials.glow(UIColor(hex: 0xFF9A44)))
        var inner = MeshBuilder()
        inner.cone(sides: 6, radius: size * 0.4, height: size * 1.8, color: SIMD3(1, 1, 1))
        let innerNode = inner.node(material: Materials.glow(UIColor(hex: 0xFFE259)))
        flamesNode.addChildNode(outerNode)
        flamesNode.addChildNode(innerNode)
        flamesNode.simdPosition = SIMD3(0.36, 1.36, -0.08)
        let flicker = SCNAction.sequence([
            .scale(to: 1.15, duration: 0.07),
            .scale(to: 0.85, duration: 0.09),
            .scale(to: 1.0, duration: 0.06)
        ])
        flamesNode.runAction(.repeatForever(flicker))
    }

    /// Each upgrade changes the 3D truck right away.
    func apply(upgrades: [UpgradeKind: Int], animated: Bool) {
        let saw = upgrades[.saw] ?? 0
        let engine = upgrades[.engine] ?? 0
        let cargo = upgrades[.cargo] ?? 0
        let sawScale = CGFloat(UpgradeStats.sawScale(level: saw))
        bedLength = 1.1 + 0.2 * Float(cargo)
        buildBed(length: bedLength)
        buildFlames(level: engine)
        let move = SCNVector3(TruckRig.bladePosition(sawScale: Float(sawScale)))
        if animated {
            bladePivot.runAction(.group([.scale(to: sawScale, duration: 0.35), .move(to: move, duration: 0.35)]))
            root.runAction(.sequence([.scale(to: 1.12, duration: 0.12), .scale(to: 1.0, duration: 0.25)]))
        } else {
            bladePivot.scale = SCNVector3(sawScale, sawScale, sawScale)
            bladePivot.position = move
        }
        layoutLogs()
    }

    /// Logs stack visibly on the bed.
    func setCargo(_ count: Int) {
        guard count != logCount else { return }
        let previous = logCount
        logCount = count
        if count < previous {
            logsNode.childNodes.suffix(previous - count).forEach { node in
                node.runAction(.sequence([.scale(to: 0, duration: 0.15), .removeFromParentNode()]), forKey: "remove")
            }
        } else {
            for _ in previous..<count {
                let log = SCNNode(geometry: TruckRig.logGeometry)
                logsNode.addChildNode(log)
                log.scale = SCNVector3(0.01, 0.01, 0.01)
                log.runAction(.sequence([.scale(to: 1.25, duration: 0.12), .scale(to: 1, duration: 0.12)]))
            }
        }
        layoutLogs()
    }

    private func layoutLogs() {
        let spacing: Float = 0.22
        let rows = max(1, Int((bedLength - 0.1) / spacing))
        let living = logsNode.childNodes.filter { $0.action(forKey: "remove") == nil }
        for (i, log) in living.prefix(logCount).enumerated() {
            let layer = i / rows
            let row = i % rows
            let shift: Float = layer % 2 == 1 ? spacing / 2 : 0
            log.simdPosition = SIMD3(0, Float(layer) * 0.19, Float(row) * spacing + shift)
        }
    }

    /// Blade centre in truck space: low at the front, just above the ground and
    /// under the bumper line. Bigger blades sit further forward so they clear the
    /// bumper and front wheels.
    static func bladePosition(sawScale: Float) -> SIMD3<Float> {
        SIMD3(0, 0.33, -1.66 - 0.5 * (sawScale - 1))
    }

    /// How far ahead of the truck's centre the blade reaches (used for chopping).
    static func bladeReachOffset(sawScale: Float) -> Float {
        -bladePosition(sawScale: sawScale).z
    }

    /// Wheels roll with distance travelled.
    func roll(distance: Float) {
        let angle = distance / 0.32
        for w in wheels {
            w.simdLocalRotate(by: simd_quatf(angle: -angle, axis: SIMD3(1, 0, 0)))
        }
    }
}

// MARK: - Factory

enum NodeFactory {
    private static var planetCache: [String: SCNGeometry] = [:]
    private static var treeCache: [String: SCNNode] = [:]

    // MARK: Planet

    /// Low-poly sphere with grass, sand or ice tufts merged into one draw call.
    static func planetNode(for level: Level) -> SCNNode {
        if let geometry = planetCache[level.id] {
            return SCNNode(geometry: geometry)
        }
        let theme = level.planet
        let r = level.radius
        let ground = theme.groundColors.map { $0.vec }
        var mb = MeshBuilder()
        mb.icosphere(radius: r, subdivisions: 3, jitter: 0.004, seed: level.seed) { dir in
            let h = hash01(dir)
            let base = ground[Int(h * Float(ground.count)) % ground.count]
            // A darker clearing ring around the launch pad.
            let pole = simd_dot(dir, SIMD3(0, 1, 0))
            let shade: Float = pole > 0.985 ? 0.86 : 1
            return base * (0.95 + 0.1 * hash01(dir * 3.1)) * shade
        }

        var rng = SeededRandom(seed: level.seed ^ 0x5EED)
        let tufts = Int(150 * (r / 9) * (r / 9))
        let tuftColors = theme.tuftColors.map { $0.vec }
        for _ in 0..<tufts {
            let dir = rng.unitVector()
            if simd_dot(dir, SIMD3(0, 1, 0)) > cos(2.4 / r) { continue }
            let forward = rotate(dir.anyPerpendicular, around: dir, by: rng.float(in: 0...(2 * .pi)))
            mb.transform = surfaceTransform(position: dir * (r - 0.02), up: dir, forward: forward)
            let color = tuftColors[rng.int(in: 0...(tuftColors.count - 1))]
            switch theme {
            case .sprout:
                for k in 0..<3 {
                    let off = SIMD3<Float>(Float(k - 1) * 0.09, 0, rng.float(in: -0.06...0.06))
                    mb.cone(sides: 3, radius: 0.07, height: rng.float(in: 0.22...0.4), color: color, offset: off)
                }
            case .dune:
                mb.cone(sides: 5, radius: rng.float(in: 0.3...0.55), height: rng.float(in: 0.08...0.16), color: color)
            case .frost:
                mb.cone(sides: 4, radius: 0.1, height: rng.float(in: 0.3...0.55), color: color)
                mb.cone(sides: 3, radius: 0.07, height: rng.float(in: 0.2...0.3), color: color.lightened(0.3),
                        offset: SIMD3(0.12, 0, 0.05))
            case .ember:
                mb.cone(sides: 4, radius: 0.09, height: rng.float(in: 0.25...0.45), color: color)
            }
        }
        let geometry = mb.geometry()
        planetCache[level.id] = geometry
        return SCNNode(geometry: geometry)
    }

    // MARK: Trees

    /// A clone of the tree template for this planet and kind. Base at y = 0.
    static func tree(_ kind: TreeKind, theme: PlanetTheme) -> SCNNode {
        let key = "\(theme.rawValue)-\(kind.rawValue)"
        if let template = treeCache[key] { return template.clone() }
        let template = buildTree(kind, theme: theme)
        treeCache[key] = template
        return template.clone()
    }

    private static func buildTree(_ kind: TreeKind, theme: PlanetTheme) -> SCNNode {
        let root = SCNNode()
        let trunkColor = theme.trunkColor.vec
        let canopy = theme.canopyColors.map { $0.vec }
        var trunk = MeshBuilder()
        var crown = MeshBuilder()
        let golden = kind == .golden
        // Golden canopies use near-white vertex colours under a glowing gold material.
        func crownColor(_ dir: SIMD3<Float>) -> SIMD3<Float> {
            if golden { return SIMD3(1, 1, 1) * (0.85 + 0.15 * hash01(dir)) }
            return canopy[Int(hash01(dir) * Float(canopy.count)) % canopy.count]
        }
        let big = kind == .big

        switch theme {
        case .sprout:
            let h: Float = big ? 1.0 : 0.8
            trunk.prism(sides: 6, radiusBottom: 0.17, radiusTop: 0.12, height: h, color: trunkColor)
            crown.icosphere(center: SIMD3(0, h + 0.45, 0), radius: big ? 0.78 : 0.66, subdivisions: 1,
                            jitter: 0.08, seed: 11, color: crownColor)
            if big {
                crown.icosphere(center: SIMD3(0.38, h + 1.0, 0.1), radius: 0.5, subdivisions: 1,
                                jitter: 0.08, seed: 12, color: crownColor)
            }
        case .dune:
            if big && !golden {
                // Palm: leaning trunk segments and drooping leaves.
                var top = SIMD3<Float>(0, 0, 0)
                for i in 0..<4 {
                    trunk.transform = translation(top)
                    trunk.prism(sides: 6, radiusBottom: 0.14 - Float(i) * 0.012, radiusTop: 0.12 - Float(i) * 0.012,
                                height: 0.5, color: i % 2 == 0 ? trunkColor : trunkColor.darkened(0.15))
                    top += SIMD3(0.07, 0.48, 0)
                }
                for i in 0..<6 {
                    let a = Float(i) / 6 * 2 * .pi
                    crown.transform = translation(top) * rotation(a, SIMD3(0, 1, 0)) * rotation(-0.45, SIMD3(0, 0, 1))
                    crown.box(center: SIMD3(0.45, 0, 0), size: SIMD3(0.9, 0.05, 0.26),
                              color: canopy[i % canopy.count], topColor: canopy[(i + 1) % canopy.count].lightened(0.1))
                }
                crown.transform = matrix_identity_float4x4
                crown.icosphere(center: top + SIMD3(0, -0.08, 0), radius: 0.13, subdivisions: 0,
                                color: { _ in UIColor(hex: 0x7A4E2A).vec })
            } else {
                // Cactus (golden cacti glow too).
                let green = golden ? SIMD3<Float>(1, 1, 1) : canopy[0]
                crown.prism(sides: 6, radiusBottom: 0.22, radiusTop: 0.2, height: 1.35, color: green,
                            capColor: green.lightened(0.2))
                crown.box(center: SIMD3(0.3, 0.72, 0), size: SIMD3(0.3, 0.16, 0.16), color: green)
                crown.prism(sides: 6, radiusBottom: 0.1, radiusTop: 0.09, height: 0.45, y0: 0.66, color: green,
                            offset: SIMD3(0.44, 0, 0))
                crown.box(center: SIMD3(-0.28, 0.5, 0), size: SIMD3(0.26, 0.14, 0.14), color: green)
                crown.prism(sides: 6, radiusBottom: 0.09, radiusTop: 0.08, height: 0.35, y0: 0.45, color: green,
                            offset: SIMD3(-0.4, 0, 0))
                crown.cone(sides: 6, radius: 0.2, height: 0.12, y0: 1.35, color: green.lightened(0.25))
            }
        case .frost:
            trunk.prism(sides: 6, radiusBottom: 0.13, radiusTop: 0.1, height: 0.5, color: trunkColor)
            let tiers: [(Float, Float, Float)] = big
                ? [(0.4, 0.85, 0.95), (0.95, 0.68, 0.85), (1.45, 0.5, 0.75), (1.9, 0.32, 0.65)]
                : [(0.4, 0.72, 0.85), (0.9, 0.55, 0.75), (1.35, 0.36, 0.65)]
            let snow = SIMD3<Float>(0.97, 0.99, 1.0)
            for (i, tier) in tiers.enumerated() {
                let body = crownColor(SIMD3(Float(i), 1, 0))
                crown.prism(sides: 7, radiusBottom: tier.1, radiusTop: tier.1 * 0.35, height: tier.2 * 0.62,
                            y0: tier.0, color: body)
                crown.cone(sides: 7, radius: tier.1 * 0.37, height: tier.2 * 0.38, y0: tier.0 + tier.2 * 0.62,
                           color: golden ? body : snow)
            }
        case .ember:
            if big && !golden {
                // Crystal tree: glowing shards (2 wood).
                trunk.prism(sides: 5, radiusBottom: 0.3, radiusTop: 0.22, height: 0.18, color: trunkColor)
                let shards: [(SIMD3<Float>, Float, Float)] = [
                    (SIMD3(0, 0, 0), 0.0, 1.6), (SIMD3(0.22, 0, 0.05), 0.35, 1.1),
                    (SIMD3(-0.2, 0, 0.1), -0.4, 1.0), (SIMD3(0.02, 0, -0.22), 0.3, 0.85)
                ]
                for (offset, lean, height) in shards {
                    crown.transform = translation(offset + SIMD3(0, 0.1, 0)) * rotation(lean, SIMD3(0.3, 0, 1))
                    crown.prism(sides: 6, radiusBottom: 0.13, radiusTop: 0.13, height: height * 0.75,
                                color: SIMD3(1, 0.85, 0.95))
                    crown.cone(sides: 6, radius: 0.13, height: height * 0.3, y0: height * 0.75, color: SIMD3(1, 1, 1))
                }
            } else {
                trunk.prism(sides: 5, radiusBottom: 0.15, radiusTop: 0.09, height: 0.95, color: trunkColor, twist: 0.4)
                crown.icosphere(center: SIMD3(0, 1.3, 0), radius: 0.68, subdivisions: 0,
                                scale: SIMD3(1, 1.15, 1), jitter: 0.12, seed: 21, color: crownColor)
            }
        }

        let crystal = theme == .ember && big && !golden
        if golden || crystal {
            if !trunk.isEmpty { root.addChildNode(trunk.node()) }
            let material: SCNMaterial
            if golden {
                material = Materials.lambert(UIColor(hex: 0xFFC94F), emission: UIColor(hex: 0xFFA751), emissionIntensity: 0.55)
            } else {
                material = Materials.lambert(theme.crystalColor, emission: theme.crystalColor, emissionIntensity: 0.7)
            }
            let crownNode = crown.node(material: material)
            crownNode.name = "crown"
            root.addChildNode(crownNode)
        } else {
            // Merge trunk + crown into one geometry.
            var merged = MeshBuilder()
            merged.append(trunk)
            merged.append(crown)
            root.addChildNode(merged.node())
        }
        return root
    }

    static func stump(theme: PlanetTheme) -> SCNNode {
        let key = "stump-\(theme.rawValue)"
        if let template = treeCache[key] { return template.clone() }
        var mb = MeshBuilder()
        mb.prism(sides: 7, radiusBottom: 0.22, radiusTop: 0.19, height: 0.22,
                 color: theme.trunkColor.vec, capColor: theme.stumpColor.vec)
        let node = mb.node()
        treeCache[key] = node
        return node.clone()
    }

    // MARK: Rocks

    static func rock(_ spot: RockSpot, theme: PlanetTheme) -> SCNNode {
        var mb = MeshBuilder()
        let base = theme.rockColor.vec
        mb.icosphere(center: SIMD3(0, spot.radius * 0.25, 0), radius: spot.radius, subdivisions: 1,
                     scale: SIMD3(1, 0.72, 0.9), jitter: 0.16, seed: spot.seed) { dir in
            base * (0.82 + 0.3 * hash01(dir)) * (dir.y > 0.5 ? 1.1 : 1)
        }
        return mb.node()
    }

    // MARK: Launch pad and rocket

    struct Pad {
        let node: SCNNode
        let ring: SCNNode
        let rocket: SCNNode
    }

    static func launchPad() -> Pad {
        let root = SCNNode()
        var mb = MeshBuilder()
        mb.prism(sides: 10, radiusBottom: 1.75, radiusTop: 1.6, height: 0.2, y0: -0.05,
                 color: UIColor(hex: 0x2D2A4A).vec, capColor: UIColor(hex: 0x3D3866).vec)
        mb.prism(sides: 10, radiusBottom: 1.12, radiusTop: 1.12, height: 0.17, y0: 0, color: UIColor(hex: 0xFFC94F).vec)
        mb.prism(sides: 10, radiusBottom: 0.95, radiusTop: 0.95, height: 0.18, y0: 0, color: UIColor(hex: 0x24243E).vec,
                 capColor: UIColor(hex: 0x302B63).vec)
        // Rocket stand beside the pad
        mb.transform = translation(SIMD3(2.25, 0, 0))
        mb.prism(sides: 6, radiusBottom: 0.45, radiusTop: 0.4, height: 0.16, y0: -0.05, color: UIColor(hex: 0x3D3866).vec)
        root.addChildNode(mb.node())

        let torus = SCNTorus(ringRadius: 1.4, pipeRadius: 0.05)
        torus.ringSegmentCount = 40
        torus.pipeSegmentCount = 8
        torus.firstMaterial = Materials.glow(UIColor(hex: 0x00F5A0))
        let ring = SCNNode(geometry: torus)
        ring.simdPosition = SIMD3(0, 0.2, 0)
        root.addChildNode(ring)
        ring.runAction(.repeatForever(.sequence([.fadeOpacity(to: 0.45, duration: 0.9), .fadeOpacity(to: 1, duration: 0.9)])))

        let rocket = rocketNode()
        rocket.simdPosition = SIMD3(2.25, 0.1, 0)
        root.addChildNode(rocket)
        return Pad(node: root, ring: ring, rocket: rocket)
    }

    static func rocketNode() -> SCNNode {
        var mb = MeshBuilder()
        let white = UIColor(hex: 0xF4F2FF).vec
        let pink = UIColor(hex: 0xFF6CAB).vec
        mb.prism(sides: 8, radiusBottom: 0.2, radiusTop: 0.22, height: 0.75, y0: 0.12, color: white)
        mb.cone(sides: 8, radius: 0.22, height: 0.38, y0: 0.87, color: pink)
        mb.box(center: SIMD3(0, 0.62, -0.2), size: SIMD3(0.14, 0.14, 0.04), color: UIColor(hex: 0x2CB1FF).vec)
        for i in 0..<3 {
            mb.transform = rotation(Float(i) / 3 * 2 * .pi, SIMD3(0, 1, 0))
            mb.box(center: SIMD3(0.24, 0.24, 0), size: SIMD3(0.16, 0.3, 0.04), color: pink)
        }
        mb.transform = matrix_identity_float4x4
        mb.prism(sides: 8, radiusBottom: 0.14, radiusTop: 0.18, height: 0.12, y0: 0, color: UIColor(hex: 0x6B6F80).vec)
        return mb.node()
    }

    // MARK: Placement

    /// Stands `node` on the planet surface at `direction`.
    static func place(_ node: SCNNode, direction: SIMD3<Float>, radius: Float, yaw: Float, scale: Float = 1, sink: Float = 0.05) {
        let forward = rotate(direction.anyPerpendicular, around: direction, by: yaw)
        node.simdTransform = surfaceTransform(position: direction * (radius - sink), up: direction,
                                              forward: forward, scale: scale)
    }

    // MARK: Menu diorama

    /// A complete static planet (trees, rocks and launch pad)
    /// for the live 3D views in the menus.
    static func diorama(for level: Level) -> SCNNode {
        let root = SCNNode()
        let layout = PlanetLayout.make(for: level)
        let r = level.radius
        root.addChildNode(planetNode(for: level))
        for spot in layout.trees {
            let t = tree(spot.kind, theme: level.planet)
            place(t, direction: spot.direction, radius: r, yaw: spot.yaw, scale: spot.scale)
            root.addChildNode(t)
        }
        for spot in layout.rocks {
            let rockNode = rock(spot, theme: level.planet)
            place(rockNode, direction: spot.direction, radius: r, yaw: spot.yaw, sink: 0.1)
            root.addChildNode(rockNode)
        }
        let pad = launchPad()
        place(pad.node, direction: layout.padDirection, radius: r, yaw: 0, sink: 0)
        root.addChildNode(pad.node)
        return root
    }
}

/// Where the truck starts: just beside the pad, facing away from it.
struct TruckStart {
    let position: SIMD3<Float>
    let forward: SIMD3<Float>

    static func make(radius: Float) -> TruckStart {
        let pole = SIMD3<Float>(0, 1, 0)
        let away = SIMD3<Float>(0, 0, 1)
        let angle = 2.6 / radius
        let position = simd_normalize(rotate(pole, around: SIMD3(1, 0, 0), by: angle))
        var forward = away - position * simd_dot(away, position)
        forward = simd_normalize(forward)
        return TruckStart(position: position, forward: forward)
    }
}
