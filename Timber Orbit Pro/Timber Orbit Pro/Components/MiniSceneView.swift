//
//  MiniSceneView.swift
//  Timber Orbit Pro
//
//  Small SCNView that reuses NodeFactory models for the 3D menus (spinning
//  planets, the Garage truck). Paused when off-screen, and only one menu 3D
//  view animates at a time to save battery.
//

import SceneKit
import UIKit

final class MiniSceneView: SCNView {
    enum Content: Equatable {
        case planet(Level)
        case truck
    }

    private static weak var current: MiniSceneView?

    private(set) var content: Content?
    /// The node that auto-spins.
    private let spinNode = SCNNode()
    /// The node the user drags (Garage turntable).
    private let dragNode = SCNNode()
    private var truckRig: TruckRig?
    private var wantsActive = false
    /// Seconds per full turn of a menu planet.
    private let spinDuration: TimeInterval = 24

    init() {
        super.init(frame: .zero, options: nil)
        backgroundColor = .clear
        isOpaque = false
        antialiasingMode = GameStore.shared.profile.settings.highGraphics ? .multisampling4X : .multisampling2X
        preferredFramesPerSecond = 60
        rendersContinuously = false
        isPlaying = false
        isUserInteractionEnabled = false
        let scene = SCNScene()
        scene.rootNode.addChildNode(dragNode)
        dragNode.addChildNode(spinNode)
        self.scene = scene
        scene.isPaused = true
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    // MARK: Content

    func show(_ content: Content, force: Bool = false) {
        guard force || content != self.content else { return }
        self.content = content
        guard let scene = scene else { return }
        spinNode.childNodes.forEach { $0.removeFromParentNode() }
        scene.rootNode.childNodes.filter { $0 !== dragNode }.forEach { $0.removeFromParentNode() }
        spinNode.removeAllActions()
        dragNode.eulerAngles = SCNVector3Zero
        truckRig = nil

        let camera = SCNCamera()
        let cameraNode = SCNNode()
        cameraNode.camera = camera

        switch content {
        case let .planet(level):
            let diorama = NodeFactory.diorama(for: level)
            spinNode.addChildNode(diorama)
            let r = level.radius
            camera.fieldOfView = 34
            camera.zFar = 300
            let distance = (r + 2.2) * 3.5
            cameraNode.simdPosition = SIMD3(0, distance * 0.45, distance * 0.9)
            cameraNode.simdLook(at: SIMD3(0, r * 0.08, 0))
            // Tilt so the launch pad faces the viewer a little.
            dragNode.eulerAngles = SCNVector3(0.32, 0, 0)
            spinNode.runAction(.repeatForever(.rotateBy(x: 0, y: CGFloat.pi * 2, z: 0, duration: spinDuration)))
        case .truck:
            let rig = TruckRig(upgrades: GameStore.shared.profile.upgradeLevels)
            truckRig = rig
            spinNode.addChildNode(rig.root)
            // Turntable disc
            var mb = MeshBuilder()
            mb.prism(sides: 24, radiusBottom: 2.0, radiusTop: 1.9, height: 0.16, y0: -0.16,
                     color: UIColor(hex: 0x302B63).vec, capColor: UIColor(hex: 0x4A4580).vec)
            let disc = mb.node()
            spinNode.addChildNode(disc)
            let ring = SCNNode(geometry: SCNTorus(ringRadius: 1.95, pipeRadius: 0.035))
            ring.geometry?.firstMaterial = Materials.glow(UIColor(hex: 0x7F5AF0))
            ring.simdPosition = SIMD3(0, -0.02, 0)
            spinNode.addChildNode(ring)
            camera.fieldOfView = 36
            cameraNode.simdPosition = SIMD3(3.6, 3.0, 4.6)
            cameraNode.simdLook(at: SIMD3(0, 0.55, 0))
            spinNode.runAction(.repeatForever(.rotateBy(x: 0, y: CGFloat.pi * 2, z: 0, duration: 14)))
        }
        scene.rootNode.addChildNode(cameraNode)
        pointOfView = cameraNode

        let ambient = SCNNode()
        ambient.light = SCNLight()
        ambient.light?.type = .ambient
        ambient.light?.color = UIColor(hex: 0x9C95D8)
        ambient.light?.intensity = 550
        scene.rootNode.addChildNode(ambient)

        let sun = SCNNode()
        sun.light = SCNLight()
        sun.light?.type = .directional
        sun.light?.intensity = 950
        sun.light?.color = UIColor(hex: 0xFFF3E0)
        sun.simdPosition = SIMD3(-10, 14, 12)
        sun.simdLook(at: .zero)
        scene.rootNode.addChildNode(sun)

        applyPlayState()
        setNeedsDisplay()
    }

    /// Rebuilds the truck with the latest upgrades (Garage), with a little bounce.
    func refreshTruck(animated: Bool) {
        truckRig?.apply(upgrades: GameStore.shared.profile.upgradeLevels, animated: animated)
        if !(scene?.isPaused ?? true) { return }
        setNeedsDisplay()
    }

    /// Drag-to-spin for the Garage turntable.
    func rotateBy(dx: CGFloat) {
        dragNode.eulerAngles.y += Float(dx) * 0.012
        if scene?.isPaused ?? true { setNeedsDisplay() }
    }

    // MARK: Play state

    /// Makes this view the one animating menu 3D view (pausing any other).
    func setActive(_ active: Bool) {
        if active {
            if let other = MiniSceneView.current, other !== self {
                other.wantsActive = false
                other.applyPlayState()
            }
            MiniSceneView.current = self
        } else if MiniSceneView.current === self {
            MiniSceneView.current = nil
        }
        wantsActive = active
        applyPlayState()
    }

    private func applyPlayState() {
        let run = wantsActive && window != nil
        scene?.isPaused = !run
        isPlaying = run
        rendersContinuously = run
        if !run { setNeedsDisplay() }
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        applyPlayState()
    }
}
