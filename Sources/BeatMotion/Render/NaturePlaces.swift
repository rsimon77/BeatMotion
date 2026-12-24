import BeatCore
import Foundation
import simd

/// Helyszínek: kristálybarlang, neonerdő, víz alatt, kanyon, űrállomás.
extension World {
    // skyTop, skyLow, glow, sunTop, sunBottom, grid, silhouette
    static let naturePalettes: [Place: Palette] = [
        .crystalCave: Palette("kristálybarlang", [0x02060E, 0x0A2A42, 0x2C8FB4, 0xE8FFFF, 0xA060F0, 0x2E9CC4, 0x0A1220]),
        .neonForest: Palette("neonerdő", [0x14062E, 0x6A1C6E, 0xB0488C, 0xFFD0B0, 0xFF3F9C, 0x3CC97E, 0x0B0A1E]),
        .underwater: Palette("víz alatt", [0x23B5C4, 0x04385E, 0x1B7E9C, 0xE6FFF5, 0xFF8F70, 0x2FB0A4, 0x06324A]),
        .canyon: Palette("kanyon", [0x2B1B5A, 0xFF8A4E, 0xC8744E, 0xFFF0B8, 0xFF6A3D, 0xD88850, 0x4A1E28]),
        .spaceStation: Palette("űrállomás", [0x010208, 0x0A1030, 0x3C62A8, 0xFFFFFF, 0x3F7BFF, 0x5C80C0, 0x10162C]),
    ]
}

extension NeonComposer {
    /// Egy ütésnyi hely út menti díszlete.
    mutating func natureStop(_ s: Stop, place: World.Place, palette: World.Palette) {
        switch place {
        case .crystalCave: natureCaveStop(s)
        case .neonForest: natureForestStop(s)
        case .underwater: natureSeaStop(s)
        case .canyon: natureCanyonStop(s)
        default: natureSpaceStop(s)
        }
    }

    /// Ismételhető 0…1 véletlen a hely sorszámából.
    private func natureRand(_ s: Stop, _ salt: Int) -> Float {
        var rng = SplitMix64(seed: UInt64(s.index * 131 + salt))
        return Float(rng.next() % 4096) / 4096
    }

    private mutating func natureDot(_ p: SIMD3<Float>, _ r: Float, _ color: SIMD3<Float>, _ alpha: Float, _ glow: Float) {
        line(p, p, r, color, alpha: alpha, glow: glow)
    }

    // MARK: - kristálybarlang

    /// Csiszolt kristály: sötét test, világosabb lap, izzó élek és csúcs.
    private mutating func natureCrystal(_ base: SIMD3<Float>, lean: Float, length: Float, width: Float,
                                        color: SIMD3<Float>, alpha: Float, glow: Float) {
        let dir = SIMD3<Float>(sin(lean), cos(lean), 0), side = SIMD3<Float>(cos(lean), -sin(lean), 0)
        let shoulder = base + dir * (length - width * 1.8), tip = base + dir * length
        line(base, shoulder, width, color * 0.34, alpha: alpha, glow: 0)
        line(base + side * (width * 0.42), shoulder + side * (width * 0.42), width * 0.5, color * 0.62, alpha: alpha, glow: 0)
        line(shoulder, tip - dir * (width * 0.7), width * 0.5, color * 0.55, alpha: alpha, glow: 0)
        polyline([base - side * width, shoulder - side * width, tip, shoulder + side * width, base + side * width],
                 0.028, color, alpha: alpha, glow: glow)
        line(base - side * (width * 0.15), tip, 0.016, color * 0.4 + [0.6, 0.6, 0.6], alpha: alpha * 0.8, glow: 0.25)
    }

    private mutating func natureCaveStop(_ s: Stop) {
        let cyan: SIMD3<Float> = [0.20, 0.88, 1.0], violet: SIMD3<Float> = [0.66, 0.36, 1.0]
        let rock: SIMD3<Float> = [0.075, 0.095, 0.16], rockLight: SIMD3<Float> = [0.16, 0.24, 0.38]
        let glow: Float = 0.30 + 0.15 * s.beat
        let gate = s.index % 4 == 0
        for side: Float in [-1, 1] {
            let k = side < 0 ? 0 : 1
            let color = (s.index + k) % 2 == 0 ? cyan : violet, other = (s.index + k) % 2 == 0 ? violet : cyan
            let x = side * (s.edge + (gate ? 3.3 : 2.0) + 0.7 * natureRand(s, k))
            let size = 0.75 + 0.7 * natureRand(s, k + 2)
            if gate {
                natureCrystal([x, 0.1, s.z], lean: side * 0.2, length: 3.0 * size, width: 0.36 * size,
                              color: color, alpha: s.fade, glow: glow)
                continue
            }
            // sziklatalp
            line([x - 0.8, 0.1, s.z], [x + 0.8, 0.1, s.z], 0.34, rock, alpha: s.fade, glow: 0)
            natureCrystal([x + side * 0.55, 0.1, s.z], lean: side * 0.55, length: 2.0 * size, width: 0.26 * size,
                          color: other, alpha: s.fade, glow: glow)
            natureCrystal([x - side * 0.5, 0.1, s.z], lean: -side * 0.32, length: 1.5 * size, width: 0.21 * size,
                          color: other, alpha: s.fade, glow: glow)
            natureCrystal([x, 0.1, s.z], lean: side * 0.08, length: 3.6 * size, width: 0.40 * size,
                          color: color, alpha: s.fade, glow: glow + 0.1)
            natureCrystal([x - side * 0.95, 0.05, s.z - 0.2], lean: -side * 0.75, length: 0.8 * size, width: 0.13 * size,
                          color: color, alpha: s.fade, glow: glow)
        }
        guard gate else { return }
        // durva kőkapu az út fölött, lelógó kristályokkal
        let w = s.edge + 1.45
        let arch: [SIMD3<Float>] = [[-w - 0.2, 0, s.z], [-w, 2.4, s.z], [-w + 0.15, 4.4, s.z], [-w * 0.66, 5.9, s.z],
                                    [-w * 0.2, 6.5, s.z], [w * 0.3, 6.35, s.z], [w * 0.72, 5.7, s.z], [w - 0.1, 4.2, s.z],
                                    [w + 0.05, 2.2, s.z], [w + 0.2, 0, s.z]]
        polyline(arch, 0.46, rock, alpha: s.fade, glow: 0)
        for (i, (a, b)) in zip(arch, arch.dropFirst()).enumerated() {
            let shift = SIMD3<Float>(0, i % 2 == 0 ? 0.22 : -0.1, 0)
            line(a + shift, b - shift * 0.4, 0.20, rockLight * 0.75, alpha: s.fade, glow: 0)
        }
        for (i, (a, b)) in zip(arch, arch.dropFirst()).enumerated() {
            // egyenetlen vastagságú kőtömbök a boltív hátán
            let out = simd_normalize((a + b) / 2 - SIMD3<Float>(0, 2.6, s.z)) * 0.3
            line(a * 0.75 + b * 0.25 + out, a * 0.3 + b * 0.7 + out * (0.5 + natureRand(s, 40 + i)),
                 0.24 + 0.22 * natureRand(s, 50 + i), rock * (i % 2 == 0 ? 1.15 : 0.9), alpha: s.fade, glow: 0)
        }
        polyline(arch.map { [$0.x * 0.9, $0.y - 0.3, $0.z] }, 0.022, cyan, alpha: s.fade * 0.55, glow: 0.35)
        for (i, x) in [-w * 0.55, -w * 0.12, w * 0.38].enumerated() {
            natureCrystal([x, 6.1, s.z], lean: .pi + Float(i - 1) * 0.2, length: i == 1 ? 1.15 : 0.8, width: 0.15,
                          color: i == 1 ? violet : cyan, alpha: s.fade, glow: glow)
        }
    }

    // MARK: - neonerdő

    private mutating func natureForestStop(_ s: Stop) {
        let treeSide: Float = s.index % 2 == 0 ? -1 : 1
        natureTree(s, side: treeSide, pink: s.index % 4 < 2)
        natureMushrooms(s, side: -treeSide)
        natureFern(s, x: treeSide * (s.edge + 1.2), pink: s.index % 4 >= 2)
        natureFern(s, x: -treeSide * (s.edge + 3.9), pink: s.index % 4 < 2)
    }

    private mutating func natureTree(_ s: Stop, side: Float, pink: Bool) {
        let leaf: SIMD3<Float> = pink ? [1.0, 0.30, 0.68] : [0.22, 0.95, 0.52]
        let bark: SIMD3<Float> = [0.085, 0.045, 0.13]
        let x = side * (s.edge + 2.5 + 0.8 * natureRand(s, 1)), h: Float = 3.9 + 1.2 * natureRand(s, 2)
        func p(_ dx: Float, _ y: Float) -> SIMD3<Float> { [x + side * dx, y, s.z] }
        let trunk = [p(0, 0), p(-0.12, h * 0.45), p(0.08, h * 0.8), p(0, h)]
        polyline(trunk, 0.24, bark, alpha: s.fade, glow: 0)
        line(p(-0.22, 0), p(-0.32, h * 0.5), 0.018, leaf, alpha: s.fade * 0.55, glow: 0.3)
        line(p(-0.32, h * 0.5), p(-0.1, h * 0.82), 0.018, leaf, alpha: s.fade * 0.55, glow: 0.3)
        line(p(-0.05, h * 0.55), p(-1.0, h * 0.85), 0.085, bark, alpha: s.fade, glow: 0)
        line(p(0.05, h * 0.65), p(1.1, h * 0.95), 0.085, bark, alpha: s.fade, glow: 0)
        // lombgomolyok: tömör sötét mag, izzó levélpontokkal
        let clumps: [(Float, Float, Float)] = [(-1.15, h * 0.92, 0.70), (1.2, h * 1.0, 0.72), (-0.45, h * 1.18, 0.85),
                                               (0.6, h * 1.27, 0.78), (0.0, h * 1.02, 0.80)]
        for (i, (dx, y, r)) in clumps.enumerated() {
            let sway = 0.04 * sin(s.time * 0.9 + Float(i + s.index))
            natureDot(p(dx + sway, y), r, leaf * (0.20 + 0.035 * Float(i)), s.fade * 0.96, 0)
            for k in 0..<2 {
                let a = Float(k) * 2.9 + Float(i) * 1.3
                natureDot(p(dx + sway + cos(a) * r * 0.45, y + sin(a) * r * 0.45), 0.055, leaf, s.fade * 0.8, 0.45)
            }
            for k in 0..<4 {
                let a = 0.3 + Float(k) * 0.8 + Float(i) * 0.4
                let at = p(dx + sway + cos(a) * r * 0.88, y + sin(a) * r * 0.88)
                line(at, at + [side * cos(a + 1.2) * 0.2, sin(a + 1.2) * 0.2, 0], 0.045, leaf,
                     alpha: s.fade * 0.9, glow: 0.30 + 0.15 * s.beat)
            }
        }
        for i in 0..<3 {
            let dx = Float(i - 1) * 0.85, top = h * 0.86 - 0.1 * Float(i % 2)
            let bottom = p(dx, top - 0.7 - 0.25 * Float(i))
            line(p(dx, top), bottom, 0.012, leaf, alpha: s.fade * 0.5, glow: 0.2)
            natureDot(bottom, 0.065, leaf, s.fade, 0.6)
        }
    }

    private mutating func natureMushrooms(_ s: Stop, side: Float) {
        let colors: [SIMD3<Float>] = [[1.0, 0.36, 0.62], [0.30, 1.0, 0.70], [0.70, 0.45, 1.0]]
        let base = side * (s.edge + 1.9)
        for (k, (dx, size)) in [(Float(0.5), Float(1.0)), (-0.45, 0.55), (1.45, 0.68)].enumerated() {
            let color = colors[(s.index + k) % 3]
            let x = base + side * dx, h = 1.75 * size * (0.85 + 0.3 * natureRand(s, 3 + k))
            func p(_ dx: Float, _ y: Float) -> SIMD3<Float> { [x + dx * size, y, s.z] }
            line(p(0, 0), p(0.06, h), 0.14 * size, [0.55, 0.45, 0.60], alpha: s.fade, glow: 0)
            line(p(-0.55, h + 0.06 * size), p(0.55, h + 0.06 * size), 0.20 * size, color * 0.55, alpha: s.fade, glow: 0)
            line(p(-0.28, h + 0.30 * size), p(0.28, h + 0.30 * size), 0.24 * size, color * 0.62, alpha: s.fade, glow: 0)
            let dome: [SIMD3<Float>] = (0...7).map { i in
                let a = Float.pi * Float(i) / 7
                return p(cos(a) * 0.80, h - 0.10 * size + sin(a) * 0.70 * size)
            }
            polyline(dome + [dome[0]], 0.028 * size + 0.008, color, alpha: s.fade, glow: 0.45 + 0.2 * s.beat)
            for (dx, dy) in [(Float(-0.34), Float(0.24)), (0.05, 0.42), (0.38, 0.20)] {
                natureDot(p(dx, h + dy * size), 0.065 * size, [1, 0.92, 0.85], s.fade * 0.9, 0.35)
            }
        }
    }

    private mutating func natureFern(_ s: Stop, x: Float, pink: Bool) {
        let color: SIMD3<Float> = pink ? [0.85, 0.30, 0.85] : [0.16, 0.75, 0.55]
        for k in 0..<3 {
            let t = Float(k) * 1.5 - 1.5, sway = 0.05 * sin(s.time * 1.1 + Float(k) + Float(s.index))
            let points: [SIMD3<Float>] = [[x, 0, s.z], [x + t * 0.22, 0.65 - 0.06 * abs(t), s.z],
                                          [x + t * 0.52 + sway, 0.9 - 0.14 * abs(t), s.z],
                                          [x + t * 0.82 + sway, 0.72 - 0.16 * abs(t), s.z]]
            polyline(points, 0.028, color, alpha: s.fade * 0.85, glow: 0.3)
            // levélkék a száron
            for (a, b) in zip(points, points.dropFirst()) {
                let mid = (a + b) / 2
                line(mid, mid + [t < 0 ? -0.04 : 0.04, 0.20, 0], 0.022, color * 0.8, alpha: s.fade * 0.85, glow: 0.2)
            }
        }
    }

    // MARK: - víz alatt

    private mutating func natureSeaStop(_ s: Stop) {
        for side: Float in [-1, 1] {
            let k = side < 0 ? 0 : 1
            let x = side * (s.edge + 1.8 + 0.6 * natureRand(s, k))
            switch (s.index + k * 2) % 4 {
            case 0: natureBranchCoral(s, x: x, color: [1.0, 0.42, 0.40], salt: k)
            case 1: natureTubeCoral(s, x: x, color: [0.98, 0.66, 0.26])
            case 2: natureBranchCoral(s, x: x, color: [0.86, 0.34, 0.80], salt: k)
            default: natureFanCoral(s, x: x, color: [1.0, 0.45, 0.55])
            }
            natureWeed(s, x: side * (s.edge + 3.6 + natureRand(s, k + 4)), height: 3.2 + 2.0 * natureRand(s, k + 6))
            natureWeed(s, x: side * (s.edge + 0.95), height: 0.9 + 0.5 * natureRand(s, k + 8))
        }
        if s.index % 2 == 1 {
            let side: Float = s.index % 4 == 1 ? -1 : 1
            let y = 3.9 + 0.35 * sin(s.time * 0.7 + Float(s.index))
            natureJelly(s, centre: [side * (s.edge + 1.3 + 1.2 * natureRand(s, 9)), y, s.z],
                        color: s.index % 8 < 4 ? [1.0, 0.55, 0.85] : [0.55, 0.85, 1.0])
        }
    }

    private mutating func natureBranchCoral(_ s: Stop, x: Float, color: SIMD3<Float>, salt: Int) {
        func p(_ dx: Float, _ y: Float) -> SIMD3<Float> { [x + dx, y, s.z] }
        let h = 0.85 + 0.35 * natureRand(s, 11 + salt)
        line(p(0, 0), p(0, 0.6 * h), 0.19, color * 0.55, alpha: s.fade, glow: 0)
        for (from, mid, to) in [(Float(0.3), SIMD2<Float>(-0.6, 0.9), SIMD2<Float>(-0.75, 1.7)),
                                (0.5, [0.55, 1.1], [0.55, 1.95]), (0.6, [-0.1, 1.5], [0.05, 2.45]),
                                (0.2, [0.75, 0.55], [1.15, 1.05]), (0.9, [-0.4, 1.35], [-0.3, 1.9])] {
            polyline([p(0, from * h), p(mid.x, mid.y * h), p(to.x, to.y * h)], 0.095, color * 0.70, alpha: s.fade, glow: 0)
            natureDot(p(to.x, to.y * h), 0.11, color, s.fade, 0.35 + 0.15 * s.beat)
            line(p(mid.x, mid.y * h), p(to.x, to.y * h), 0.022, color, alpha: s.fade * 0.8, glow: 0.3)
        }
    }

    private mutating func natureTubeCoral(_ s: Stop, x: Float, color: SIMD3<Float>) {
        for (dx, h) in [(Float(-0.6), Float(1.0)), (-0.15, 1.9), (0.35, 1.35), (0.8, 0.7)] {
            let base = SIMD3<Float>(x + dx, 0, s.z), top = base + [dx * 0.15, h, 0]
            line(base, top, 0.21, color * 0.48, alpha: s.fade, glow: 0)
            line(base + [-0.08, 0, 0], top + [-0.08, 0, 0], 0.05, color * 0.75, alpha: s.fade, glow: 0)
            line(top + [-0.2, 0.08, 0], top + [0.2, 0.08, 0], 0.065, color, alpha: s.fade, glow: 0.35 + 0.15 * s.beat)
        }
    }

    private mutating func natureFanCoral(_ s: Stop, x: Float, color: SIMD3<Float>) {
        let base = SIMD3<Float>(x, 0.3, s.z)
        func rim(_ a: Float, _ r: Float) -> SIMD3<Float> { base + [cos(a) * r, sin(a) * r, 0] }
        line([x, 0, s.z], base, 0.16, color * 0.5, alpha: s.fade, glow: 0)
        for i in 0...8 {
            let a = 0.25 + Float(i) * (Float.pi - 0.5) / 8
            line(base, rim(a, 1.75), 0.05, color * 0.75, alpha: s.fade, glow: 0.15)
            natureDot(rim(a, 1.75), 0.07, color, s.fade, 0.35)
        }
        for r: Float in [0.75, 1.25, 1.75] {
            polyline((0...8).map { rim(0.25 + Float($0) * (Float.pi - 0.5) / 8, r) }, 0.028, color, alpha: s.fade * 0.8, glow: 0.25)
        }
    }

    private mutating func natureWeed(_ s: Stop, x: Float, height: Float) {
        for (n, dx) in [Float(0), 0.42].enumerated() {
            let h = height * (n == 0 ? 1 : 0.7)
            let points: [SIMD3<Float>] = (0...4).map { i in
                let t = Float(i) / 4
                let wave = sin(s.time * 1.2 - t * 4 + Float(s.index) * 0.7 + dx * 6) * 0.34 * t
                return [x + dx + wave, t * h, s.z]
            }
            polyline(points, 0.085, [0.05, 0.36, 0.26], alpha: s.fade * 0.95, glow: 0)
            polyline(points, 0.018, [0.24, 0.85, 0.52], alpha: s.fade * 0.75, glow: 0.25)
        }
    }

    private mutating func natureJelly(_ s: Stop, centre c: SIMD3<Float>, color: SIMD3<Float>) {
        let puff = 1 + 0.10 * sin(s.time * 1.6 + Float(s.index))
        let w = 0.62 * puff
        line(c + [-w * 0.45, 0.14, 0], c + [w * 0.45, 0.14, 0], 0.30, color * 0.55, alpha: s.fade * 0.6, glow: 0.3)
        let dome: [SIMD3<Float>] = (0...8).map { i in
            let a = Float.pi * Float(i) / 8
            return c + [cos(a) * w, sin(a) * 0.62 / puff, 0]
        }
        polyline(dome, 0.040, color, alpha: s.fade * 0.95, glow: 0.55)
        polyline([c + [-w, 0, 0], c + [-w * 0.5, -0.1, 0], c + [0, 0, 0], c + [w * 0.5, -0.1, 0], c + [w, 0, 0]],
                 0.028, color, alpha: s.fade * 0.8, glow: 0.4)
        for k in 0..<4 {
            let x = (Float(k) - 1.5) * 0.28
            let points: [SIMD3<Float>] = (0...3).map { i in
                let t = Float(i) / 3
                return c + [x + 0.13 * sin(s.time * 2 - t * 5 + Float(k)) * t, -0.08 - t * 1.25, 0]
            }
            polyline(points, 0.018, color, alpha: s.fade * 0.6, glow: 0.3)
        }
    }

    // MARK: - kanyon

    private mutating func natureCanyonStop(_ s: Stop) {
        if s.index % 6 == 0 {
            natureRockArch(s)
        } else {
            let cactusSide: Float = s.index % 2 == 0 ? -1 : 1
            natureCactus(s, x: cactusSide * (s.edge + 1.7 + 0.8 * natureRand(s, 1)), size: 0.8 + 0.45 * natureRand(s, 2))
            natureMesaRock(s, x: -cactusSide * (s.edge + 3.0 + 0.8 * natureRand(s, 3)), size: 0.75 + 0.6 * natureRand(s, 4))
        }
        for side: Float in [-1, 1] {
            let x = side * (s.edge + 1.1)
            line([x, 0.08, s.z], [x + side * 0.35, 0.08, s.z], 0.16, [0.42, 0.14, 0.14], alpha: s.fade, glow: 0)
            line([x, 0.24, s.z], [x + side * 0.25, 0.24, s.z], 0.04, [1.0, 0.60, 0.34], alpha: s.fade * 0.7, glow: 0.15)
        }
    }

    private mutating func natureCactus(_ s: Stop, x: Float, size: Float) {
        let body: SIMD3<Float> = [0.07, 0.30, 0.22], rim: SIMD3<Float> = [0.45, 0.85, 0.50]
        func p(_ dx: Float, _ y: Float) -> SIMD3<Float> { [x + dx * size, y * size, s.z] }
        let trunk = [p(0, 0), p(0, 3.6)]
        let left = [p(-0.1, 1.5), p(-0.85, 1.6), p(-0.92, 2.7)]
        let right = [p(0.1, 2.1), p(0.8, 2.2), p(0.85, 3.05)]
        for (points, r) in [(trunk, Float(0.29)), (left, 0.19), (right, 0.19)] {
            polyline(points, r * size + 0.028, rim * 0.85, alpha: s.fade, glow: 0.12)
        }
        for (points, r) in [(trunk, Float(0.29)), (left, 0.19), (right, 0.19)] {
            polyline(points, r * size, body, alpha: s.fade, glow: 0)
        }
        for dx: Float in [-0.11, 0.11] { line(p(dx, 0.1), p(dx, 3.6), 0.016, rim, alpha: s.fade * 0.6, glow: 0.1) }
        line(p(-0.9, 1.75), p(-0.92, 2.7), 0.016, rim, alpha: s.fade * 0.6, glow: 0.1)
        line(p(0.83, 2.35), p(0.85, 3.05), 0.016, rim, alpha: s.fade * 0.6, glow: 0.1)
        natureDot(p(0, 3.92), 0.11 * size, [1.0, 0.45, 0.60], s.fade, 0.35)
    }

    /// Vízszintes rétegekből rakott, repedezett vörös szikla.
    private mutating func natureMesaRock(_ s: Stop, x: Float, size: Float, count: Int = 6) {
        let layers: [(half: Float, color: SIMD3<Float>)] = [
            (1.15, [0.46, 0.13, 0.13]), (0.98, [0.72, 0.27, 0.14]), (0.80, [0.54, 0.17, 0.15]),
            (0.66, [0.84, 0.39, 0.18]), (0.50, [0.62, 0.21, 0.17]), (0.64, [0.78, 0.31, 0.15]),
        ]
        for (i, l) in layers.prefix(count).enumerated() {
            let y = (0.18 + 0.40 * Float(i)) * size
            let cx = x + (natureRand(s, 20 + i) - 0.5) * 0.35 * size, half = l.half * size
            // két, kissé elcsúszó darab rétegenként
            line([cx - half, y, s.z], [cx + half * 0.2, y + 0.04, s.z], 0.23 * size, l.color, alpha: s.fade, glow: 0)
            line([cx - half * 0.1, y - 0.03, s.z], [cx + half * (0.8 + 0.3 * natureRand(s, 26 + i)), y, s.z], 0.23 * size,
                 l.color * 0.88, alpha: s.fade, glow: 0)
            line([cx - half, y + 0.19 * size, s.z], [cx + half * 0.2, y + 0.23 * size, s.z], 0.022, [1.0, 0.64, 0.34],
                 alpha: s.fade * 0.65, glow: 0.1)
            let crack = cx + (natureRand(s, 34 + i) - 0.5) * half * 1.5
            line([crack, y - 0.14 * size, s.z], [crack + 0.07, y + 0.14 * size, s.z], 0.022, l.color * 0.45,
                 alpha: s.fade, glow: 0)
        }
    }

    private mutating func natureRockArch(_ s: Stop) {
        let w = s.edge + 1.75
        let arch: [SIMD3<Float>] = [[-w - 0.2, 0.6, s.z], [-w, 2.2, s.z], [-w, 4.2, s.z], [-w * 0.72, 5.8, s.z],
                                    [-w * 0.3, 6.45, s.z], [w * 0.25, 6.6, s.z], [w * 0.7, 6.0, s.z], [w, 4.4, s.z],
                                    [w - 0.05, 2.4, s.z], [w + 0.25, 0.6, s.z]]
        polyline(arch, 0.46, [0.56, 0.18, 0.13], alpha: s.fade, glow: 0)
        polyline(arch.map { [$0.x * 1.04, $0.y + 0.18, $0.z] }, 0.22, [0.74, 0.29, 0.14], alpha: s.fade, glow: 0)
        polyline(arch.map { [$0.x * 0.99, $0.y - 0.06, $0.z] }, 0.09, [0.40, 0.11, 0.14], alpha: s.fade, glow: 0)
        polyline(arch.map { [$0.x * 1.07, $0.y + 0.42, $0.z] }, 0.030, [1.0, 0.66, 0.34], alpha: s.fade * 0.85, glow: 0.3)
        // rétegek és kiálló szirtek, hogy ne legyen sima cső
        for (i, (a, b)) in zip(arch, arch.dropFirst()).enumerated() {
            for t: Float in [i % 2 == 0 ? 0.3 : 0.65] {
                let p = a + (b - a) * t
                let ledge: Float = 0.26 + 0.24 * natureRand(s, 50 + i)
                line(p + [-ledge - 0.15, 0, 0], p + [ledge + 0.15, 0, 0], 0.11,
                     t < 0.5 ? [0.66, 0.23, 0.13] : [0.48, 0.14, 0.13], alpha: s.fade, glow: 0)
                line(p + [-ledge, -0.13, 0], p + [ledge, -0.13, 0], 0.022, [0.32, 0.08, 0.11], alpha: s.fade, glow: 0)
            }
        }
        for side: Float in [-1, 1] {
            natureMesaRock(s, x: side * (w + 0.45), size: 0.8, count: 4)
        }
    }

    // MARK: - űrállomás

    private mutating func natureSpaceStop(_ s: Stop) {
        let blue: SIMD3<Float> = [0.36, 0.66, 1.0], steel: SIMD3<Float> = [0.20, 0.25, 0.38]
        for side: Float in [-1, 1] {
            // fémkorlát paneljei az út mellett
            let x = side * (s.edge + 1.15)
            line([x, 0.32, s.z - 1.7], [x, 0.32, s.z + 1.7], 0.16, steel * 0.8, alpha: s.fade, glow: 0)
            line([x, 0.62, s.z - 1.7], [x, 0.62, s.z + 1.7], 0.035, blue, alpha: s.fade * 0.8, glow: 0.35)
            for dz: Float in [-1.7, 1.7] {
                line([x, 0, s.z + dz], [x, 0.72, s.z + dz], 0.06, steel * 1.5, alpha: s.fade, glow: 0)
            }
        }
        let side: Float = s.index % 2 == 0 ? -1 : 1
        natureMast(s, x: side * (s.edge + 2.5 + natureRand(s, 1)))
        let y = 2.2 + 2.6 * natureRand(s, 2) + 0.22 * sin(s.time * 0.5 + Float(s.index))
        natureAsteroid(s, centre: [-side * (s.edge + 2.6 + 1.4 * natureRand(s, 3)), y, s.z],
                       radius: 0.55 + 0.5 * natureRand(s, 4))
        if s.index % 3 == 0 { natureHoop(s) }
    }

    private mutating func natureMast(_ s: Stop, x: Float) {
        let metal: SIMD3<Float> = [0.55, 0.64, 0.82], blue: SIMD3<Float> = [0.36, 0.66, 1.0]
        let h: Float = 4.2 + 1.3 * natureRand(s, 5)
        func p(_ dx: Float, _ y: Float) -> SIMD3<Float> { [x + dx, y, s.z] }
        line(p(0, 0), p(0, 0.5), 0.34, metal * 0.3, alpha: s.fade, glow: 0)
        for d: Float in [-1, 1] { line(p(d * 0.42, 0), p(d * 0.08, h), 0.040, metal * 0.75, alpha: s.fade, glow: 0.08) }
        for i in 0..<5 {
            let y0 = h * Float(i) / 5, y1 = h * Float(i + 1) / 5
            let w0 = 0.42 - 0.068 * Float(i), w1 = w0 - 0.068, d: Float = i % 2 == 0 ? 1 : -1
            line(p(-d * w0, y0), p(d * w1, y1), 0.022, metal * 0.6, alpha: s.fade, glow: 0)
        }
        line(p(0, h), p(0, h + 0.8), 0.028, metal, alpha: s.fade, glow: 0.1)
        natureDot(p(0, h + 0.88), 0.11, [0.55, 0.90, 1.0], s.fade * (0.75 + 0.25 * sin(s.time * 1.4 + Float(s.index))), 0.7)
        // napelemszárny
        let d: Float = x < 0 ? -1 : 1
        for k in 0..<3 {
            let y = h * 0.52 + Float(k) * 0.28
            line(p(d * 0.35, y), p(d * 1.75, y), 0.12, [0.06, 0.13, 0.34], alpha: s.fade, glow: 0)
        }
        for k in 0...3 {
            let dx = d * (0.35 + 0.47 * Float(k))
            line(p(dx, h * 0.52 - 0.14), p(dx, h * 0.52 + 0.70), 0.018, blue, alpha: s.fade * 0.8, glow: 0.2)
        }
        // parabolatányér
        let dish: [SIMD3<Float>] = (0...6).map { k in
            let a = Float.pi * (0.75 + 1.0 * Float(k) / 6)
            return p(-d * 0.55 + cos(a) * d * 0.5, h * 0.82 + sin(a) * 0.5)
        }
        polyline(dish + [dish[0]], 0.045, metal, alpha: s.fade, glow: 0.2)
    }

    private mutating func natureAsteroid(_ s: Stop, centre c: SIMD3<Float>, radius r: Float) {
        let rock: SIMD3<Float> = [0.22, 0.19, 0.26]
        let turn = s.time * 0.12 + Float(s.index)
        func at(_ a: Float, _ d: Float) -> SIMD3<Float> { c + [cos(a + turn) * d, sin(a + turn) * d, 0] }
        natureDot(c, r * 0.76, rock, s.fade, 0)
        for k in 0..<7 {
            let a = Float(k) * 0.898 + natureRand(s, 30 + k)
            let far = r * (0.45 + 0.3 * natureRand(s, 37 + k))
            line(at(a, far), at(a + 0.35, far * 0.9), r * (0.24 + 0.14 * natureRand(s, 44 + k)),
                 rock * (k % 2 == 0 ? 1.18 : 0.86), alpha: s.fade, glow: 0)
        }
        natureDot(c + [-r * 0.24, r * 0.30, 0], r * 0.30, rock * 1.7, s.fade * 0.8, 0)
        for k in 0..<3 {
            natureDot(at(Float(k) * 2.2 + 0.5, r * 0.45), r * (0.07 + 0.03 * Float(k)), rock * 0.6, s.fade, 0)
        }
        // megvilágított perem
        polyline((0...4).map { c + [cos(1.3 + Float($0) * 0.45) * r * 0.90, sin(1.3 + Float($0) * 0.45) * r * 0.90, 0] },
                 0.022, [0.55, 0.72, 1.0], alpha: s.fade * 0.6, glow: 0.2)
    }

    private mutating func natureHoop(_ s: Stop) {
        let w = s.edge + 1.55, blue: SIMD3<Float> = [0.36, 0.66, 1.0]
        func ring(_ scale: Float) -> [SIMD3<Float>] {
            (0...14).map { k in
                let a = -0.35 + Float(k) / 14 * (Float.pi + 0.7)
                return [cos(a) * w * scale, 2.2 + sin(a) * 4.3 * scale, s.z]
            }
        }
        polyline(ring(1.04), 0.17, [0.17, 0.21, 0.34], alpha: s.fade, glow: 0)
        polyline(ring(0.99), 0.030, blue, alpha: s.fade * 0.85, glow: 0.35 + 0.2 * s.beat)
        for (k, p) in ring(1.04).enumerated() where k % 3 == 1 {
            natureDot(p, 0.09, [0.75, 0.92, 1.0], s.fade, 0.5)
        }
    }
}

/// A helyszínek ege és talaja. `q`: x középről, y a horizonttól fölfelé, a képmagasság felében mérve.
let naturePlacesShader = """
static float natureNoise(float2 p) {
    float2 i = floor(p), f = fract(p);
    f = f * f * (3 - 2 * f);
    return mix(mix(hash2(i), hash2(i + float2(1, 0)), f.x), mix(hash2(i + float2(0, 1)), hash2(i + float2(1, 1)), f.x), f.y);
}

static float natureFbm(float2 p) {
    return natureNoise(p) * 0.55 + natureNoise(p * 2.13 + 7.1) * 0.29 + natureNoise(p * 4.37 + 3.3) * 0.16;
}

/// Talajzaj, amely `s` mentén `n` cellánként ismétlődik.
static float natureTile(float2 p, float n) {
    float2 i = floor(p), f = fract(p);
    f = f * f * (3 - 2 * f);
    float y0 = fmod(i.y, n), y1 = fmod(i.y + 1, n);
    return mix(mix(hash2(float2(i.x, y0)), hash2(float2(i.x + 1, y0)), f.x),
               mix(hash2(float2(i.x, y1)), hash2(float2(i.x + 1, y1)), f.x), f.y);
}

/// Kristály a háttérben: `base`-ből `lean` dőléssel nő; a három lap más fényerejű, az élek izzanak.
static float3 natureShard(float3 col, float2 q, float2 base, float lean, float len, float w, float3 tint, float aa) {
    float2 dir = float2(sin(lean), cos(lean)), p = q - base;
    float a = dot(p, dir), b = p.x * dir.y - p.y * dir.x;
    if (a < -0.05 || a > len + 0.15 || abs(b) > w + 0.15) return col;
    float half_ = w * clamp((len - a) / (w * 2.2), 0.0, 1.0);
    float d = max(abs(b) - half_, max(-a, a - len));
    col += tint * exp(-max(d, 0.0) * 28.0) * 0.20;
    if (d < 0) {
        float face = b < -w * 0.3 ? 0.30 : (b < w * 0.35 ? 0.62 : 0.44);
        float3 body = tint * face * (0.55 + 0.7 * clamp(a / len, 0.0, 1.0));
        float ridge_ = min(abs(b + half_ * 0.3), abs(b - half_ * 0.35));
        body += tint * (1 - smoothstep(0.001, 0.001 + aa, ridge_)) * 0.45;
        col = body;
    }
    return mix(col, mix(tint, float3(1), 0.45), (1 - smoothstep(0.002, 0.002 + aa * 1.5, abs(d))) * 0.85);
}

static float3 natureCaveSky(float2 q, constant Uniforms& u) {
    float aa = 2.0 / u.res.y, t = u.misc.x, pulse = u.misc.y;
    float3 cyan = float3(0.22, 0.85, 1.0), violet = float3(0.66, 0.34, 1.0);
    float2 c = q - float2(0.0, 0.06);
    // a járat szája: világos, egyenetlen nyílás
    float rough = natureFbm(q * 7.0) - 0.5;
    float r = length(c * float2(0.78, 1.15)) + rough * 0.13;
    float3 col = mix(float3(0.72, 0.98, 1.0), float3(0.10, 0.36, 0.62), smoothstep(0.02, 0.30, r));
    float ray = natureNoise(float2(atan2(c.y, c.x) * 14.0, t * 0.15));
    col += cyan * (ray - 0.4) * 0.22 * smoothstep(0.05, 0.25, r);
    // három egymás mögötti sziklagyűrű
    float radii[3] = { 0.29, 0.52, 0.86 };
    float3 rock[3] = { float3(0.055, 0.155, 0.27), float3(0.040, 0.078, 0.155), float3(0.018, 0.028, 0.062) };
    for (int i = 0; i < 3; i++) {
        float fi = float(i);
        float smooth_ = length(c * float2(0.74, 1.1 + 0.05 * fi)) - radii[i];
        if (smooth_ < -0.17) continue;
        float d = smooth_;
        if (smooth_ < 0.17) d += (natureFbm(q * (6.0 - fi) + fi * 11.0) - 0.5) * (0.16 + 0.06 * fi);
        // a mögötte lévő gyűrű úgyis takarja
        if (i < 2 && length(c * float2(0.74, 1.1)) - radii[i + 1] > 0.18) continue;
        if (d > -0.05) {
            float tex = natureNoise(q * (15.0 - 3.0 * fi) + fi * 5.0) * 0.65 + natureNoise(q * (37.0 - 7.0 * fi)) * 0.35;
            float3 body = rock[i] * (0.45 + 1.1 * tex);
            float crack = abs(natureNoise(q * float2(13.0, 8.0) + fi * 3.0) - 0.5);
            body *= 0.65 + 0.35 * smoothstep(0.0, 0.07, crack);
            body += mix(cyan, violet, smoothstep(-0.3, 0.9, c.x * (i == 1 ? -1.0 : 1.0))) * exp(-max(d, 0.0) * 14.0) * (0.20 - 0.045 * fi);
            col = mix(col, body, smoothstep(-aa, aa, d));
            col += cyan * exp(-abs(d) * 90.0) * (0.34 - 0.08 * fi);
        }
    }
    // cseppkövek a mennyezetről, két sorban
    for (int layer = 0; layer < 2; layer++) {
        float fl = float(layer);
        float width = layer == 0 ? 0.13 : 0.25;
        float i = floor(q.x / width + fl * 0.5);
        float cx = (i + 0.5 - fl * 0.5) * width + (hash1(i + fl * 41) - 0.5) * width * 0.55;
        float middle = smoothstep(0.05, 0.7, abs(cx));
        float grow = hash1(i * 3.0 + fl);
        float len = (layer == 0 ? 0.08 : 0.19) * (0.15 + 1.7 * grow * grow) * (0.5 + 0.7 * middle);
        float tip = (layer == 0 ? 0.56 : 0.655) - len;
        float f = clamp((q.y - tip) / (len * 1.6), 0.0, 1.0);
        float half_ = width * (0.20 + 0.22 * hash1(i * 7.0 + fl)) * pow(f, 1.3) * (1 + 0.25 * natureNoise(float2(q.y * 55.0, i)))
                    + width * 0.25 * smoothstep(0.6, 1.0, f);
        float d = max(abs(q.x - cx) - half_, tip - q.y);
        float base = (layer == 0 ? 0.56 : 0.64) + 0.03 * natureNoise(float2(q.x * 9.0, fl));
        d = min(d, base - q.y);
        float3 body = (layer == 0 ? float3(0.045, 0.085, 0.165) : float3(0.014, 0.022, 0.050))
                    * (0.7 + 0.6 * natureNoise(float2(q.x * 60.0, q.y * 14.0)));
        col = mix(col, body, 1 - smoothstep(-aa, aa, d));
        col += cyan * (1 - smoothstep(0.0, 0.006, abs(d))) * (q.x > cx ? 0.12 : 0.30) * (1.0 - 0.4 * fl);
    }
    // nagy kristályok a két oldalon
    for (int k = 0; k < 2; k++) {
        float s = k == 0 ? -1.0 : 1.0;
        float3 a = k == 0 ? violet : cyan, b = k == 0 ? cyan : violet;
        col += a * exp(-length(q - float2(s * 1.1, 0.02)) * 4.5) * (0.20 + 0.08 * pulse);
        if (abs(q.x - s * 1.12) < 0.75) {
            col = natureShard(col, q, float2(s * 1.34, -0.03), s * 0.45, 0.40, 0.055, b * 0.9, aa);
            col = natureShard(col, q, float2(s * 0.90, -0.02), -s * 0.40, 0.27, 0.040, b * 0.9, aa);
            col = natureShard(col, q, float2(s * 1.12, -0.04), s * 0.05, 0.52, 0.075, a, aa);
            col = natureShard(col, q, float2(s * 1.02, -0.02), -s * 0.12, 0.20, 0.035, a, aa);
            col = natureShard(col, q, float2(s * 1.55, -0.02), s * 0.20, 0.24, 0.045, a, aa);
        }
    }
    col = natureShard(col, q, float2(-0.40, -0.01), -0.30, 0.12, 0.020, cyan * 0.8, aa);
    col = natureShard(col, q, float2(0.46, -0.01), 0.35, 0.14, 0.022, violet * 0.8, aa);
    return col;
}

static float3 natureForestSky(float2 q, constant Uniforms& u) {
    float aa = 2.0 / u.res.y, t = u.misc.x, pulse = u.misc.y;
    float3 col = mix(float3(0.86, 0.36, 0.56), float3(0.36, 0.09, 0.45), smoothstep(0.0, 0.28, q.y));
    col = mix(col, float3(0.06, 0.03, 0.18), smoothstep(0.25, 0.65, q.y));
    // óriási, alacsonyan járó rózsaszín nap
    float2 c = q - float2(0.0, 0.13);
    float d = length(c), radius = 0.41;
    col += float3(1.0, 0.38, 0.62) * exp(-max(d - radius, 0.0) * 6.0) * (0.32 + 0.05 * pulse);
    float3 sun = mix(float3(1.0, 0.25, 0.60), float3(1.0, 0.82, 0.66), smoothstep(-0.12, 0.45, c.y));
    float band = fract(q.y * 19.0);
    float gap = clamp((0.20 - q.y) * 2.2, 0.0, 0.45);
    float disc = (1 - smoothstep(radius - aa, radius + aa, d)) * smoothstep(gap - 0.05, gap + 0.05, band);
    col = mix(col, sun, disc);
    // három sornyi fasziluett, köztük köd
    for (int layer = 0; layer < 3; layer++) {
        float fl = float(layer);
        float width = 0.15 + 0.07 * fl;
        float cover = 1e3;
        float base = floor(q.x / width);
        for (int j = -1; j <= 1; j++) {
            float i = base + float(j);
            float n = hash1(i * 1.3 + fl * 19.0 + 2.0);
            float cx = (i + 0.25 + 0.5 * n) * width;
            float away = smoothstep(0.12, 1.15 - 0.1 * fl, abs(cx));
            float h = 0.035 + away * (0.13 + 0.12 * fl) + 0.07 * hash1(i + fl * 7.0) * (0.4 + away);
            float2 p = q - float2(cx, h);
            if (abs(p.x) > width * 1.6) continue;
            float rr = width * (0.34 + 0.20 * away);
            float wob = (natureNoise(q * 38.0 + i) - 0.5) * 0.028;
            float crown = length(p * float2(1.0, 0.82)) - rr;
            crown = min(crown, length(p - float2(-rr * 0.8, -rr * 0.55)) - rr * 0.68);
            crown = min(crown, length(p - float2(rr * 0.8, -rr * 0.45)) - rr * 0.62);
            float trunk = max(abs(p.x - (q.y - h) * 0.05) - 0.006 - 0.004 * fl, q.y - h);
            cover = min(cover, min(crown + wob, trunk));
        }
        float floor_ = q.y - (0.012 + 0.020 * natureNoise(float2(q.x * 11.0 + fl * 5.0, fl)));
        cover = min(cover, floor_);
        float3 body = layer == 0 ? float3(0.34, 0.10, 0.38) : layer == 1 ? float3(0.155, 0.045, 0.24) : float3(0.045, 0.020, 0.105);
        float m = 1 - smoothstep(-aa, aa, cover);
        col = mix(col, body, m);
        col += float3(1.0, 0.45, 0.70) * (1 - smoothstep(0.0, 0.007, abs(cover))) * (0.30 - 0.08 * fl) * exp(-abs(q.x) * 1.2);
        // ködsáv a sor tövében
        float fog = exp(-q.y * (22.0 - 5.0 * fl)) * (0.45 + 0.35 * natureNoise(float2(q.x * 3.0 - t * 0.05 * (fl + 1.0), q.y * 14.0)));
        col = mix(col, float3(0.66, 0.34, 0.60), fog * (0.55 - 0.13 * fl));
    }
    // szentjánosbogarak
    float2 g = q / 0.13;
    float2 cell = floor(g);
    float h = hash2(cell + 5.0);
    if (h > 0.55) {
        float2 at = (cell + 0.5 + 0.28 * float2(sin(t * (0.3 + h * 0.4) + h * 40.0), cos(t * (0.25 + h * 0.3) + h * 17.0))) * 0.13;
        float dist = length(q - at);
        float shine = 0.6 + 0.4 * sin(t * (0.6 + h) + h * 90.0);
        float3 tint = h > 0.8 ? float3(0.55, 1.0, 0.45) : float3(1.0, 0.90, 0.45);
        col += tint * (exp(-dist * dist / 0.000022) + 0.22 * exp(-dist / 0.014)) * shine * smoothstep(0.01, 0.06, q.y);
    }
    return col;
}

/// Kis hal: orsó alakú test és villás farok; negatív belül.
static float natureFish(float2 p, float len) {
    float body = (length(p / float2(len, len * 0.42)) - 1) * len * 0.42;
    float2 tp = float2(-p.x - len * 0.75, abs(p.y));
    float tail = max(max(-tp.x, tp.x - len * 0.6), tp.y - tp.x * 0.85);
    return min(body, tail);
}

static float3 natureSeaSky(float2 q, constant Uniforms& u) {
    float aa = 2.0 / u.res.y, t = u.misc.x;
    float3 col = mix(float3(0.035, 0.27, 0.42), float3(0.045, 0.47, 0.64), smoothstep(0.0, 0.26, q.y));
    col = mix(col, float3(0.24, 0.80, 0.84), smoothstep(0.24, 0.66, q.y));
    // hullámzó felszín
    float ripple = natureNoise(float2(q.x * 7.0 + t * 0.35, q.y * 34.0 - t * 0.5))
                 + natureNoise(float2(q.x * 13.0 - t * 0.3, q.y * 52.0));
    col += float3(0.55, 0.95, 0.90) * smoothstep(1.05, 1.7, ripple) * smoothstep(0.46, 0.64, q.y) * 0.55;
    // ferde fénynyalábok a felszínről
    float2 rel = q - float2(0.12, 1.15);
    float angle = atan2(rel.x, -rel.y);
    float ray = natureNoise(float2(angle * 13.0 + t * 0.12, 0.5)) * natureNoise(float2(angle * 29.0 - t * 0.19, 3.5));
    col += float3(0.45, 0.95, 0.85) * smoothstep(0.18, 0.62, ray) * smoothstep(0.0, 0.5, q.y) * 0.42;
    // lassan átúszó bálna
    float dir = 1.0;
    float2 w = float2(q.x - (fmod(t * 0.045 + 1.55, 5.2) - 2.6), q.y - 0.37 - 0.018 * sin(t * 0.35));
    w.x *= dir;
    if (abs(w.x) < 0.85 && abs(w.y) < 0.28) {
        float x = w.x / 0.58;
        // fej jobbra, a test a farok felé elvékonyodik
        float taper = smoothstep(-1.0, 0.35, x);
        float top = 0.118 * sqrt(max(1.0 - x * x, 0.0)) * (0.18 + 0.82 * taper);
        float belly = 0.135 * sqrt(max(1.0 - x * x, 0.0)) * (0.10 + 0.90 * taper * taper);
        float wag = 0.035 * sin(t * 0.9) * smoothstep(0.0, -1.0, x);
        float y = w.y - wag;
        float body = max(max(y - top, -y - belly), (abs(x) - 1.0) * 0.58);
        float2 tail = float2(w.x + 0.55, abs(w.y - 0.035 * sin(t * 0.9)));
        float fluke = segment(tail, float2(0, 0.005), float2(-0.14, 0.095)) - 0.032 * smoothstep(-0.17, 0.0, tail.x);
        float fin = segment(w, float2(0.12, -0.07), float2(-0.04, -0.20)) - 0.022;
        float d = min(body, min(fluke, fin));
        float3 skin = mix(float3(0.018, 0.090, 0.195), float3(0.050, 0.200, 0.330), smoothstep(-0.02, 0.11, y));
        if (y < -0.035 && x > -0.2 && body < 0) {
            float groove = abs(fract((y + x * 0.02) * 55.0) - 0.5);
            skin = mix(float3(0.16, 0.40, 0.52), skin, smoothstep(0.12, 0.26, groove));
        }
        col = mix(col, skin, 1 - smoothstep(-aa, aa, d));
        col += float3(0.35, 0.85, 0.90) * (1 - smoothstep(0.0, 0.006, abs(d))) * (w.y > 0 ? 0.45 : 0.12);
        col = mix(col, float3(0.75, 0.97, 1.0), 1 - smoothstep(0.008, 0.008 + aa, length(w - float2(0.40, -0.012))));
    }
    // halrajok
    for (int k = 0; k < 3; k++) {
        float fk = float(k);
        float way = k == 1 ? -1.0 : 1.0;
        float2 centre = float2(way * (fmod(t * (0.07 + 0.02 * fk) + 1.35 * fk + 0.8, 5.0) - 2.5),
                               0.17 + 0.10 * fk + 0.03 * sin(t * 0.5 + fk * 2.0));
        float2 p = q - centre;
        p.x *= way;
        if (length(p * float2(1.0, 2.6)) > 0.34) continue;
        float2 size = float2(0.085, 0.040);
        float row = floor(p.y / size.y);
        float2 g = float2(p.x + row * 0.031, p.y);
        float2 cell = floor(g / size);
        float2 at = (fract(g / size) - 0.5) * size;
        at.y += 0.005 * sin(t * 3.0 + cell.x * 2.0 + cell.y);
        float2 mid = (cell + 0.5) * size - float2(row * 0.031, 0);
        if (length(mid * float2(1.0, 2.6)) > 0.27 || hash2(cell + fk) < 0.30) continue;
        float d = natureFish(at, 0.022);
        float3 tint = k == 0 ? float3(1.0, 0.72, 0.30) : k == 1 ? float3(0.70, 0.95, 1.0) : float3(0.03, 0.14, 0.28);
        col = mix(col, tint * 0.9, 1 - smoothstep(-aa, aa, d));
    }
    // távoli zátony a két oldalon
    for (int layer = 0; layer < 2; layer++) {
        float fl = float(layer);
        float side = smoothstep(0.12, 1.2, abs(q.x));
        float h = 0.012 + side * (0.17 - 0.07 * fl) * (0.3 + natureFbm(float2(q.x * (6.0 + 4.0 * fl) + fl * 9.0, fl)) * 1.2)
                + side * 0.025 * abs(sin(q.x * (33.0 + 14.0 * fl))) * natureNoise(float2(q.x * 9.0, 4.0 + fl));
        col = mix(col, layer == 0 ? float3(0.035, 0.22, 0.36) : float3(0.020, 0.11, 0.22), 1 - smoothstep(h - aa, h + aa, q.y));
    }
    // felszálló buborékok
    for (int layer = 0; layer < 2; layer++) {
        float fl = float(layer);
        float cell = 0.14 + 0.09 * fl;
        float2 p = q + float2(0.012 * sin(t * 1.3 + q.y * 17.0 + fl), -t * (0.045 + 0.025 * fl));
        float2 g = floor(p / cell);
        float h = hash2(g + fl * 13.0);
        if (h < 0.66) continue;
        float2 c = (g + 0.25 + 0.5 * float2(hash2(g + 2.0), hash2(g + 8.0))) * cell;
        float r = (0.006 + 0.008 * fl) * (0.5 + h * 0.6);
        float d = length(p - c);
        col += float3(0.65, 0.97, 1.0) * ((1 - smoothstep(0.0, aa * 1.5, abs(d - r))) * 0.55
               + (1 - smoothstep(0.0, r * 0.35, length(p - c - float2(-r, r) * 0.4))) * 0.6);
    }
    return col;
}

static float3 natureCanyonSky(float2 q, constant Uniforms& u) {
    float aa = 2.0 / u.res.y, t = u.misc.x;
    float3 col = mix(float3(1.0, 0.68, 0.30), float3(0.95, 0.36, 0.30), smoothstep(0.02, 0.22, q.y));
    col = mix(col, float3(0.52, 0.17, 0.46), smoothstep(0.20, 0.42, q.y));
    col = mix(col, float3(0.12, 0.08, 0.32), smoothstep(0.40, 0.68, q.y));
    // vékony felhőcsíkok
    float cloud = natureFbm(float2(q.x * 2.2 + t * 0.01, q.y * 26.0));
    col = mix(col, float3(1.0, 0.55, 0.40), smoothstep(0.56, 0.78, cloud) * smoothstep(0.16, 0.3, q.y) * 0.55);
    float2 c = q - float2(0.0, 0.17);
    float d = length(c);
    col += float3(1.0, 0.66, 0.30) * exp(-max(d - 0.24, 0.0) * 7.0) * 0.38;
    float3 sun = mix(float3(1.0, 0.62, 0.24), float3(1.0, 0.95, 0.68), smoothstep(-0.2, 0.22, c.y));
    col = mix(col, sun, 1 - smoothstep(0.24 - aa, 0.24 + aa, d));
    // hőlégballon
    float2 b = q - float2(0.86 + 0.10 * sin(t * 0.05), 0.42 + 0.015 * sin(t * 0.4));
    if (abs(b.x) < 0.2 && abs(b.y) < 0.24) {
        float top = length(b) - 0.105;
        float cone = max(max(b.y + 0.062, -0.135 - b.y), abs(b.x) - (0.028 + (b.y + 0.135) * 0.71));
        float env = min(top, cone);
        float stripe = fract(asin(clamp(b.x / max(sqrt(max(0.011 - b.y * b.y, 0.0004)), 0.02), -1.0, 1.0)) * 1.6);
        float3 cloth = stripe < 0.5 ? float3(0.98, 0.84, 0.46) : float3(0.64, 0.13, 0.36);
        cloth *= 0.72 + 0.4 * smoothstep(0.1, -0.08, b.x);
        col = mix(col, cloth, 1 - smoothstep(-aa, aa, env));
        float ropes = min(segment(b, float2(-0.028, -0.135), float2(-0.018, -0.175)), segment(b, float2(0.028, -0.135), float2(0.018, -0.175)));
        col = mix(col, float3(0.20, 0.06, 0.12), 1 - smoothstep(0.0015, 0.0015 + aa, ropes));
        float basket = max(abs(b.x) - 0.024, abs(b.y + 0.19) - 0.017);
        col = mix(col, float3(0.24, 0.08, 0.10), 1 - smoothstep(-aa, aa, basket));
    }
    // madarak
    for (int i = 0; i < 4; i++) {
        float fi = float(i);
        float2 p = q - float2(-0.78 + 0.11 * fi + 0.12 * sin(t * 0.07), 0.44 + 0.045 * hash1(fi + 3.0) + 0.008 * sin(t + fi));
        float flap = 0.010 + 0.009 * sin(t * 2.4 + fi * 1.9);
        p.x = abs(p.x);
        float wing = min(segment(p, float2(0, 0), float2(0.018, flap)), segment(p, float2(0.018, flap), float2(0.038, flap * 0.3)));
        col = mix(col, float3(0.18, 0.05, 0.16), 1 - smoothstep(0.003, 0.003 + aa, wing));
    }
    // táblahegyek három rétegben, vízszintes kőzetcsíkokkal
    for (int layer = 0; layer < 3; layer++) {
        float fl = float(layer);
        float width = 0.34 + 0.05 * fl;
        float x = q.x + fl * 0.19 + 0.07;
        float i = floor(x / width), f = fract(x / width);
        float cx = (i + 0.5) * width - fl * 0.19 - 0.07;
        float away = smoothstep(0.10, 0.95 + 0.15 * fl, abs(cx));
        float h = away * (0.09 + 0.085 * fl) * (0.35 + 1.1 * hash1(i + fl * 23.0 + 5.0));
        float half_ = 0.20 + 0.22 * hash1(i * 5.0 + fl);
        float e = abs(f - 0.5);
        // meredek fal, lépcsős rézsű a tövében
        float wall = 1 - smoothstep(half_, half_ + 0.07, e);
        float skirt = 0.34 * (1 - smoothstep(half_, 0.5, e));
        float top = h * max(wall, skirt) + 0.010 + 0.006 * natureNoise(float2(q.x * 40.0, fl));
        float3 body = layer == 0 ? float3(0.68, 0.24, 0.34) : layer == 1 ? float3(0.46, 0.12, 0.24) : float3(0.24, 0.06, 0.15);
        if (q.y < top + aa) {
            float strata = natureNoise(float2(q.y * 90.0 + fl * 7.0, fl));
            float3 face = body * (0.74 + 0.5 * strata) * (f < 0.5 ? (q.x < 0 ? 0.8 : 1.18) : (q.x < 0 ? 1.18 : 0.8));
            col = mix(col, face, 1 - smoothstep(top - aa, top + aa, q.y));
        }
        col += float3(1.0, 0.60, 0.30) * (1 - smoothstep(0.0, 0.005, abs(q.y - top))) * away * 0.35;
    }
    // sziklaív a bal oldalon
    float2 a = q - float2(-0.74, 0.0);
    if (abs(a.x) < 0.45 && a.y < 0.4) {
        float n = (natureFbm(q * 17.0) - 0.5) * 0.045;
        float outer = length(a * float2(0.82, 1.0)) - 0.265 + n;
        float inner = length((a - float2(0.025, -0.02)) * float2(1.15, 1.0)) - 0.165 - n * 0.6;
        float ring = max(outer, -inner);
        float3 rock = float3(0.34, 0.08, 0.17) * (0.75 + 0.5 * natureNoise(float2(q.y * 70.0, 2.0)));
        col = mix(col, rock, 1 - smoothstep(-aa, aa, ring));
        col += float3(1.0, 0.62, 0.30) * (1 - smoothstep(0.0, 0.006, abs(ring))) * (a.x > 0 ? 0.55 : 0.20);
    }
    return col;
}

static float3 natureSpaceSky(float2 q, float2 frag, constant Uniforms& u) {
    float aa = 2.0 / u.res.y, t = u.misc.x;
    float3 col = mix(float3(0.020, 0.030, 0.085), float3(0.003, 0.004, 0.018), smoothstep(0.0, 0.6, q.y));
    // köd átlós sávban
    float n = natureFbm(q * 2.6 + float2(t * 0.004, 0.0));
    float m = natureFbm(q * 5.0 + 17.0);
    float band = exp(-abs(q.y - 0.36 - q.x * 0.14) * 4.5);
    col += float3(0.34, 0.10, 0.52) * smoothstep(0.40, 0.85, n) * band * 0.85;
    col += float3(0.04, 0.30, 0.42) * smoothstep(0.48, 0.85, m) * band * 0.60;
    float cell = u.res.y / 46.0;
    float2 g = floor(frag / cell);
    float h = hash2(g);
    if (h > 0.80) {
        float2 p = frag - (g + 0.2 + 0.6 * float2(hash2(g + 3.1), hash2(g + 7.7))) * cell;
        float r = u.res.y * (0.0008 + 0.0016 * hash2(g + 1.3));
        col += mix(float3(0.65, 0.80, 1.0), float3(1.0, 0.90, 0.78), hash2(g + 4.0)) * (1 - smoothstep(r * 0.4, r * 1.6, length(p)))
             * (0.80 + 0.2 * sin(t * (0.5 + h) + h * 40.0));
    }
    // lassan forgó gyűrűállomás
    float2 s = q - float2(-1.02, 0.40);
    if (abs(s.x) < 0.48 && abs(s.y) < 0.28) {
        float tilt = 0.16;
        float2 p = float2(s.x * cos(tilt) + s.y * sin(tilt), s.y * cos(tilt) - s.x * sin(tilt));
        float2 e = float2(p.x, p.y * 2.3);
        float r = length(e), a = atan2(e.y, e.x) + t * 0.09;
        float ring = abs(r - 0.36) - 0.038;
        float spoke = abs(sin(a * 2.0)) * r / 2.0 - 0.007;
        if (r < 0.34) col = mix(col, float3(0.30, 0.38, 0.55), 1 - smoothstep(-aa, aa, spoke));
        float3 metal = mix(float3(0.16, 0.21, 0.36), float3(0.62, 0.72, 0.92), smoothstep(-0.12, 0.14, p.y - p.x * 0.3));
        metal *= 0.85 + 0.25 * step(0.5, fract(a * 3.82));
        col = mix(col, metal, 1 - smoothstep(-aa * 2, aa * 2, ring));
        float windows = (1 - smoothstep(0.006, 0.014, abs(r - 0.36))) * step(0.62, fract(a * 9.55));
        col += float3(1.0, 0.82, 0.45) * windows * 0.9;
        col += float3(0.35, 0.65, 1.0) * (1 - smoothstep(0.0, 0.008, abs(ring))) * 0.55;
        // tengely és agy
        float axle = segment(p, float2(0, -0.17), float2(0, 0.17)) - 0.012;
        col = mix(col, float3(0.50, 0.60, 0.82), 1 - smoothstep(-aa, aa, axle));
        float hub = length(p * float2(1.0, 1.4)) - 0.075;
        col = mix(col, mix(float3(0.20, 0.27, 0.45), float3(0.72, 0.82, 1.0), smoothstep(-0.05, 0.06, p.y)), 1 - smoothstep(-aa, aa, hub));
        col += float3(0.4, 0.8, 1.0) * exp(-length(p - float2(0, 0.17)) * 90.0);
    }
    // kis hold
    float2 mo = q - float2(1.22, 0.47);
    float md = length(mo);
    if (md < 0.1) {
        float lit = smoothstep(-0.05, 0.06, dot(mo, float2(-0.8, 0.5)));
        float3 moon = float3(0.55, 0.56, 0.66) * (0.7 + 0.5 * natureFbm(mo * 40.0)) * (0.15 + 0.85 * lit);
        col = mix(col, moon, 1 - smoothstep(0.075 - aa, 0.075 + aa, md));
    }
    // óriásbolygó a horizonton
    float2 centre = float2(0.30, -1.02), p = q - centre;
    float radius = 1.36, d = length(p) - radius;
    col += float3(0.25, 0.55, 1.0) * exp(-max(d, 0.0) * 20.0) * 0.70;
    if (d < aa) {
        float2 sph = p / radius;
        float z = sqrt(max(1.0 - dot(sph, sph), 0.0));
        float2 map = float2(atan2(sph.x, z) + t * 0.008, asin(clamp(sph.y, -1.0, 1.0)));
        float land = natureFbm(map * float2(7.0, 11.0)) + 0.35 * natureNoise(map * 40.0) - 0.17;
        float isLand = smoothstep(0.50, 0.54, land);
        float light = smoothstep(-0.25, 0.75, dot(sph, float2(-0.80, 0.45)));
        float3 day = mix(float3(0.035, 0.20, 0.52), float3(0.10, 0.36, 0.30), isLand);
        float clouds = smoothstep(0.55, 0.80, natureFbm(map * float2(5.0, 17.0) + 9.0));
        day = mix(day, float3(0.62, 0.72, 0.90), clouds * 0.65);
        float3 planet = day * (0.14 + 0.86 * light);
        // városfények az éjszakai oldalon
        float2 lg = map * 85.0;
        float2 lc = floor(lg);
        float lamp = hash2(lc + 31.0);
        float cluster = smoothstep(0.42, 0.72, natureNoise(map * 17.0 + 4.0));
        float spot = 1 - smoothstep(0.10, 0.45, length(fract(lg) - 0.5));
        planet += float3(1.0, 0.74, 0.34) * step(0.50, lamp) * spot * cluster * isLand * (1 - light) * (1 - clouds) * 1.2;
        planet += float3(0.20, 0.50, 1.0) * pow(1.0 - z, 2.5) * 0.85;
        col = mix(col, planet, 1 - smoothstep(-aa, aa, d));
    }
    col += float3(0.55, 0.82, 1.0) * (1 - smoothstep(0.0, 0.008, abs(d))) * 0.8;
    return col;
}

static float3 natureSky(int place, float2 q, float2 frag, constant Uniforms& u) {
    if (place == 6) return natureCaveSky(q, u);
    if (place == 7) return natureForestSky(q, u);
    if (place == 8) return natureSeaSky(q, u);
    if (place == 9) return natureCanyonSky(q, u);
    return natureSpaceSky(q, frag, u);
}

/// `s` 24 méterenként ismétlődik, ezért a hosszanti minták periódusa a 24 osztója. A .w a neonrács ereje.
static float4 natureGround(int place, float x, float s, float px, float pz, float detail, constant Uniforms& u) {
    float t = u.misc.x;
    if (place == 6) {
        // töredezett sziklapadló, izzó kristályerekkel
        float big = natureTile(float2(x * 0.5, s * 0.5), 12.0);
        float fine = natureTile(float2(x * 2.0, s * 2.0), 48.0);
        float3 col = float3(0.035, 0.060, 0.11) * (0.55 + 0.95 * big) + float3(0.04, 0.06, 0.10) * (fine - 0.5) * detail;
        float2 g = float2(x / 1.5 + 0.9 * (big - 0.5), s / 1.5 + 0.9 * (natureTile(float2(x * 0.5 + 9.0, s * 0.5), 12.0) - 0.5));
        float2 cell = floor(g), f = fract(g);
        float facet = hash2(float2(cell.x, fmod(cell.y + 16.0, 16.0)));
        float edge = min(min(f.x, 1 - f.x), min(f.y, 1 - f.y));
        col *= 0.7 + 0.6 * facet;
        float3 vein = mix(float3(0.15, 0.75, 1.0), float3(0.55, 0.28, 1.0), smoothstep(0.35, 0.65, natureTile(float2(x * 0.25 + 3.0, s * 0.25), 6.0)));
        float glow = smoothstep(0.55, 0.80, natureTile(float2(x * 0.33 + 17.0, s * 0.5), 12.0));
        col += vein * (1 - smoothstep(0.02, 0.07 + px, edge)) * (0.12 + glow) * 0.95 * detail;
        col += vein * glow * glow * 0.24;
        return float4(col, 0.10);
    }
    if (place == 7) {
        // mohás erdőtalaj világító foltokkal
        float big = natureTile(float2(x * 0.5, s * 0.5), 12.0);
        float blade = natureTile(float2(x * 7.0, s * 3.0), 72.0);
        float3 col = mix(float3(0.030, 0.035, 0.095), float3(0.035, 0.150, 0.125), smoothstep(0.30, 0.75, big));
        col *= 1.0 + 0.8 * (blade - 0.5) * detail;
        float2 g = float2(x, s) * 2.0;
        float2 cell = floor(g);
        float2 key = float2(cell.x, fmod(cell.y, 48.0));
        float r = hash2(key + 3.0);
        if (r > 0.80) {
            float2 at = 0.25 + 0.5 * float2(hash2(key + 5.0), hash2(key + 9.0));
            float d = length(fract(g) - at) * 0.5;
            float3 tint = r > 0.91 ? float3(1.0, 0.35, 0.72) : float3(0.30, 1.0, 0.62);
            float shine = 0.8 + 0.2 * sin(t * 1.1 + r * 80.0);
            col += tint * (exp(-d * d / 0.0022) * 0.75 + exp(-d * 9.0) * 0.12) * shine * mix(0.3, 1.0, detail);
        }
        // a nap visszfénye
        col += float3(0.30, 0.07, 0.20) * exp(-abs(x) * 0.22) * 0.30;
        return float4(col, 0.08);
    }
    if (place == 8) {
        // homok fodrokkal és fénytörés-hálóval
        float big = natureTile(float2(x * 0.5, s * 0.5), 12.0);
        float grain = natureTile(float2(x * 6.0, s * 6.0), 144.0);
        float3 col = mix(float3(0.11, 0.30, 0.34), float3(0.30, 0.45, 0.40), big);
        col *= 1.0 + 0.30 * (grain - 0.5) * detail;
        col *= 1.0 + 0.10 * sin(s * 6.2831853 * 1.0 + x * 1.3 + 3.0 * big) * detail;
        float k = 6.2831853 / 24.0;
        float2 w = float2(x * 1.9 + 1.4 * sin(s * k * 5.0 + t * 0.6) + 0.6 * sin(s * k * 9.0 - x + t * 0.4),
                          s * k * 7.0 + 1.3 * sin(x * 1.3 - t * 0.5) + 0.7 * sin(x * 2.9 + s * k * 3.0 + t * 0.3));
        float web = min(abs(sin(w.x)), abs(sin(w.y)));
        float web2 = min(abs(sin((w.x + w.y) * 0.62 + 1.0)), abs(sin((w.x - w.y) * 0.55)));
        float caustic = pow(1 - web, 7.0) + 0.6 * pow(1 - web2, 8.0);
        col += float3(0.30, 0.75, 0.66) * caustic * 0.26 * (0.35 + 0.65 * detail);
        return float4(col, 0.04);
    }
    if (place == 9) {
        // homokdűnék: éles gerinc, egyik oldalon árnyék
        float k = 6.2831853 / 24.0;
        float wave = fract((s + 2.6 * sin(x * 0.55) + x * 1.4) / 8.0 + 0.12 * sin(s * k * 2.0 + x * 0.3));
        float lit = wave < 0.72 ? smoothstep(0.0, 0.72, wave) : 1 - smoothstep(0.72, 0.76 + pz * 0.1, wave);
        float big = natureTile(float2(x * 0.33, s * 0.5), 12.0);
        float3 col = mix(float3(0.24, 0.075, 0.13), float3(0.66, 0.30, 0.15), lit);
        col *= 0.82 + 0.36 * big;
        float ripple = sin((s + 0.25 * sin(x * 2.2) + x * 0.3) * k * 36.0);
        col *= 1.0 + 0.10 * ripple * detail * detail;
        float ridge_ = 1 - smoothstep(0.0, 0.015 + pz * 0.12, abs(wave - 0.73));
        col += float3(0.35, 0.18, 0.08) * ridge_ * detail;
        float grain = natureTile(float2(x * 7.0, s * 7.0), 168.0);
        col *= 1.0 + 0.22 * (grain - 0.5) * detail;
        return float4(col, 0.05);
    }
    // fémfedélzet: lemezek, illesztések, szegecsek és halvány fénycsíkok
    float2 g = float2((x + 1.0) / 2.0, s / 3.0);
    float2 cell = floor(g);
    g.y += 0.5 * fmod(abs(cell.x), 2.0);
    cell = floor(g);
    float2 f = fract(g);
    float2 key = float2(cell.x, fmod(cell.y, 8.0));
    float r = hash2(key + 7.0);
    float3 col = float3(0.070, 0.090, 0.145) * (0.75 + 0.55 * r);
    col *= 0.90 + 0.20 * f.y + 0.14 * (natureTile(float2(x * 14.0, s * 1.0), 24.0) - 0.5) * detail;
    float2 e = min(f, 1 - f) * float2(2.0, 3.0);
    col *= 1 - 0.65 * (1 - smoothstep(0.035, 0.035 + max(px, pz), min(e.x, e.y))) * (0.3 + 0.7 * detail);
    col += float3(0.10, 0.17, 0.30) * (1 - smoothstep(0.0, 0.02 + pz, abs(e.y - 0.10))) * detail;
    float rivet = length(e - 0.22);
    col += float3(0.30, 0.38, 0.55) * (1 - smoothstep(0.035, 0.065, rivet)) * detail;
    if (r > 0.80) {
        // szellőzőrács
        float slot = step(0.5, fract(f.y * 12.0)) * step(abs(f.x - 0.5), 0.28) * step(abs(f.y - 0.5), 0.25);
        col = mix(col, float3(0.015, 0.020, 0.040), slot * detail);
    } else if (r < 0.14) {
        float strip = (1 - smoothstep(0.03, 0.05 + px, abs(f.x - 0.5) * 2.0)) * step(abs(f.y - 0.5), 0.32);
        col += float3(0.25, 0.60, 1.0) * strip * 0.8;
    }
    // a bolygó kék visszfénye
    col += float3(0.02, 0.07, 0.17) * exp(-abs(x - 3.0) * 0.14);
    return float4(col, 0.10);
}
"""
