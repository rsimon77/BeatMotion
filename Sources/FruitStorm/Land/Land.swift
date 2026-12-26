import Foundation
import simd
import SolidKit

/// Mi történik most a tájon: a kép csak ebből számolódik, emlékezete nincs.
struct LandMoment {
    var time: Double
    /// 0…1: a vihar ereje, a hullámokkal nő.
    var mood: Float = 0
    /// Amerre az állatok néznek: a repülő gyümölcsök közepe a z = 0 síkban, simán mozogva.
    var focus: V3 = [0, 1.6, 0]
    /// 0…1, mennyire figyelnek rá.
    var attention: Float = 0
    /// „Mozgás csökkentése”.
    var isCalm = false
}

/// Az ég és a fények.
struct LandLook {
    /// Pontfény, legfeljebb négy; `reach` a hatósugara (m).
    struct Light {
        var place: V3, color: V3, reach: Float
    }

    var sun: V3 = [0.4, 0.5, -0.6]
    var sunColor: V3 = [1, 0.9, 0.75]
    var strength: Float = 1
    /// A napkorong sugara radiánban; 0: nem látszik.
    var disc: Float = 0.045
    var zenith: V3 = [0.10, 0.28, 0.75], horizon: V3 = [0.70, 0.82, 0.95]
    var clouds: Float = 0.4, cloudColor: V3 = [1, 1, 1], cloudSpeed: Float = 0.012
    var stars: Float = 0, aurora: Float = 0
    var fog: V3 = [0.75, 0.85, 0.95], fogDensity: Float = 0.004
    /// A távoli táj életlensége (0…3).
    var blur: Float = 1.6
    var wind: Float = 0.05
    var lights: [Light] = []

    /// Két kép között minden folytonosan vált.
    static func mix(_ a: LandLook, _ b: LandLook, _ t: Float) -> LandLook {
        func m(_ x: Float, _ y: Float) -> Float { x + (y - x) * t }
        func m(_ x: V3, _ y: V3) -> V3 { x + (y - x) * t }
        return LandLook(sun: m(a.sun, b.sun), sunColor: m(a.sunColor, b.sunColor), strength: m(a.strength, b.strength), disc: m(a.disc, b.disc),
                        zenith: m(a.zenith, b.zenith), horizon: m(a.horizon, b.horizon), clouds: m(a.clouds, b.clouds), cloudColor: m(a.cloudColor, b.cloudColor),
                        cloudSpeed: a.cloudSpeed, stars: m(a.stars, b.stars), aurora: m(a.aurora, b.aurora), fog: m(a.fog, b.fog), fogDensity: m(a.fogDensity, b.fogDensity),
                        blur: m(a.blur, b.blur), wind: a.wind, lights: a.lights)
    }
}

/// Egy helyszín. A játékosok a z = 0 síkban, a talaj y = 0 szintjén állnak, középen; a szem (0; 1,5; 6)-ban van.
protocol Land {
    /// - Parameter mood: 0…1, a vihar ereje.
    static func look(_ mood: Float) -> LandLook
    /// A 0. a táj álló része.
    static func parts() -> [SolidPart]
    static func pose(_ moment: LandMoment) -> [SolidInstance]
}

extension FruitPlace {
    var land: any Land.Type {
        switch self {
        case .beach: BeachLand.self
        case .waterfall: WaterfallLand.self
        case .orchard: OrchardLand.self
        case .snow: SnowLand.self
        case .moon: MoonLand.self
        }
    }
}
