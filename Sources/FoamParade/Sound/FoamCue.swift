/// Egyszeri jelzések.
package enum FoamCue: CaseIterable, Sendable { case pedal, stain, peel, web, pigeon, wind, bubble, foamed, wiped, bigPull, rise, finish }

/// Folyamatos hangok; a hangerejük a kéz sebességét követi.
package enum FoamLoop: CaseIterable, Sendable {
    case sponge, squeak, water

    /// 0,1 m/s alatt csend, 1,2 m/s-nál teljes, közte egyenletes.
    package static func level(speed: Double) -> Float {
        guard speed > 0.1 else { return 0 }
        return Float(min(1, (speed - 0.1) / 1.1))
    }
}
