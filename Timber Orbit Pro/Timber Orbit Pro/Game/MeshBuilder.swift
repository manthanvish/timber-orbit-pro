//
//  MeshBuilder.swift
//  Timber Orbit Pro
//
//  Builds flat-shaded, vertex-coloured low-poly meshes in code. Everything one
//  builder produces is a single geometry (one draw call).
//

import SceneKit
import simd

struct MeshBuilder {
    private(set) var positions: [SIMD3<Float>] = []
    private(set) var normals: [SIMD3<Float>] = []
    private(set) var colors: [SIMD4<Float>] = []

    /// Applied to every primitive added after it is set.
    var transform = matrix_identity_float4x4

    var isEmpty: Bool { positions.isEmpty }

    // MARK: Triangles

    /// Adds a flat triangle. If `outwardFrom` is given the winding is fixed so the
    /// face points away from that (local-space) point.
    mutating func triangle(_ a: SIMD3<Float>, _ b: SIMD3<Float>, _ c: SIMD3<Float>,
                           color: SIMD3<Float>, outwardFrom center: SIMD3<Float>? = nil) {
        var p1 = a, p2 = b, p3 = c
        if let center = center {
            let n = simd_cross(p2 - p1, p3 - p1)
            let centroid = (p1 + p2 + p3) / 3
            if simd_dot(n, centroid - center) < 0 { swap(&p2, &p3) }
        }
        let t1 = apply(p1), t2 = apply(p2), t3 = apply(p3)
        var n = simd_cross(t2 - t1, t3 - t1)
        let length = simd_length(n)
        n = length > 1e-8 ? n / length : SIMD3(0, 1, 0)
        positions.append(contentsOf: [t1, t2, t3])
        normals.append(contentsOf: [n, n, n])
        let c4 = SIMD4(color, 1)
        colors.append(contentsOf: [c4, c4, c4])
    }

    private func apply(_ p: SIMD3<Float>) -> SIMD3<Float> {
        let r = transform * SIMD4(p, 1)
        return SIMD3(r.x, r.y, r.z)
    }

    // MARK: Primitives (all in local space, then `transform`ed)

    /// N-sided prism / frustum standing on y0. `radiusTop` 0 makes a cone.
    mutating func prism(sides: Int, radiusBottom: Float, radiusTop: Float, height: Float,
                        y0: Float = 0, color: SIMD3<Float>, capColor: SIMD3<Float>? = nil,
                        twist: Float = 0, offset: SIMD3<Float> = .zero) {
        let center = SIMD3<Float>(0, y0 + height / 2, 0) + offset
        func ring(_ r: Float, _ y: Float, _ phase: Float) -> [SIMD3<Float>] {
            (0..<sides).map { i in
                let a = Float(i) / Float(sides) * 2 * .pi + phase
                return SIMD3(cos(a) * r, y, sin(a) * r) + offset
            }
        }
        let bottom = ring(radiusBottom, y0, 0)
        let top = ring(radiusTop, y0 + height, twist)
        let cap = capColor ?? color
        for i in 0..<sides {
            let j = (i + 1) % sides
            if radiusTop > 0.0001 {
                triangle(bottom[i], bottom[j], top[j], color: color, outwardFrom: center)
                triangle(bottom[i], top[j], top[i], color: color, outwardFrom: center)
                triangle(top[i], top[j], SIMD3(0, y0 + height, 0) + offset, color: cap, outwardFrom: center)
            } else {
                triangle(bottom[i], bottom[j], SIMD3(0, y0 + height, 0) + offset, color: color, outwardFrom: center)
            }
            triangle(bottom[i], bottom[j], SIMD3(0, y0, 0) + offset, color: color.darkened(0.25), outwardFrom: center)
        }
    }

    mutating func cone(sides: Int, radius: Float, height: Float, y0: Float = 0,
                       color: SIMD3<Float>, offset: SIMD3<Float> = .zero) {
        prism(sides: sides, radiusBottom: radius, radiusTop: 0, height: height, y0: y0, color: color, offset: offset)
    }

    /// Axis-aligned box centred at `center`.
    mutating func box(center: SIMD3<Float>, size: SIMD3<Float>, color: SIMD3<Float>, topColor: SIMD3<Float>? = nil) {
        let h = size / 2
        let c = center
        let v = [
            c + SIMD3(-h.x, -h.y, -h.z), c + SIMD3(h.x, -h.y, -h.z), c + SIMD3(h.x, h.y, -h.z), c + SIMD3(-h.x, h.y, -h.z),
            c + SIMD3(-h.x, -h.y, h.z), c + SIMD3(h.x, -h.y, h.z), c + SIMD3(h.x, h.y, h.z), c + SIMD3(-h.x, h.y, h.z)
        ]
        let faces: [(Int, Int, Int, Int, Bool)] = [
            (0, 1, 2, 3, false), (5, 4, 7, 6, false),   // back, front
            (4, 0, 3, 7, false), (1, 5, 6, 2, false),   // left, right
            (3, 2, 6, 7, true), (4, 5, 1, 0, false)     // top, bottom
        ]
        for f in faces {
            let col = f.4 ? (topColor ?? color) : (f.0 == 4 && f.1 == 5 ? color.darkened(0.3) : color)
            triangle(v[f.0], v[f.1], v[f.2], color: col, outwardFrom: c)
            triangle(v[f.0], v[f.2], v[f.3], color: col, outwardFrom: c)
        }
    }

    /// Faceted sphere. `color` is called per face with the face's unit direction.
    mutating func icosphere(center: SIMD3<Float> = .zero, radius: Float, subdivisions: Int,
                            scale: SIMD3<Float> = SIMD3(1, 1, 1),
                            jitter: Float = 0, seed: UInt64 = 1,
                            color: (SIMD3<Float>) -> SIMD3<Float>) {
        let mesh = Icosphere.make(subdivisions: subdivisions)
        var rng = SeededRandom(seed: seed)
        let offsets: [Float] = mesh.vertices.map { _ in jitter > 0 ? rng.float(in: -jitter...jitter) : 0 }
        for face in mesh.faces {
            let dirs = [mesh.vertices[face.0], mesh.vertices[face.1], mesh.vertices[face.2]]
            let idx = [face.0, face.1, face.2]
            let pts = (0..<3).map { k in center + dirs[k] * (radius * (1 + offsets[idx[k]])) * scale }
            let faceDir = simd_normalize(dirs[0] + dirs[1] + dirs[2])
            triangle(pts[0], pts[1], pts[2], color: color(faceDir), outwardFrom: center)
        }
    }

    /// Appends another builder's triangles (already transformed).
    mutating func append(_ other: MeshBuilder) {
        positions.append(contentsOf: other.positions)
        normals.append(contentsOf: other.normals)
        colors.append(contentsOf: other.colors)
    }

    // MARK: Output

    func geometry(material: SCNMaterial? = nil) -> SCNGeometry {
        let vertexSource = SCNGeometrySource(vertices: positions.map { SCNVector3($0) })
        let normalSource = SCNGeometrySource(normals: normals.map { SCNVector3($0) })
        let colorData = colors.withUnsafeBufferPointer { Data(buffer: $0) }
        let colorSource = SCNGeometrySource(data: colorData, semantic: .color, vectorCount: colors.count,
                                            usesFloatComponents: true, componentsPerVector: 4,
                                            bytesPerComponent: MemoryLayout<Float>.size, dataOffset: 0,
                                            dataStride: MemoryLayout<SIMD4<Float>>.stride)
        let indices = (0..<UInt32(positions.count)).map { $0 }
        let element = SCNGeometryElement(indices: indices, primitiveType: .triangles)
        let geometry = SCNGeometry(sources: [vertexSource, normalSource, colorSource], elements: [element])
        geometry.firstMaterial = material ?? Materials.vertexColored()
        return geometry
    }

    func node(material: SCNMaterial? = nil) -> SCNNode {
        SCNNode(geometry: geometry(material: material))
    }
}

// MARK: - Icosphere

enum Icosphere {
    struct Mesh {
        let vertices: [SIMD3<Float>]
        let faces: [(Int, Int, Int)]
    }

    private static var cache: [Int: Mesh] = [:]

    static func make(subdivisions: Int) -> Mesh {
        if let cached = cache[subdivisions] { return cached }
        let t: Float = (1 + 5.0.squareRoot().float) / 2
        var vertices: [SIMD3<Float>] = [
            SIMD3(-1, t, 0), SIMD3(1, t, 0), SIMD3(-1, -t, 0), SIMD3(1, -t, 0),
            SIMD3(0, -1, t), SIMD3(0, 1, t), SIMD3(0, -1, -t), SIMD3(0, 1, -t),
            SIMD3(t, 0, -1), SIMD3(t, 0, 1), SIMD3(-t, 0, -1), SIMD3(-t, 0, 1)
        ].map { simd_normalize($0) }
        var faces: [(Int, Int, Int)] = [
            (0, 11, 5), (0, 5, 1), (0, 1, 7), (0, 7, 10), (0, 10, 11),
            (1, 5, 9), (5, 11, 4), (11, 10, 2), (10, 7, 6), (7, 1, 8),
            (3, 9, 4), (3, 4, 2), (3, 2, 6), (3, 6, 8), (3, 8, 9),
            (4, 9, 5), (2, 4, 11), (6, 2, 10), (8, 6, 7), (9, 8, 1)
        ]
        for _ in 0..<max(0, subdivisions) {
            var midCache: [UInt64: Int] = [:]
            func midpoint(_ a: Int, _ b: Int) -> Int {
                let key = a < b ? (UInt64(a) << 32 | UInt64(b)) : (UInt64(b) << 32 | UInt64(a))
                if let i = midCache[key] { return i }
                vertices.append(simd_normalize((vertices[a] + vertices[b]) / 2))
                midCache[key] = vertices.count - 1
                return vertices.count - 1
            }
            var next: [(Int, Int, Int)] = []
            next.reserveCapacity(faces.count * 4)
            for f in faces {
                let ab = midpoint(f.0, f.1), bc = midpoint(f.1, f.2), ca = midpoint(f.2, f.0)
                next.append((f.0, ab, ca))
                next.append((f.1, bc, ab))
                next.append((f.2, ca, bc))
                next.append((ab, bc, ca))
            }
            faces = next
        }
        let mesh = Mesh(vertices: vertices, faces: faces)
        cache[subdivisions] = mesh
        return mesh
    }
}

// MARK: - Materials

enum Materials {
    /// Flat Lambert material that shows the mesh's vertex colours.
    static func vertexColored() -> SCNMaterial {
        let m = SCNMaterial()
        m.lightingModel = .lambert
        m.diffuse.contents = UIColor.white
        return m
    }

    static func lambert(_ color: UIColor, emission: UIColor? = nil, emissionIntensity: CGFloat = 1) -> SCNMaterial {
        let m = SCNMaterial()
        m.lightingModel = .lambert
        m.diffuse.contents = color
        if let emission = emission {
            m.emission.contents = emission
            m.emission.intensity = emissionIntensity
        }
        return m
    }

    /// Pure glow (no lighting), for the pad ring, crystals and flames.
    static func glow(_ color: UIColor) -> SCNMaterial {
        let m = SCNMaterial()
        m.lightingModel = .constant
        m.diffuse.contents = color
        m.emission.contents = color
        return m
    }
}

// MARK: - Small math helpers

extension SIMD3 where Scalar == Float {
    func darkened(_ amount: Float) -> SIMD3<Float> { self * (1 - amount) }
    func lightened(_ amount: Float) -> SIMD3<Float> { self + (SIMD3(1, 1, 1) - self) * amount }

    /// Any unit vector perpendicular to this one.
    var anyPerpendicular: SIMD3<Float> {
        let helper: SIMD3<Float> = abs(self.y) < 0.9 ? SIMD3(0, 1, 0) : SIMD3(1, 0, 0)
        return simd_normalize(simd_cross(self, helper))
    }
}

extension Double {
    var float: Float { Float(self) }
}

/// Builds a transform whose local +Y is `up` and local −Z is `forward`, at `position`.
func surfaceTransform(position: SIMD3<Float>, up: SIMD3<Float>, forward: SIMD3<Float>, scale: Float = 1) -> simd_float4x4 {
    let y = simd_normalize(up)
    var f = forward - y * simd_dot(forward, y)
    if simd_length(f) < 1e-5 { f = y.anyPerpendicular }
    f = simd_normalize(f)
    let z = -f
    let x = simd_cross(y, z)
    return simd_float4x4(columns: (SIMD4(x * scale, 0), SIMD4(y * scale, 0), SIMD4(z * scale, 0), SIMD4(position, 1)))
}

/// Rotates `v` about the unit `axis` by `angle` radians.
func rotate(_ v: SIMD3<Float>, around axis: SIMD3<Float>, by angle: Float) -> SIMD3<Float> {
    simd_quatf(angle: angle, axis: axis).act(v)
}
