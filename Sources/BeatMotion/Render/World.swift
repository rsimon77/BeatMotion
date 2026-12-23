import BeatCore
import Foundation

/// Egy zene látványvilága. Teljesen a seedből és a hangzásból következik.
struct World: Equatable {
    // Az esetek sorrendje egyezik az árnyaló sorszámaival.
    enum Celestial: Int, CaseIterable { case stripedSun, ringedPlanet, twinMoons, wireSphere, portalRings }
    enum Horizon: Int, CaseIterable { case skyline, mountains, pyramids, palms, prisms, domes }
    enum RoadStyle: Int, CaseIterable { case lines, checker, chevrons, waves, diamonds }
    enum SkyExtra: Int, CaseIterable { case comets, aurora, lasers, ceiling }
    enum Roadside: Int, CaseIterable { case pylons, arches, rings, crystals }
    /// Az akadályok csíkozása.
    enum Pattern: Int, CaseIterable { case diagonal, waves, chevrons, checker, sunburst }

    /// Összehangolt neon-retro színsor, a melegtől a hideg felé.
    struct Palette: Equatable {
        var name: String
        var skyTop, skyLow, glow, sunTop, sunBottom, grid, silhouette: SIMD3<Float>

        init(_ name: String, _ hex: [UInt32]) {
            func rgb(_ v: UInt32) -> SIMD3<Float> {
                SIMD3(Float(v >> 16 & 255), Float(v >> 8 & 255), Float(v & 255)) / 255
            }
            self.name = name
            skyTop = rgb(hex[0]); skyLow = rgb(hex[1]); glow = rgb(hex[2]); sunTop = rgb(hex[3])
            sunBottom = rgb(hex[4]); grid = rgb(hex[5]); silhouette = rgb(hex[6])
        }

        static let all: [Palette] = [
            Palette("outrun", [0x1A0418, 0x560C30, 0xFF5A1F, 0xFFC23C, 0xFF1F5A, 0xFF3B45, 0x22071A]),
            Palette("borostyán", [0x120A14, 0x46200F, 0xFF9F1C, 0xFFF3B0, 0xE8590C, 0xF77F00, 0x1C0D12]),
            Palette("80-as naplemente", [0x120833, 0x3A1660, 0xFF4D8D, 0xFFD45E, 0xFF3D7F, 0x8A4DF2, 0x170A30]),
            Palette("miami", [0x08203F, 0x14707F, 0xFF7A8A, 0xFFE29A, 0xFF5FA2, 0x22D3C5, 0x0A2038]),
            Palette("vaporwave", [0x2A1852, 0x7446AE, 0xFF9BE0, 0xB8FFF1, 0xFF8AD8, 0xFF7BD5, 0x2D1856]),
            Palette("ultraibolya", [0x07041F, 0x24107A, 0x6C63FF, 0xE0E7FF, 0x5B3BFF, 0x4D6BFF, 0x0C0730]),
            Palette("árkád", [0x040924, 0x0B2E70, 0x12D6FF, 0x7CF6FF, 0xFF2BD6, 0x1FA8FF, 0x07143A]),
            Palette("lézer", [0x02090C, 0x083024, 0x39FF7A, 0xD8FF5E, 0x8A2BFF, 0x2BE06A, 0x04140F]),
        ]
    }

    var palette: Palette
    var celestial: Celestial
    var horizon: Horizon
    var road: RoadStyle
    var skyExtra: SkyExtra
    var roadside: Roadside
    var pattern: Pattern
    var sound: SoundProfile
    /// 0…1, az árnyaló apró véletlenjeihez.
    var variation: Float
    var sunOffset: Float

    /// Az út menti tárgyak távolsága méterben: két vagy négy ütem, így ütésre suhannak el.
    var roadsideSpacing: Double { Road.metresPerBeat * (sound.energy > 0.35 ? 2 : 4) }
    /// A távoli útszakasz legnagyobb oldalkilengése méterben.
    var curve: Double { 0.5 + 3.2 * sound.energy }

    init(seed: UInt64, sound: SoundProfile) {
        var rng = SplitMix64(seed: seed)
        func unit() -> Double { Double(rng.next() >> 11) * 0x1p-53 }
        func pick<T>(_ all: [T], weight: (Int) -> Double = { _ in 1 }) -> T {
            let weights = all.indices.map(weight)
            var roll = unit() * weights.reduce(0, +)
            for (i, w) in weights.enumerated() {
                roll -= w
                if roll < 0 { return all[i] }
            }
            return all[all.count - 1]
        }
        self.sound = sound
        // a csillogó hangzás a hidegebb színek felé húz
        let count = Double(Palette.all.count - 1)
        palette = pick(Palette.all) { i in
            let d = Double(i) / count - sound.brightness
            return 0.12 + exp(-d * d / 0.1)
        }
        celestial = pick(Celestial.allCases)
        horizon = pick(Horizon.allCases)
        // ütős zene: szögletes formák, sima zene: kerekek
        let punch = sound.punch
        road = pick(RoadStyle.allCases) { [1, 0.2 + 1.6 * punch, 0.2 + 1.6 * punch, 0.2 + 1.6 * (1 - punch), 1][$0] }
        skyExtra = pick(SkyExtra.allCases)
        roadside = pick(Roadside.allCases)
        pattern = pick(Pattern.allCases) {
            [1, 0.15 + 1.8 * (1 - punch), 0.15 + 1.8 * punch, 0.15 + 1.8 * punch, 0.15 + 1.8 * (1 - punch)][$0]
        }
        variation = Float(unit())
        sunOffset = Float(unit() - 0.5)
    }

    /// Az út oldalkilengése a `z` mélységben. A célvonalnál mindig nulla.
    func bend(songTime: Double) -> Float {
        Float(curve * sin(songTime * (0.12 + 0.2 * sound.energy) + Double(variation) * 6.28))
    }
}
