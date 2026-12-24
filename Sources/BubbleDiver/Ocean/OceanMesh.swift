import BeatCore
import simd

typealias V3 = SIMD3<Float>
typealias V4 = SIMD4<Float>

/// Egyezik az árnyaló `Vertex` elrendezésével.
struct OceanVertex {
    var position: V4
    var normal: V4 = .zero
    /// x, y: mintakoordináta; z: testrész (0 test, 1 uszony, 2 szem); w: mozgékonyság.
    var aux: V4
}

/// Háromszögháló kódból: minden élőlény és növény így készül, kép- vagy modellfájl nélkül.
struct OceanMesh {
    private(set) var vertices: [OceanVertex] = []
    private(set) var indices: [UInt32] = []

    /// Rács pontokból; `wrap` esetén az oszlopok körbeérnek (cső, test).
    mutating func grid(_ rows: Int, _ columns: Int, wrap: Bool = false, _ point: (Int, Int) -> (V3, V4)) {
        let base = UInt32(vertices.count)
        for r in 0..<rows {
            for c in 0..<columns {
                let (p, aux) = point(r, c)
                vertices.append(OceanVertex(position: V4(p, 1), aux: aux))
            }
        }
        for r in 0..<(rows - 1) {
            for c in 0..<(wrap ? columns : columns - 1) {
                let next = (c + 1) % columns
                let a = base + UInt32(r * columns + c), b = base + UInt32(r * columns + next)
                let d = a + UInt32(columns), e = b + UInt32(columns)
                indices += [a, d, b, b, d, e]
            }
        }
    }

    mutating func tube(_ points: [V3], _ radii: [Float], sides: Int, aux: (Int) -> V4) {
        grid(points.count, sides, wrap: true) { r, c in
            let direction = normalize(points[min(r + 1, points.count - 1)] - points[max(r - 1, 0)])
            let helper: V3 = abs(direction.y) < 0.9 ? [0, 1, 0] : [1, 0, 0]
            let side = normalize(cross(direction, helper)), up = cross(side, direction)
            let angle = Float(c) / Float(sides) * 2 * .pi
            return (points[r] + (side * cos(angle) + up * sin(angle)) * radii[r], aux(r))
        }
    }

    mutating func ellipsoid(_ center: V3, _ radius: V3, rows: Int = 9, columns: Int = 12, aux: V4) {
        grid(rows, columns, wrap: true) { r, c in
            let a = Float(r) / Float(rows - 1) * .pi, b = Float(c) / Float(columns) * 2 * .pi
            return (center + radius * V3(sin(a) * cos(b), cos(a), sin(a) * sin(b)), aux)
        }
    }

    /// Uszony: fesztávonként megadott belépőél és húrhossz, középen vastagabb, a széleken elvékonyodik.
    mutating func fin(root: V3, span: V3, chord: V3, thickness: Float, part: Float = 1, flex: Float = 0, rows: Int = 9,
                      shape: (Float) -> (lead: Float, width: Float)) {
        let normal = normalize(cross(span, chord)), columns = 7
        for side in thickness > 0 ? [Float(1), -1] : [Float(1)] {
            grid(rows, columns) { r, c in
                let s = Float(r) / Float(rows - 1), k = Float(c) / Float(columns - 1), (lead, width) = shape(s)
                let bulge = thickness * (k * (1 - k)).squareRoot() * 2 * (1 - s * 0.8)
                return (root + span * s + chord * (lead + k * width) + normal * bulge * side, V4(s, k, part, flex * s))
            }
        }
    }

    mutating func computeNormals() {
        var sums = [V3](repeating: .zero, count: vertices.count)
        for i in stride(from: 0, to: indices.count, by: 3) {
            let a = Int(indices[i]), b = Int(indices[i + 1]), c = Int(indices[i + 2])
            let p = xyz(vertices[a].position), n = cross(xyz(vertices[b].position) - p, xyz(vertices[c].position) - p)
            sums[a] += n
            sums[b] += n
            sums[c] += n
        }
        for i in vertices.indices {
            let l = length(sums[i])
            vertices[i].normal = V4(l > 0 ? sums[i] / l : [0, 1, 0], 0)
        }
    }
}

func xyz(_ v: V4) -> V3 { [v.x, v.y, v.z] }

/// Simán összekötött táblázat: egy test magassága és szélessége az orrtól a farokig.
struct Profile {
    let points: [(u: Float, value: Float)]

    init(_ points: [(Float, Float)]) { self.points = points.map { (u: $0.0, value: $0.1) } }

    func callAsFunction(_ u: Float) -> Float {
        guard let after = points.firstIndex(where: { $0.u >= u }) else { return points.last!.value }
        guard after > 0 else { return points[0].value }
        func p(_ i: Int) -> (u: Float, value: Float) { points[min(points.count - 1, max(0, i))] }
        let a = p(after - 1), b = p(after), before = p(after - 2), next = p(after + 1), width = b.u - a.u
        let t = (u - a.u) / width
        let m0 = (b.value - before.value) / max(0.001, b.u - before.u) * width
        let m1 = (next.value - a.value) / max(0.001, next.u - a.u) * width
        let t2 = t * t, t3 = t2 * t
        let start = (2 * t3 - 3 * t2 + 1) * a.value + (t3 - 2 * t2 + t) * m0
        let end = (3 * t2 - 2 * t3) * b.value + (t3 - t2) * m1
        return max(0.001, start + end)
    }
}

/// Sima véletlen felület, 0…1.
func valueNoise(_ x: Float, _ y: Float) -> Float {
    func hash(_ i: Int32, _ j: Int32) -> Float {
        var h = UInt32(bitPattern: i &* 374_761_393 &+ j &* 668_265_263)
        h = (h ^ (h >> 13)) &* 1_274_126_177
        return Float((h ^ (h >> 16)) & 0xffff) / 65_535
    }
    let ix = x.rounded(.down), iy = y.rounded(.down), i = Int32(ix), j = Int32(iy)
    var fx = x - ix, fy = y - iy
    fx = fx * fx * (3 - 2 * fx)
    fy = fy * fy * (3 - 2 * fy)
    let low = hash(i, j) * (1 - fx) + hash(i + 1, j) * fx, high = hash(i, j + 1) * (1 - fx) + hash(i + 1, j + 1) * fx
    return low * (1 - fy) + high * fy
}

func fractalNoise(_ x: Float, _ y: Float) -> Float {
    valueNoise(x, y) * 0.5 + valueNoise(x * 2.03 + 7, y * 2.03) * 0.25 + valueNoise(x * 4.1, y * 4.1 + 3) * 0.15
        + valueNoise(x * 8.3 + 1, y * 8.3) * 0.1
}

extension SplitMix64 {
    mutating func float(_ range: ClosedRange<Float>) -> Float { Float.random(in: range, using: &self) }
}
