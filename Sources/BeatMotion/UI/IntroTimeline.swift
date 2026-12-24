import Foundation

/// Az indító intro forgatókönyve: tiszta függvény az időből, így tesztelhető és állóképként is kirajzolható.
struct IntroTimeline: Equatable {
    static let beat = 0.48
    static let duration = 10 * beat
    /// A robbanás: kinyílik az alagút, becsapódik a felirat.
    static let drop = 4 * beat
    static let finalHit = 8 * beat
    /// Innen halványul át a kezdőlapba.
    static let handoff = 9 * beat
    static let words = ["Táncolj!", "Ugorj!", "Nyerj!"]

    struct Word: Equatable {
        var index: Int
        var text: String
        var scale: Double
        var opacity: Double
    }

    /// Középről kifelé suhanó alakzat.
    struct Flyer: Equatable, Identifiable {
        var id: Int
        /// Irány radiánban.
        var angle: Double
        /// 0: a távolpontban, 1: a kép szélén túl.
        var progress: Double
    }

    let time: Double
    var reduceMotion = false

    init(time: Double, reduceMotion: Bool = false) {
        self.time = min(Self.duration, max(0, time))
        self.reduceMotion = reduceMotion
    }

    var isFinished: Bool { time >= Self.duration }
    var beats: Double { time / Self.beat }

    /// A díszlet órája: az alagútban háromszoros sebességgel repülünk.
    var sceneTime: Double { time < Self.drop ? time * 3 : Self.drop * 3 + time - Self.drop }

    /// 1: teljes fényalagút, 0: nyitott világ.
    var tunnel: Double {
        if reduceMotion { return 0 }
        return 1 - Self.ease((time - Self.drop) / 0.55)
    }

    var word: Word? {
        guard !reduceMotion, time >= Self.beat, time < Self.drop else { return nil }
        let index = min(2, Int(beats) - 1)
        let age = time - Double(index + 1) * Self.beat
        // becsapódik, majd az ütés végén a néző felé kirepül
        let leaving = Self.clamp((age - 0.38) / 0.10)
        let scale = 1 + 1.3 * pow(1 - Self.clamp(age / 0.13), 2) + 0.5 * leaving * leaving
        return Word(index: index, text: Self.words[index], scale: scale,
                    opacity: min(Self.clamp(age / 0.05), 1 - leaving))
    }

    var logoOpacity: Double {
        if reduceMotion { return Self.ease(time / 0.8) }
        return Self.clamp((time - Self.drop) / 0.08)
    }

    var logoScale: Double {
        guard !reduceMotion, time >= Self.drop else { return 1 }
        let slam = 1.4 * pow(1 - Self.clamp((time - Self.drop) / 0.18), 2)
        // ütemre lüktet, a záró ütésen nagyobbat
        let since = (time - Self.drop).truncatingRemainder(dividingBy: Self.beat)
        let pulse = time > Self.drop + 0.2 ? 0.045 * exp(-since / 0.09) : 0
        let last = time >= Self.finalHit ? 0.08 * exp(-(time - Self.finalHit) / 0.14) : 0
        return 1 + slam + pulse + last
    }

    var taglineOpacity: Double {
        reduceMotion ? logoOpacity : Self.ease((time - Self.drop - Self.beat / 2) / 0.3)
    }

    /// Az egész felirat halványulása a végén.
    var contentOpacity: Double { 1 - Self.ease((time - Self.handoff) / (Self.duration - Self.handoff - 0.02)) }

    /// A táguló gyűrűk előrehaladása 0…1.
    var rings: [Double] {
        guard !reduceMotion else { return [] }
        return [Self.drop, Self.drop + 0.12, Self.finalHit].compactMap { start in
            let p = (time - start) / 0.8
            return p > 0 && p < 1 ? p : nil
        }
    }

    /// A robbanás szikrái 0…1.
    var sparks: Double? {
        let p = (time - Self.drop) / 1.3
        return !reduceMotion && p > 0 && p < 1 ? p : nil
    }

    var flyers: [Flyer] {
        guard !reduceMotion else { return [] }
        return (0..<26).compactMap { i in
            // a robbanás előtt folyamatosan jönnek, a robbanáskor még egy adag kivágódik
            let start = i < 16 ? Double(i) * 0.105 - 0.25 : Self.drop + Double(i - 16) * 0.016
            let p = (time - start) / (i < 16 ? 0.85 : 1.1)
            guard p > 0, p < 1 else { return nil }
            // aranymetszés szerinti irányok: egyenletesen szétszórva, mindig ugyanúgy
            return Flyer(id: i, angle: Double(i) * 2.399963, progress: p)
        }
    }

    static func clamp(_ x: Double) -> Double { min(1, max(0, x)) }

    static func ease(_ x: Double) -> Double {
        let t = clamp(x)
        return t * t * (3 - 2 * t)
    }
}

/// A kép a hang óráját követi; ha a hang nem szól vagy elakad, a falióra viszi végig.
struct IntroClock {
    private var last = 0.0

    /// - Parameters:
    ///   - wall: az indulás óta eltelt valós idő.
    ///   - audio: a lejátszó ideje, ha éppen szól.
    mutating func time(wall: Double, audio: Double?) -> Double {
        // ennyi késésnél már nem várunk a hangra
        var now = audio ?? wall
        if wall > now + 0.5 { now = wall }
        last = min(IntroTimeline.duration, max(last, now))
        return last
    }
}
