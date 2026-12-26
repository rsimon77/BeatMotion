import Foundation
import simd

// MARK: Időzítés a gegekhez

/// Lágy átmenet 0 és 1 között.
package func ease(_ low: Float, _ high: Float, _ x: Float) -> Float {
    let t = min(1, max(0, (x - low) / (high - low)))
    return t * t * (3 - 2 * t)
}

/// Ismétlődő jelenet: a kezdete óta eltelt idő 0…`every`, `delay` másodperces eltolással.
package func loop(_ time: Double, every: Double, delay: Double = 0) -> Float {
    let t = (time - delay).truncatingRemainder(dividingBy: every)
    return Float(t < 0 ? t + every : t)
}

/// `from`-nál lágyan 1-re nő, `to`-nál vissza 0-ra; mindkettő `soft` ideig tart.
package func during(_ t: Float, _ from: Float, _ to: Float, soft: Float = 0.4) -> Float { ease(from, from + soft, t) * (1 - ease(to - soft, to, t)) }

/// Egyenletes hullám −1…1 között; hosszú futásnál is pontos.
package func swing(_ time: Double, _ period: Double, _ shift: Double = 0) -> Float { Float(sin((time / period + shift).truncatingRemainder(dividingBy: 1) * 2 * .pi)) }

/// A forgatás, amely a +z irányt a `from` pontból a `to` felé fordítja, legfeljebb `limit` radiánnal.
package func aim(from: V3, to: V3, limit: Float = 1.1) -> simd_float4x4 {
    let d = to - from, side = atan2(d.x, d.z), up = atan2(d.y, max(0.01, (d.x * d.x + d.z * d.z).squareRoot()))
    return turnY(min(limit, max(-limit, side))) * turnX(-min(limit * 0.7, max(-limit * 0.7, up)))
}

/// A lefelé (−y) álló végtagot a `way` irányba fordítja.
package func reach(_ way: V3) -> simd_float4x4 { simd_float4x4(simd_quatf(from: [0, -1, 0], to: normalize(way))) }

/// Két hely között ívben; `lift` a csúcs magassága a két végpont egyenese fölött.
package func arc(_ a: V3, _ b: V3, _ t: Float, lift: Float) -> V3 { a + (b - a) * t + [0, 4 * t * (1 - t) * lift, 0] }
