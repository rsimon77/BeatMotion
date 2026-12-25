import BeatCore
import Foundation

/// Hangfaltornyok az út két oldalán: ütemre kilökő membrán, fénygyűrű, lámpák és hangszínoszlopok.
extension NeonComposer {
    private static let towerSpacing = 24.0
    /// Fél szélesség és a szekrény teteje (m); a hangszínoszlopokkal 3,2 m magas.
    private static let halfWidth: Float = 0.56, cabinetTop: Float = 2.6

    /// A látható tornyok mélysége, távolról közelre; a díszlet két helye közé esnek.
    func boomboxDepths(_ scene: SceneState) -> [Float] {
        let spacing = Self.towerSpacing
        let ahead = scene.road.travel(at: scene.songTime) - 3 - Double(Highway.hitZ)
        let offset = Float(ahead - (ahead / spacing).rounded(.down) * spacing)
        return stride(from: 2, through: 0, by: -1).map { Float($0) * Float(spacing) - offset }.filter { $0 > 2 && $0 < 60 }
    }

    /// Telített piros ne villanjon: a vöröses színt a narancs felé húzza.
    private static func gentle(_ c: SIMD3<Float>) -> SIMD3<Float> { [c.x, max(c.y, c.x * 0.55), max(c.z, c.x * 0.3)] }

    private static func mix(_ a: SIMD3<Float>, _ b: SIMD3<Float>, _ t: Float) -> SIMD3<Float> { a + (b - a) * t }

    mutating func boombox(_ z: Float, edge: Float, palette: World.Palette, scene: SceneState) {
        let fade = smooth((60 - z) / 18) * smooth((z - 2) / 2)
        guard fade > 0.004 else { return }
        let lights = scene.lights
        // „mozgás csökkentésénél” csak a fény változik
        let move = scene.isCalm ? 0 : Float(lights.kick)
        let kick = Float(lights.kick), snare = Float(lights.snare)
        let night = NeonPalette.night, white = SIMD3<Float>(repeating: 1)
        let body = Self.mix(night, palette.silhouette, 0.55)
        let sideColour = Self.mix(night, palette.silhouette, 0.25)
        let trim = Self.gentle(Self.mix(palette.glow, palette.grid, 0.35))
        let accent = Self.gentle(palette.sunBottom), light = Self.gentle(palette.sunTop)
        let w = Self.halfWidth, top = Self.cabinetTop
        // az ütés óta eltelt idő (közelítőleg): a gyűrű az ütés pillanatában indul kifelé
        let phase = scene.beat - scene.beat.rounded(.down)
        let age = Float((phase < 0.8 ? phase : 0) * 0.5)
        let spread = scene.isCalm ? 0 : smooth(age / 0.22)

        for side: Float in [-1, 1] {
            let centre = side * (edge + 0.22 + w)
            func p(_ dx: Float, _ y: Float, _ dz: Float = 0) -> SIMD3<Float> { [centre + side * dx, y, z + dz] }
            func solid(_ a: SIMD3<Float>, _ b: SIMD3<Float>, _ r: Float, _ c: SIMD3<Float>) {
                line(a, b, r, c, alpha: fade, glow: 0)
            }
            func disc(_ y: Float, _ r: Float, _ c: SIMD3<Float>, dz: Float = 0) { solid(p(0, y, dz), p(0, y, dz), r, c) }
            /// Lekerekített sarkú, tömör téglalap.
            func slab(_ half: Float, _ low: Float, _ high: Float, _ c: SIMD3<Float>) {
                let r: Float = 0.13, columns = 14
                for k in 0...columns {
                    let dx = -(half - r) + 2 * (half - r) * Float(k) / Float(columns)
                    solid(p(dx, low + r), p(dx, high - r), r, c)
                }
            }

            // az út felőli oldallap adja a mélységet
            for k in 0...20 {
                let y = 0.14 + (top - 0.28) * Float(k) / 20
                solid(p(-w + 0.06, y), p(-w + 0.06, y, 0.75), 0.14, sideColour)
            }
            slab(w + 0.05, 0, top + 0.05, trim)
            slab(w - 0.01, 0.06, top - 0.01, body)

            // két membrán: ütésre előre lökődik és megnő
            for (y, r) in [(Float(0.68), Float(0.44)), (1.68, 0.34)] {
                let push = -0.3 * move
                disc(y, r + 0.05, trim)
                disc(y, r, night)
                disc(y, r * (0.76 + 0.14 * move), Self.mix(body, accent, 0.55 + 0.2 * kick), dz: push * 0.4)
                disc(y, r * (0.48 + 0.12 * move), Self.mix(night, accent, 0.3), dz: push * 0.7)
                disc(y, r * (0.24 + 0.14 * move), Self.mix(trim, white, 0.5 * kick), dz: push)
                if move > 0.01 {
                    let radius = r * (1.2 + 0.45 * spread)
                    let ring: [SIMD3<Float>] = (0...32).map { k in
                        let a = Float(k) / 32 * 2 * .pi
                        return p(cos(a) * radius, y + sin(a) * radius, push * 0.5)
                    }
                    polyline(ring, 0.022, Self.mix(light, white, 0.3), alpha: fade * kick, glow: 0.35)
                }
            }

            // pergőlámpák
            for dx: Float in [-0.3, 0, 0.3] {
                solid(p(dx, 2.3), p(dx, 2.3), 0.1, night)
                line(p(dx, 2.3), p(dx, 2.3), 0.065 + 0.02 * snare, Self.mix(Self.mix(night, light, 0.35), white, snare),
                     alpha: fade, glow: 0.7 * snare)
            }

            // hangszínoszlopok a tetőn
            let first = side < 0 ? 0 : 4
            for k in 0..<4 {
                let level = Float(lights.levels[first + (side < 0 ? k : 3 - k)])
                let dx = -0.39 + 0.26 * Float(k)
                let colour = Self.mix(accent, light, Float(k) / 3)
                let high = top + 0.14 + 0.42 * level
                solid(p(dx, top + 0.14), p(dx, high), 0.085, colour)
                line(p(dx, high + 0.02), p(dx, high + 0.02), 0.05, Self.mix(colour, white, 0.5), alpha: fade, glow: 0.3 * level)
            }
        }
    }

    /// Csúcspontnál ütemenként egyszer egy fény fut végig az út szélén, előre.
    mutating func edgeWave(edge: Float, palette: World.Palette, lights: BeatLights) {
        let wave = Float(lights.wave)
        guard wave > 0 else { return }
        let strength = sin(wave * .pi)
        let start = 4 + 40 * wave
        let colour = Self.gentle(Self.mix(palette.sunTop, palette.glow, 0.4))
        for side: Float in [-1, 1] {
            let x = side * (edge + 0.08)
            line([x, 0.08, start], [x, 0.08, start + 6], 0.09, colour, alpha: strength, glow: 0.8)
        }
    }
}
