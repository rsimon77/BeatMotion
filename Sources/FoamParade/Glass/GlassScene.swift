import BeatCore
import FoamCore
import simd
import SolidKit
import SwiftUI

/// Amit az ablak mutat egy pillanatban. A helyek a színpad méterei, az üveg a z = 0 síkban van.
struct GlassScene {
    struct Pane {
        /// Bal alsó sarok és méret.
        var origin: SIMD2<Double>, size: SIMD2<Double>
        /// Rács nélkül az üveg tiszta.
        var glass: FoamCore.Glass?
        /// Az üvegen lévő foltok; a kész (1-es haladású) nem látszik.
        package var stains: [Stain] = []
    }

    var room = RoomKind.livingRoom
    var panes = [Pane(origin: [-1.1, 0.3], size: [2.2, 1.9])]
    /// 0 reggel, 1 dél, 2 aranyló délután, 3 este.
    var daylight = 0.6
    /// A mosó kéz helye az üvegen; a szoba lakói ezt követik.
    var hand: SIMD2<Double>?
    /// A játékosok átlagos helye: ha oldalra lépnek, a szobába más szögből látunk be.
    var viewpoint = 0.0
    var party = 0.0
    /// Szobaváltás: `curtain` 1-re nő, a hab ellepi az üveget; utána `wipe` 1-re nő, a lehúzó elviszi.
    var curtain = 0.0, wipe = 0.0
    /// Ennyi méter magas, illetve legalább ennyi széles a kép.
    var tall = 3.2, wide = 4.2
    /// Az üveg előtt mozgó szerszámok, színpadi méterekben.
    package var tools: [ToolLook] = []
    /// Ennyi méterrel látszik lejjebb a ház (emelkedés); ami az állványhoz tartozik, a helyén marad.
    var lift = 0.0
    /// Az állvány köteleinek kilengése (rad), szélben.
    var sway = 0.0
    var pigeon: PigeonLook?
    var pedals: [PedalLook] = []

    /// Két ablaknál a szobából a falköz kimarad, különben a középen zajló jelenetek nem látszanának.
    /// Az üveg pontjához a mögötte látható szobarész síkbeli helyét adja.
    func inward(_ p: SIMD2<Double>) -> SIMD2<Double> {
        guard panes.count > 1 else { return p }
        let left = panes[0].origin.x + panes[0].size.x, right = panes[1].origin.x, half = (right - left) / 2
        return [p.x + (p.x < left + half ? half : -half), p.y]
    }
}

/// Egy szerszám egy pillanatban, ahogyan a rajz látja.
package struct ToolLook {
    package enum Kind: Sendable, CaseIterable { case sponge, squeegee, brush, wideSqueegee }

    package var kind: Kind
    /// A közepe és az él iránya a színpadon.
    package var blade: Blade
    /// m/s; ebből dől és nyomódik össze a szivacs, és hajlik a gumi.
    package var velocity: SIMD2<Double>
    /// A mosott sáv szélessége (m).
    package var width: Double
    /// Hamis, ha elemelkedett az üvegtől.
    package var isTouching: Bool

    package init(kind: Kind, blade: Blade, velocity: SIMD2<Double>, width: Double, isTouching: Bool) {
        self.kind = kind
        self.blade = blade
        self.velocity = velocity
        self.width = width
        self.isTouching = isTouching
    }
}

/// A párkányra szálló galamb egy pillanatban.
struct PigeonLook {
    /// A teste közepe.
    var place: SIMD2<Double>
    /// Ennyi mp-e érkezett, illetve indult el.
    var age: Double
    var leaving: Double?
    /// Elhessegették: ijedten repül el, és nem hagy pöttyöt.
    var chased = false
}

/// Padlópedál az állványon, y = 0,10-nél, 0,22 m fél szélességgel.
struct PedalLook {
    var x: Double
    /// 0…1.
    var press: Double
    var glow: Double
}

/// A színpad métereiből képernyőpontok.
struct FoamViewport {
    /// Ennyi látszik a padló alatt (m).
    static let below = 0.36
    let size: CGSize
    let scale: Double

    init(_ size: CGSize, tall: Double = 3.2, wide: Double = 4.2) {
        self.size = size
        scale = min(size.height / tall, size.width / wide)
    }

    func point(_ p: SIMD2<Double>) -> CGPoint { CGPoint(x: size.width / 2 + p.x * scale, y: size.height - (p.y + Self.below) * scale) }
}

/// Napszakok: a kulcsképek között minden folytonosan vált.
struct Daylight {
    var direction: V3, sun: V3, strength: Float, sky: V3, horizon: V3, lamp: Float

    private static let keys = [
        Daylight(direction: [-0.62, 0.50, 0.85], sun: [1.0, 0.80, 0.58], strength: 0.85, sky: [0.30, 0.52, 0.92], horizon: [0.95, 0.80, 0.66], lamp: 0.25),
        Daylight(direction: [-0.38, 0.78, 0.80], sun: [1.0, 0.94, 0.84], strength: 1.0, sky: [0.24, 0.50, 1.0], horizon: [0.72, 0.86, 1.0], lamp: 0.15),
        Daylight(direction: [0.60, 0.36, 0.85], sun: [1.0, 0.60, 0.28], strength: 0.95, sky: [0.34, 0.40, 0.72], horizon: [1.0, 0.62, 0.34], lamp: 0.45),
        Daylight(direction: [0.70, 0.25, 0.85], sun: [0.35, 0.45, 0.85], strength: 0.06, sky: [0.025, 0.040, 0.115], horizon: [0.17, 0.12, 0.22], lamp: 1.0),
    ]

    static func at(_ value: Double) -> Daylight {
        let v = Float(min(3, max(0, value))), i = min(2, Int(v)), t = ease(0, 1, v - Float(i)), a = keys[i], b = keys[i + 1]
        return Daylight(direction: normalize(a.direction + (b.direction - a.direction) * t), sun: a.sun + (b.sun - a.sun) * t,
                        strength: a.strength + (b.strength - a.strength) * t, sky: a.sky + (b.sky - a.sky) * t,
                        horizon: a.horizon + (b.horizon - a.horizon) * t, lamp: a.lamp + (b.lamp - a.lamp) * t)
    }
}
