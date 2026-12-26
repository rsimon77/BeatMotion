import BeatCore
import Foundation
import simd
import SolidKit

/// Az ablakok mögötti szobák; a sorszámuk egyezik a játékszabályokéval.
package enum RoomKind: Int, CaseIterable, Sendable {
    case bakery, livingRoom, aquarium, toyShop, museum, rehearsal

    var title: String {
        switch self {
        case .bakery: "Cukrászda"
        case .livingRoom: "Nappali"
        case .aquarium: "Akvárium"
        case .toyShop: "Játékbolt"
        case .museum: "Múzeum"
        case .rehearsal: "Próbaterem"
        }
    }

    var room: any Room.Type {
        switch self {
        case .bakery: Bakery.self
        case .livingRoom: LivingRoom.self
        case .aquarium: Aquarium.self
        case .toyShop: ToyShop.self
        case .museum: Museum.self
        case .rehearsal: Rehearsal.self
        }
    }
}

/// Mi történik most: a szoba képe csak ebből számolódik, emlékezete nincs.
struct RoomMoment {
    var time: Double
    /// Ahová a lakók néznek: a mosó kéz helye az üvegen (z = 0), simán mozogva; kéz nélkül középen áll.
    var focus: V3 = [0, 1.3, 0]
    /// 0…1, mennyire figyelik a kezet; simán változik.
    var attention: Float = 0
    /// 0…1, az elkészült ablak ünneplése.
    var party: Float = 0
    /// „Mozgás csökkentése”.
    var isCalm = false
}

/// A szoba fényei. A falak színe a fényes tárgyak tükörképéhez kell.
struct RoomLook {
    struct Light {
        var place: V3
        var color: V3
        /// Eddig ér el (m).
        var reach: Float
    }

    var wall: V3
    var floor: V3
    /// Árnyékot vető mennyezeti lámpa.
    var lamp: V3 = [0, 3.0, -2.2]
    var lampColor: V3 = [1, 0.78, 0.52]
    /// Legfeljebb négy árnyéktalan fény.
    var lights: [Light] = []
    /// A levegő vagy a víz színe és sűrűsége (1/m).
    var fog: V3 = [1, 1, 1]
    var fogDensity: Float = 0
    /// 1: a vízfelszín hullámzó fényhálója.
    var caustics: Float = 0
}

/// A szoba belseje: x −4,2…4,2, y 0…3,2, z −0,2…−4,8; az üveg a z = 0 síkban van.
protocol Room {
    static var look: RoomLook { get }
    static func parts() -> [SolidPart]
    static func pose(_ moment: RoomMoment) -> [SolidInstance]
}

/// Falak, padló, mennyezet; közös alap a szobákhoz.
extension SolidMesh {
    mutating func shell(wall: Paint, floor: Paint, ceiling: Paint = Paint(0xF4EEE4, rough: 0.95), skirting: Paint? = Paint(0xF2EDE4, rough: 0.5)) {
        box([0, -0.05, -2.5], [9, 0.1, 5.2], floor, round: 0.001)
        box([0, 3.25, -2.5], [9, 0.1, 5.2], ceiling, round: 0.001)
        box([0, 1.6, -4.95], [9, 3.4, 0.1], wall, round: 0.001)
        for side in [Float(-1), 1] { box([side * 4.35, 1.6, -2.5], [0.1, 3.4, 5.2], wall, round: 0.001) }
        guard let skirting else { return }
        box([0, 0.07, -4.88], [8.7, 0.14, 0.04], skirting)
        for side in [Float(-1), 1] { box([side * 4.28, 0.07, -2.5], [0.04, 0.14, 4.9], skirting) }
    }
}
