//
//  ParticleFactory.swift
//  Timber Orbit Pro
//
//  Wood chips, leaf bursts, golden sparkles, rocket smoke, snow and embers.
//

import SceneKit
import simd

enum ParticleFactory {

    // MARK: Particle images

    static let softDot: UIImage = {
        let size = CGSize(width: 32, height: 32)
        return UIGraphicsImageRenderer(size: size).image { ctx in
            let colors = [UIColor.white.cgColor, UIColor(white: 1, alpha: 0).cgColor] as CFArray
            if let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 1]) {
                ctx.cgContext.drawRadialGradient(g, startCenter: CGPoint(x: 16, y: 16), startRadius: 0,
                                                 endCenter: CGPoint(x: 16, y: 16), endRadius: 16, options: [])
            }
        }
    }()

    static let chip: UIImage = {
        let size = CGSize(width: 16, height: 16)
        return UIGraphicsImageRenderer(size: size).image { ctx in
            ctx.cgContext.setFillColor(UIColor.white.cgColor)
            ctx.cgContext.fill(CGRect(x: 3, y: 5, width: 10, height: 6))
        }
    }()

    static let leaf: UIImage = {
        let size = CGSize(width: 16, height: 16)
        return UIGraphicsImageRenderer(size: size).image { ctx in
            ctx.cgContext.setFillColor(UIColor.white.cgColor)
            ctx.cgContext.fillEllipse(in: CGRect(x: 2, y: 5, width: 12, height: 6))
        }
    }()

    static let sparkleStar: UIImage = {
        let size = CGSize(width: 32, height: 32)
        return UIGraphicsImageRenderer(size: size).image { ctx in
            let cg = ctx.cgContext
            let path = UIBezierPath()
            let c = CGPoint(x: 16, y: 16)
            for i in 0..<8 {
                let a = CGFloat(i) / 8 * 2 * .pi - .pi / 2
                let r: CGFloat = i % 2 == 0 ? 15 : 3.5
                let p = CGPoint(x: c.x + cos(a) * r, y: c.y + sin(a) * r)
                if i == 0 { path.move(to: p) } else { path.addLine(to: p) }
            }
            path.close()
            cg.setFillColor(UIColor.white.cgColor)
            cg.addPath(path.cgPath)
            cg.fillPath()
        }
    }()

    // MARK: Bursts (attach to a short-lived node oriented with +Y = surface up)

    /// Wood chips on chop. `gravity` is the world-space pull toward the planet centre.
    static func woodChips(gravity: SIMD3<Float>, golden: Bool) -> SCNParticleSystem {
        let p = SCNParticleSystem()
        p.particleImage = chip
        p.birthRate = 260
        p.emissionDuration = 0.12
        p.loops = false
        p.particleLifeSpan = 0.9
        p.particleLifeSpanVariation = 0.3
        p.particleVelocity = 3.2
        p.particleVelocityVariation = 1.2
        p.spreadingAngle = 60
        p.emittingDirection = SCNVector3(0, 1, 0)
        p.particleSize = 0.12
        p.particleSizeVariation = 0.05
        p.particleAngularVelocity = 360
        p.particleAngularVelocityVariation = 360
        p.particleColor = golden ? UIColor(hex: 0xFFD25A) : UIColor(hex: 0xC98B4F)
        p.particleColorVariation = SCNVector4(0.02, 0.1, 0.15, 0)
        p.acceleration = SCNVector3(gravity * 9)
        p.blendMode = .alpha
        p.isLightingEnabled = false
        let fade = CAKeyframeAnimation()
        fade.values = [1, 1, 0]
        fade.keyTimes = [0, 0.7, 1]
        p.propertyControllers = [.opacity: SCNParticlePropertyController(animation: fade)]
        return p
    }

    /// Leaf burst when a sapling is planted.
    static func leafBurst(gravity: SIMD3<Float>, color: UIColor) -> SCNParticleSystem {
        let p = SCNParticleSystem()
        p.particleImage = leaf
        p.birthRate = 160
        p.emissionDuration = 0.15
        p.loops = false
        p.particleLifeSpan = 1.1
        p.particleVelocity = 3
        p.particleVelocityVariation = 1.2
        p.spreadingAngle = 80
        p.emittingDirection = SCNVector3(0, 1, 0)
        p.particleSize = 0.16
        p.particleSizeVariation = 0.06
        p.particleAngularVelocity = 200
        p.particleAngularVelocityVariation = 300
        p.particleColor = color
        p.particleColorVariation = SCNVector4(0.05, 0.1, 0.2, 0)
        p.acceleration = SCNVector3(gravity * 3)
        p.dampingFactor = 1.5
        let fade = CAKeyframeAnimation()
        fade.values = [1, 1, 0]
        fade.keyTimes = [0, 0.6, 1]
        p.propertyControllers = [.opacity: SCNParticlePropertyController(animation: fade)]
        return p
    }

    /// Glow pulse on the pad when cargo is delivered.
    static func deliveryBurst() -> SCNParticleSystem {
        let p = SCNParticleSystem()
        p.particleImage = softDot
        p.birthRate = 400
        p.emissionDuration = 0.1
        p.loops = false
        p.particleLifeSpan = 0.8
        p.particleVelocity = 5
        p.particleVelocityVariation = 2
        p.spreadingAngle = 30
        p.emittingDirection = SCNVector3(0, 1, 0)
        p.particleSize = 0.18
        p.particleColor = UIColor(hex: 0x00F5A0)
        p.particleColorVariation = SCNVector4(0.1, 0, 0, 0)
        p.blendMode = .additive
        p.dampingFactor = 2
        let fade = CAKeyframeAnimation()
        fade.values = [1, 0]
        p.propertyControllers = [.opacity: SCNParticlePropertyController(animation: fade)]
        return p
    }

    // MARK: Continuous

    /// Sparkle around golden trees.
    static func sparkle() -> SCNParticleSystem {
        let p = SCNParticleSystem()
        p.particleImage = sparkleStar
        p.birthRate = 5
        p.loops = true
        p.particleLifeSpan = 1.2
        p.particleLifeSpanVariation = 0.4
        p.emitterShape = SCNSphere(radius: 0.8)
        p.birthLocation = .volume
        p.particleVelocity = 0.4
        p.emittingDirection = SCNVector3(0, 1, 0)
        p.spreadingAngle = 30
        p.particleSize = 0.18
        p.particleSizeVariation = 0.08
        p.particleColor = UIColor(hex: 0xFFE259)
        p.blendMode = .additive
        p.isLocal = true
        let pulse = CAKeyframeAnimation()
        pulse.values = [0, 1, 0]
        p.propertyControllers = [.opacity: SCNParticlePropertyController(animation: pulse)]
        return p
    }

    /// Rocket smoke trail (attach to the rising rocket).
    static func rocketSmoke() -> SCNParticleSystem {
        let p = SCNParticleSystem()
        p.particleImage = softDot
        p.birthRate = 90
        p.loops = true
        p.particleLifeSpan = 1.0
        p.particleLifeSpanVariation = 0.3
        p.particleVelocity = 1.2
        p.particleVelocityVariation = 0.6
        p.emittingDirection = SCNVector3(0, -1, 0)
        p.spreadingAngle = 25
        p.particleSize = 0.25
        p.particleSizeVariation = 0.1
        p.particleColor = UIColor(white: 0.95, alpha: 0.85)
        p.blendMode = .alpha
        p.dampingFactor = 1
        let grow = CAKeyframeAnimation()
        grow.values = [0.5, 1.6, 2.4]
        p.propertyControllers = [
            .size: SCNParticlePropertyController(animation: grow),
            .opacity: SCNParticlePropertyController(animation: {
                let a = CAKeyframeAnimation()
                a.values = [0.9, 0.5, 0]
                return a
            }())
        ]
        return p
    }

    /// Falling snow on Frost (attach to the camera; local space).
    static func snow() -> SCNParticleSystem {
        let p = SCNParticleSystem()
        p.particleImage = softDot
        p.birthRate = 70
        p.loops = true
        p.warmupDuration = 3
        p.particleLifeSpan = 4
        p.emitterShape = SCNBox(width: 30, height: 1, length: 24, chamferRadius: 0)
        p.birthLocation = .surface
        p.emittingDirection = SCNVector3(0, -1, 0)
        p.particleVelocity = 2.5
        p.particleVelocityVariation = 1
        p.spreadingAngle = 15
        p.particleSize = 0.09
        p.particleSizeVariation = 0.04
        p.particleColor = UIColor(white: 1, alpha: 0.9)
        p.isLocal = true
        p.blendMode = .alpha
        return p
    }

    /// Rising embers on Ember (attach to the camera; local space).
    static func embers() -> SCNParticleSystem {
        let p = SCNParticleSystem()
        p.particleImage = softDot
        p.birthRate = 35
        p.loops = true
        p.warmupDuration = 3
        p.particleLifeSpan = 3.5
        p.emitterShape = SCNBox(width: 30, height: 1, length: 24, chamferRadius: 0)
        p.birthLocation = .surface
        p.emittingDirection = SCNVector3(0, 1, 0)
        p.particleVelocity = 1.6
        p.particleVelocityVariation = 0.8
        p.spreadingAngle = 25
        p.particleSize = 0.08
        p.particleSizeVariation = 0.05
        p.particleColor = UIColor(hex: 0xFF7A45)
        p.particleColorVariation = SCNVector4(0.05, 0.2, 0.2, 0)
        p.isLocal = true
        p.blendMode = .additive
        let flicker = CAKeyframeAnimation()
        flicker.values = [0, 1, 0.6, 1, 0]
        p.propertyControllers = [.opacity: SCNParticlePropertyController(animation: flicker)]
        return p
    }

    /// Plays a one-shot burst at a world point, oriented so +Y is the surface normal.
    static func spawn(_ system: SCNParticleSystem, in scene: SCNScene, at position: SIMD3<Float>,
                      up: SIMD3<Float>, lifetime: TimeInterval = 2.5) {
        let node = SCNNode()
        node.simdTransform = surfaceTransform(position: position, up: up, forward: up.anyPerpendicular)
        node.addParticleSystem(system)
        scene.rootNode.addChildNode(node)
        node.runAction(.sequence([.wait(duration: lifetime), .removeFromParentNode()]))
    }
}
