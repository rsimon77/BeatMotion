import Foundation
import simd

package typealias V3 = SIMD3<Float>
package typealias V4 = SIMD4<Float>

/// A felület mintája; a számok egyeznek az árnyalóéval.
package enum Pattern: Float {
    case plain, wood, planks, tiles, weave, fur, stripes, marble, bone, brick, dots, scales, brushed, concrete, books
    /// Csak szabadtéren: víz (a saját fény helyén a hab aránya), vízesés, homok, fű, hó, szikla, kéreg, átvilágló levél.
    case water, falls, sand, grass, snow, rock, bark, leaf
}

/// Egy felület anyaga.
package struct Paint {
    /// Lineáris szín.
    package var color: V3
    /// 0 tükörsima … 1 matt.
    package var rough: Float
    package var metal: Float
    package var pattern: Pattern
    /// A minta mérete méterben, illetve szőrnél a cirmok erőssége.
    package var scale: Float
    /// Saját fény: a szín ennyiszerese.
    package var glow: Float

    package init(_ hex: UInt32, rough: Float = 0.6, metal: Float = 0, pattern: Pattern = .plain, scale: Float = 0.1, glow: Float = 0) {
        color = Paint.linear(hex)
        self.rough = rough
        self.metal = metal
        self.pattern = pattern
        self.scale = scale
        self.glow = glow
    }

    package static func linear(_ hex: UInt32) -> V3 {
        let part = { (shift: UInt32) in pow(Float((hex >> shift) & 0xff) / 255, 2.2) }
        return [part(16), part(8), part(0)]
    }
}

/// Egyezik az árnyaló `Vertex` elrendezésével.
package struct SolidVertex {
    package var position: V4
    package var normal: V4
    /// w: saját fény.
    package var color: V4
    /// érdesség, fémesség, minta, mintaméret.
    package var material: V4
}

/// Háromszögháló kódból, kép- és modellfájl nélkül. A méretek méterben, x jobbra, y fel, z a néző felé.
package struct SolidMesh {
    package private(set) var vertices: [SolidVertex] = []
    package private(set) var indices: [UInt32] = []

    package init() {}

    private mutating func add(_ p: V3, _ n: V3, _ paint: Paint) {
        vertices.append(SolidVertex(position: V4(p, 1), normal: V4(n, 0), color: V4(paint.color, paint.glow),
                                   material: [paint.rough, paint.metal, paint.pattern.rawValue, paint.scale]))
    }

    /// Két háló egyben, a második elmozgatva.
    package mutating func add(_ other: SolidMesh, at transform: simd_float4x4 = matrix_identity_float4x4) {
        let base = UInt32(vertices.count)
        for var v in other.vertices {
            v.position = transform * v.position
            let n = transform * V4(v.normal.x, v.normal.y, v.normal.z, 0)
            v.normal = V4(normalize(V3(n.x, n.y, n.z)), 0)
            vertices.append(v)
        }
        indices += other.indices.map { $0 + base }
    }

    // MARK: Alaptestek

    /// Lekerekített élű doboz; `size` a teljes méret.
    package mutating func box(_ center: V3, _ size: V3, _ paint: Paint, round: Float = 0.01) {
        let half = size / 2, r = min(round, half.min()), inner = half - r
        let bends = 3
        func line(_ axis: Int) -> [Float] {
            let turn = (0...bends).map { r * (1 - cos(Float($0) / Float(bends) * .pi / 2)) }
            return turn.map { -half[axis] + $0 } + turn.reversed().map { half[axis] - $0 }
        }
        for axis in 0..<3 {
            let u = (axis + 1) % 3, v = (axis + 2) % 3, us = line(u), vs = line(v)
            for side in [Float(-1), 1] {
                let base = UInt32(vertices.count)
                for a in us {
                    for b in vs {
                        var q = V3.zero
                        q[axis] = half[axis] * side
                        q[u] = a
                        q[v] = b
                        let core = simd_clamp(q, -inner, inner), out = q - core
                        var n = V3.zero
                        n[axis] = side
                        if length(out) > 1e-6 { n = normalize(out) }
                        add(center + core + n * r, n, paint)
                    }
                }
                let w = UInt32(vs.count)
                for i in 0..<UInt32(us.count - 1) {
                    for j in 0..<(w - 1) {
                        let a = base + i * w + j, b = a + 1, c = a + w, d = c + 1
                        indices += side > 0 ? [a, c, b, b, c, d] : [a, b, c, b, d, c]
                    }
                }
            }
        }
    }

    /// Ellipszoid.
    package mutating func ball(_ center: V3, _ radius: V3, _ paint: Paint, rows: Int = 18, columns: Int = 28) {
        surface(rows, columns, paint) { s, t in
            let a = s * .pi, b = t * 2 * .pi, n: V3 = [sin(a) * cos(b), cos(a), sin(a) * sin(b)]
            return (center + n * radius, normalize(n / radius))
        }
    }

    package mutating func ball(_ center: V3, _ radius: Float, _ paint: Paint) { ball(center, V3(repeating: radius), paint) }

    /// Forgástest a függőleges tengely körül: (sugár, magasság) pontok alulról felfelé.
    package mutating func lathe(_ center: V3, _ profile: [SIMD2<Float>], _ paint: Paint, columns: Int = 32) {
        guard profile.count > 1 else { return }
        for k in 0..<(profile.count - 1) {
            let a = profile[k], b = profile[k + 1], d = b - a
            guard length(d) > 1e-6 else { continue }
            // Lapos szög alatt a szomszédos szakaszok simán folytatódnak, éles törésnél él marad.
            func normal(_ other: Int) -> SIMD2<Float> {
                let own = normalize(SIMD2(d.y, -d.x))
                guard other >= 0, other < profile.count - 1 else { return own }
                let e = profile[other + 1] - profile[other]
                guard length(e) > 1e-6 else { return own }
                let next = normalize(SIMD2(e.y, -e.x))
                return dot(own, next) > 0.6 ? normalize(own + next) : own
            }
            let low = normal(k - 1), high = normal(k + 1)
            surface(2, columns, paint) { s, t in
                let p = a + d * s, n = normalize(low + (high - low) * s), angle = -t * 2 * .pi
                return (center + V3(p.x * cos(angle), p.y, p.x * sin(angle)), [n.x * cos(angle), n.y, n.x * sin(angle)])
            }
        }
    }

    /// Henger zárt végekkel.
    package mutating func cylinder(_ bottom: V3, radius: Float, height: Float, _ paint: Paint, round: Float = 0.006) {
        let r = min(round, radius / 2, height / 2)
        lathe(bottom, [[0, 0], [radius - r, 0], [radius, r], [radius, height - r], [radius - r, height], [0, height]], paint)
    }

    /// Cső pontokon át, gömbölyű végekkel; a sugár pontonként más lehet.
    package mutating func tube(_ points: [V3], _ radii: [Float], _ paint: Paint, sides: Int = 14, smooth: Int = 5) {
        guard points.count > 1 else { return }
        func radius(_ i: Int) -> Float { radii[min(i, radii.count - 1)] }
        var line: [(p: V3, r: Float)] = []
        for i in 0..<(points.count - 1) {
            let a = points[max(0, i - 1)], b = points[i], c = points[i + 1], d = points[min(points.count - 1, i + 2)]
            for k in 0..<smooth {
                let t = Float(k) / Float(smooth), t2 = t * t, t3 = t2 * t
                let p = (b * 2 + (c - a) * t + (a * 2 - b * 5 + c * 4 - d) * t2 + (b * 3 - a - c * 3 + d) * t3) * 0.5
                line.append((p, radius(i) + (radius(i + 1) - radius(i)) * t))
            }
        }
        line.append((points[points.count - 1], radius(points.count - 1)))
        // Félgömb a két végén.
        let first = line[0], last = line[line.count - 1]
        let out = normalize(first.p - line[1].p), ahead = normalize(last.p - line[line.count - 2].p)
        let bends: [Float] = [0.35, 0.75, 1.1, 1.5]
        line = bends.reversed().map { (first.p + out * sin($0) * first.r, first.r * cos($0)) } + line
            + bends.map { (last.p + ahead * sin($0) * last.r, last.r * cos($0)) }
        var side = V3.zero
        var rings: [(p: V3, r: Float, u: V3, v: V3)] = []
        for i in line.indices {
            let way = normalize(line[min(i + 1, line.count - 1)].p - line[max(i - 1, 0)].p)
            if i == 0 { side = abs(way.y) < 0.9 ? [0, 1, 0] : [1, 0, 0] }
            side = normalize(side - way * dot(side, way))
            rings.append((line[i].p, line[i].r, side, cross(way, side)))
        }
        let base = UInt32(vertices.count)
        for (i, ring) in rings.enumerated() {
            let a = rings[max(0, i - 1)], b = rings[min(rings.count - 1, i + 1)], along = b.p - a.p
            let slope = (b.r - a.r) / max(1e-5, length(along))
            for c in 0..<sides {
                let angle = Float(c) / Float(sides) * 2 * .pi, n = ring.u * cos(angle) + ring.v * sin(angle)
                add(ring.p + n * ring.r, normalize(n - normalize(along) * slope), paint)
            }
        }
        join(rings.count, sides, base, wraps: true)
    }

    package mutating func rod(_ a: V3, _ b: V3, _ radius: Float, _ paint: Paint) { tube([a, b], [radius], paint, smooth: 1) }

    /// Fekvő gyűrű a `normal` irány körül.
    package mutating func ring(_ center: V3, normal: V3 = [0, 1, 0], radius: Float, thickness: Float, _ paint: Paint) {
        let n = normalize(normal), u = normalize(cross(n, abs(n.y) < 0.9 ? [0, 1, 0] : [1, 0, 0])), v = cross(n, u)
        surface(13, 40, paint, flips: true) { s, t in
            let a = s * 2 * .pi, b = t * 2 * .pi, out = u * cos(b) + v * sin(b), normal = out * cos(a) + n * sin(a)
            return (center + out * radius + normal * thickness, normal)
        }
    }

    /// Síkidom vastagsággal, az x–y síkban; a pontok az óramutatóval ellentétes sorrendben, domború alakhoz.
    package mutating func slab(_ outline: [SIMD2<Float>], z: Float, depth: Float, _ paint: Paint) {
        let middle = outline.reduce(SIMD2<Float>.zero, +) / Float(outline.count)
        for side in [Float(1), -1] {
            let base = UInt32(vertices.count), front = z + depth / 2 * side
            add([middle.x, middle.y, front], [0, 0, side], paint)
            for p in outline { add([p.x, p.y, front], [0, 0, side], paint) }
            for i in 0..<UInt32(outline.count) {
                let a = base + 1 + i, b = base + 1 + (i + 1) % UInt32(outline.count)
                indices += side > 0 ? [base, a, b] : [base, b, a]
            }
        }
        for i in outline.indices {
            let a = outline[i], b = outline[(i + 1) % outline.count], d = b - a
            guard length(d) > 1e-6 else { continue }
            let n = normalize(V3(d.y, -d.x, 0)), base = UInt32(vertices.count), h = depth / 2
            for (p, side) in [(a, h), (b, h), (a, -h), (b, -h)] { add([p.x, p.y, z + side], n, paint) }
            indices += [base, base + 2, base + 1, base + 1, base + 2, base + 3]
        }
    }

    /// Domborzat: `rows` × `columns` rács, a sorok hátrafelé egyre ritkábbak.
    package mutating func terrain(x: ClosedRange<Float>, near: Float, far: Float, rows: Int, columns: Int, _ paint: (Float, Float) -> Paint,
                                  height: (Float, Float) -> Float) {
        let base = UInt32(vertices.count), depth = near - far
        for r in 0..<rows {
            let s = Float(r) / Float(rows - 1), z = near - depth * s * (0.25 + 0.75 * s * s), e = max(0.02, depth / Float(rows) * (0.25 + 2.2 * s * s) * 0.5)
            for c in 0..<columns {
                let px = x.lowerBound + (x.upperBound - x.lowerBound) * Float(c) / Float(columns - 1)
                let slope: V3 = [height(px - e, z) - height(px + e, z), 2 * e, height(px, z - e) - height(px, z + e)]
                add([px, height(px, z), z], normalize(slope), paint(px, z))
            }
        }
        for r in 0..<UInt32(rows - 1) {
            for c in 0..<UInt32(columns - 1) {
                let a = base + r * UInt32(columns) + c, b = a + UInt32(columns)
                indices += [a, a + 1, b, a + 1, b + 1, b]
            }
        }
    }

    /// Paraméteres felület; `s`, `t` 0…1, és `t` mentén körbeér.
    package mutating func surface(_ rows: Int, _ columns: Int, _ paint: Paint, flips: Bool = false, _ point: (Float, Float) -> (V3, V3)) {
        let base = UInt32(vertices.count)
        for r in 0..<rows {
            for c in 0..<columns {
                let (p, n) = point(Float(r) / Float(rows - 1), Float(c) / Float(columns))
                add(p, n, paint)
            }
        }
        join(rows, columns, base, wraps: true)
    }

    private mutating func join(_ rows: Int, _ columns: Int, _ base: UInt32, wraps: Bool) {
        for r in 0..<(rows - 1) {
            for c in 0..<(wraps ? columns : columns - 1) {
                let a = base + UInt32(r * columns + c), b = base + UInt32(r * columns + (c + 1) % columns)
                indices += [a, a + UInt32(columns), b, b, a + UInt32(columns), b + UInt32(columns)]
            }
        }
    }

    // MARK: Összeolvadó formák

    /// Egy darab az összeolvadó testből: gömbölyű végű, `a`-tól `b`-ig vékonyodó rúd; azonos végekkel gömb.
    package struct Lump {
        package var a, b: V3
        package var ra, rb: Float
        /// A tengelyek nyújtása az `a` pont körül; ellipszoidhoz.
        package var stretch: V3 = [1, 1, 1]
        package var paint: Paint

        package static func ball(_ center: V3, _ radius: Float, stretch: V3 = [1, 1, 1], _ paint: Paint) -> Lump {
            Lump(a: center, b: center, ra: radius, rb: radius, stretch: stretch, paint: paint)
        }

        package static func limb(_ a: V3, _ b: V3, _ ra: Float, _ rb: Float, _ paint: Paint) -> Lump { Lump(a: a, b: b, ra: ra, rb: rb, paint: paint) }

        package func distance(_ point: V3) -> Float {
            let p = (point - a) / stretch, way = b - a, square = dot(way, way)
            let t = square > 0 ? min(1, max(0, dot(p, way) / square)) : 0
            return (length(p - way * t) - (ra + (rb - ra) * t)) * stretch.min()
        }
    }

    /// Állatok és puha tárgyak teste: a darabok lágyan egymásba olvadnak, mint a gyurma. A szín is átmegy egymásba.
    /// - Parameters:
    ///   - blend: ekkora sugarú az átmenet (m).
    ///   - cell: a rács mérete; a test hosszának kb. ötvened része.
    package mutating func blob(_ lumps: [Lump], blend: Float, cell: Float) {
        guard !lumps.isEmpty else { return }
        var low = V3(repeating: .infinity), high = V3(repeating: -.infinity)
        for l in lumps {
            let r = max(l.ra, l.rb) * l.stretch + blend * 0.5 + cell * 2
            low = min(low, min(l.a, l.b) - r)
            high = max(high, max(l.a, l.b) + r)
        }
        let n = SIMD3<Int>(((high - low) / cell).rounded(.up)) &+ 1
        func field(_ p: V3) -> Float {
            var d = Float.infinity
            for l in lumps {
                let e = l.distance(p)
                if d == .infinity { d = e } else {
                    let h = max(blend - abs(d - e), 0) / blend
                    d = min(d, e) - h * h * blend * 0.25
                }
            }
            return d
        }
        func place(_ x: Int, _ y: Int, _ z: Int) -> V3 { low + V3(Float(x), Float(y), Float(z)) * cell }
        var values = [Float](repeating: 0, count: n.x * n.y * n.z)
        func at(_ x: Int, _ y: Int, _ z: Int) -> Int { (z * n.y + y) * n.x + x }
        for z in 0..<n.z { for y in 0..<n.y { for x in 0..<n.x { values[at(x, y, z)] = field(place(x, y, z)) } } }
        // Felületi háló: minden metszett kockában egy pont, a metszett éleknél négyszög.
        var ids = [Int32](repeating: -1, count: values.count)
        for z in 0..<(n.z - 1) {
            for y in 0..<(n.y - 1) {
                for x in 0..<(n.x - 1) {
                    var sum = V3.zero, count: Float = 0
                    func edge(_ a: SIMD3<Int>, _ b: SIMD3<Int>) {
                        let u = values[at(x + a.x, y + a.y, z + a.z)], v = values[at(x + b.x, y + b.y, z + b.z)]
                        guard (u < 0) != (v < 0) else { return }
                        sum += V3(a) + (V3(b) - V3(a)) * (u / (u - v))
                        count += 1
                    }
                    for i in 0...1 {
                        for j in 0...1 {
                            edge([0, i, j], [1, i, j])
                            edge([i, 0, j], [i, 1, j])
                            edge([i, j, 0], [i, j, 1])
                        }
                    }
                    guard count > 0 else { continue }
                    let p = place(x, y, z) + sum / count * cell, e = cell * 0.5
                    let slope: V3 = [field(p + [e, 0, 0]) - field(p - [e, 0, 0]), field(p + [0, e, 0]) - field(p - [0, e, 0]),
                                     field(p + [0, 0, e]) - field(p - [0, 0, e])]
                    ids[at(x, y, z)] = Int32(vertices.count)
                    add(p, length(slope) > 1e-7 ? normalize(slope) : [0, 1, 0], Self.mix(lumps, p, blend))
                }
            }
        }
        for z in 1..<(n.z - 1) {
            for y in 1..<(n.y - 1) {
                for x in 1..<(n.x - 1) {
                    let inside = values[at(x, y, z)] < 0
                    func quad(_ other: Int, _ a: Int, _ b: Int, _ c: Int, _ d: Int) {
                        guard inside != (values[other] < 0) else { return }
                        let q = [ids[a], ids[b], ids[c], ids[d]].map { UInt32(max(0, $0)) }
                        indices += inside ? [q[0], q[1], q[2], q[0], q[2], q[3]] : [q[0], q[2], q[1], q[0], q[3], q[2]]
                    }
                    quad(at(x + 1, y, z), at(x, y - 1, z - 1), at(x, y, z - 1), at(x, y, z), at(x, y - 1, z))
                    quad(at(x, y + 1, z), at(x - 1, y, z - 1), at(x - 1, y, z), at(x, y, z), at(x, y, z - 1))
                    quad(at(x, y, z + 1), at(x - 1, y - 1, z), at(x, y - 1, z), at(x, y, z), at(x - 1, y, z))
                }
            }
        }
    }

    private static func mix(_ lumps: [Lump], _ p: V3, _ blend: Float) -> Paint {
        var best = lumps[0].paint, nearest = Float.infinity, color = V3.zero, sum: Float = 0
        for l in lumps {
            let d = l.distance(p), w = exp(-max(0, d) / (blend * 0.18) )
            color += l.paint.color * w
            sum += w
            if d < nearest { (nearest, best) = (d, l.paint) }
        }
        if sum > 1e-5 { best.color = color / sum }
        return best
    }
}

// MARK: Mozgatás

package func move(_ x: Float, _ y: Float, _ z: Float) -> simd_float4x4 { move([x, y, z]) }

package func move(_ p: V3) -> simd_float4x4 {
    var m = matrix_identity_float4x4
    m.columns.3 = V4(p, 1)
    return m
}

/// Forgatás radiánban a tengely körül, a jobbkéz-szabály szerint.
package func turn(_ angle: Float, _ axis: V3) -> simd_float4x4 { simd_float4x4(simd_quatf(angle: angle, axis: normalize(axis))) }
package func turnX(_ angle: Float) -> simd_float4x4 { turn(angle, [1, 0, 0]) }
package func turnY(_ angle: Float) -> simd_float4x4 { turn(angle, [0, 1, 0]) }
package func turnZ(_ angle: Float) -> simd_float4x4 { turn(angle, [0, 0, 1]) }

package func grow(_ s: V3) -> simd_float4x4 { simd_float4x4(diagonal: V4(s, 1)) }
package func grow(_ s: Float) -> simd_float4x4 { grow(V3(repeating: s)) }

package extension simd_float4x4 {
    var place: V3 { [columns.3.x, columns.3.y, columns.3.z] }
}
