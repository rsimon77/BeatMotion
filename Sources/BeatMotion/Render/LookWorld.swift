import BeatCore
import Foundation
import simd

/// Melyik világban járunk. Videókép nélkül a seed körútja; videóképpel minden szakaszra az első megjelenéskor
/// a kép akkori jellemző színéhez illő helyszín, kicsit a videó színére hangolva. Szakaszon belül nem változik.
struct WorldPicker {
    private struct Choice {
        var place: World.Place
        var colour: SongLook.Sample?
    }

    /// Ennyi utóbbi helyszín nem jöhet újra.
    private static let memory = 3

    private var seed: UInt64?
    private var look: SongLook?
    private var chosen: [Int: Choice] = [:]

    mutating func world(for scene: SceneState, leg: Int) -> World {
        let legSeed = scene.seed &+ UInt64(leg) &* 7_919
        let plain = scene.place.map { World(place: $0, seed: legSeed, sound: scene.sound) }
            ?? World(seed: scene.seed, sound: scene.sound, isWinter: scene.isWinter, leg: leg)
        guard let look = scene.look, !scene.isWinter else { return plain }
        if seed != scene.seed || self.look != look {
            seed = scene.seed
            self.look = look
            chosen = [:]
        }
        let choice: Choice
        if let known = chosen[leg] {
            choice = known
        } else {
            let colour = look.typical(at: scene.songTime)
            let recent = chosen.keys.filter { $0 < leg }.sorted().suffix(Self.memory).compactMap { chosen[$0]?.place }
            var place = scene.place ?? plain.place
            if scene.place == nil, colour != nil || recent.last == place {
                place = Self.place(for: colour, seed: legSeed, sound: scene.sound, avoiding: recent)
            }
            choice = Choice(place: place, colour: colour)
            chosen[leg] = choice
        }
        var world = World(place: choice.place, seed: legSeed, sound: scene.sound, leg: leg)
        if let colour = choice.colour { world.palette = Self.tinted(world.palette, towards: colour) }
        return world
    }

    /// Súlyozott sorsolás: minél közelebb a helyszín színvilága a videóéhoz, annál esélyesebb.
    private static func place(for colour: SongLook.Sample?, seed: UInt64, sound: SoundProfile,
                              avoiding recent: [World.Place]) -> World.Place {
        let places = World.Place.allCases.filter { !recent.contains($0) }
        let weights = places.map { place -> Double in
            guard let colour else { return 1 }
            let palette = World(place: place, seed: seed, sound: sound).palette
            let theirs = chroma((palette.skyLow + palette.glow + palette.sunBottom) / 3)
            let ours = chroma(rgb(colour))
            let lengths = length(theirs) * length(ours)
            let likeness = lengths > 0 ? Double((theirs * ours).sum() / lengths) : 0
            return exp(3 * likeness * strength(colour))
        }
        var rng = SplitMix64(seed: seed &+ 0x100C)
        var roll = Double(rng.next() >> 11) * 0x1p-53 * weights.reduce(0, +)
        for (place, weight) in zip(places, weights) {
            roll -= weight
            if roll < 0 { return place }
        }
        return places[places.count - 1]
    }

    /// Az ég és a fények kicsit a videó színe felé; a fényerő marad, szürke videónál nem változik semmi.
    static func tinted(_ palette: World.Palette, towards colour: SongLook.Sample) -> World.Palette {
        let base = rgb(colour), grey = SIMD3<Float>(repeating: luminance(base))
        let vivid = simd_max(grey + (base - grey) * 1.6, .zero)
        let amount = Float(strength(colour))
        func tint(_ c: SIMD3<Float>, _ share: Float) -> SIMD3<Float> {
            let target = simd_min(vivid * (luminance(c) / max(0.05, luminance(vivid))), .one)
            return c + (target - c) * (share * amount)
        }
        var result = palette
        result.skyTop = tint(palette.skyTop, 0.25)
        result.skyLow = tint(palette.skyLow, 0.25)
        result.glow = tint(palette.glow, 0.2)
        result.sunTop = tint(palette.sunTop, 0.12)
        result.sunBottom = tint(palette.sunBottom, 0.12)
        return result
    }

    private static func rgb(_ c: SongLook.Sample) -> SIMD3<Float> { [Float(c.red), Float(c.green), Float(c.blue)] }
    private static func luminance(_ c: SIMD3<Float>) -> Float { 0.2126 * c.x + 0.7152 * c.y + 0.0722 * c.z }
    private static func chroma(_ c: SIMD3<Float>) -> SIMD3<Float> { c - SIMD3(repeating: c.sum() / 3) }
    private static func length(_ c: SIMD3<Float>) -> Float { (c * c).sum().squareRoot() }
    /// 0 = szürke kép, 1 = határozott szín.
    private static func strength(_ c: SongLook.Sample) -> Double { min(1, Double(length(chroma(rgb(c)))) / 0.15) }
}
