import BeatCore
import Foundation

extension SceneState {
    /// Determinisztikus bemutató 120 BPM-en: a kezdőlap élő háttere és a pillanatképek alapja.
    static func demo(time: Double, playerCount: Int = 2, seed: UInt64 = 1,
                     sound: SoundProfile = .neutral, isWinter: Bool = false) -> SceneState {
        let spacing = 1.0
        let moves: [Move] = [.stompLeft, .stompRight, .star, .hop, .punchLeft, .stepLeft, .kickRight, .jump,
                             .kneeLeft, .stompRight, .stompLeft, .clapUp, .stepRight, .squatUp, .widePunchRight, .armsOut, .jumpUp]
        let ids: [PlayerID] = [.first, .second]
        let players = ids.prefix(max(1, min(2, playerCount))).enumerated().map { lane, id -> Player in
            let shift = lane * 4
            let first = max(0, Int(((time - 2) / spacing).rounded(.down)))
            let last = max(first, Int(((time + 5) / spacing).rounded(.down)))
            let events = (first...last).map { k -> Event in
                let due = Double(k) * spacing + 1
                var outcome = Event.Outcome.upcoming
                if time >= due + 0.04 {
                    let roll = (k * 7 + lane * 3) % 10
                    outcome = roll == 9 ? .missed : .hit(roll < 4 ? .perfect : roll < 7 ? .great : .good)
                }
                return Event(id: k, move: moves[(k + shift) % moves.count], time: due, beat: due * 2, outcome: outcome,
                             isFunny: (k + lane) % 5 == 2)
            }
            let current = events.min { abs($0.time - time) < abs($1.time - time) }!
            let weight = max(0, min(1, (0.6 - abs(current.time - time)) / 0.35))
            return Player(id: id, events: events,
                          pose: demoPose(time: time, move: current.move, weight: weight, lane: lane),
                          combo: max(0, Int((time - 1) / spacing)))
        }
        var scene = SceneState(songTime: time, beat: time * 2, players: players, seed: seed, sound: sound, isWinter: isWinter)
        // pergő a 2. és 4. ütésen
        let snares = (-1...1).map { SectionFollower.Hit(time: time.rounded(.down) + Double($0) + 0.5, isLow: false, isHigh: true) }
        scene.lights = .at(time: time, grid: BeatGrid(bpm: 120, anchors: [0], confidence: 1), hits: snares,
                           loudness: 0.85, section: scene.section, isCalm: false)
        return scene
    }

    /// Szintetikus testhelyzet: ütemre rugózik, és a soron lévő mozdulatba hajlik.
    static func demoPose(time: Double, move: Move, weight: Double, lane: Int) -> BodyPose {
        let base = NeonFigure.neutral, target = NeonFigure(move)
        let unit = 0.22 / 0.72, centre = 0.6 + Double(lane) * 0.6
        let bounce = 0.04 * abs(sin(time * 2 * .pi))
        func point(_ a: SIMD2<Float>, _ b: SIMD2<Float>, lift: Bool) -> SIMD2<Double> {
            let p = SIMD2<Double>(a) + (SIMD2<Double>(b) - SIMD2<Double>(a)) * weight
            return [centre + p.x * unit, 0.1 + (p.y - (lift ? bounce : 0)) * unit]
        }
        var points: [Joint: SIMD2<Double>] = [:]
        for (joint, a) in base.joints {
            let isFoot = joint == .leftAnkle || joint == .rightAnkle
            points[joint] = point(a, target.joints[joint] ?? a, lift: !isFoot)
        }
        points[.nose] = point(base.head, target.head, lift: true)
        return BodyPose(time: time, points: points)
    }
}

extension SceneState {
    /// Egyetlen mozdulat akadálya adott távolságra, szemrevételezéshez.
    /// - Parameter posed: a játékosok a mozdulatot tartják, látszik a kezük és a lábuk.
    static func obstacle(_ move: Move, ahead: Double, outcome: Event.Outcome = .upcoming, combo: Int = 0,
                         playerCount: Int = 2, isFunny: Bool = false, posed: Bool = false) -> SceneState {
        let id = Move.allCases.firstIndex(of: move)! + 1
        let players = [PlayerID.first, .second].prefix(playerCount).enumerated().map { lane, player in
            Player(id: player,
                   events: [Event(id: id + lane * 5, move: move, time: 20 + ahead, beat: 40 + ahead * 2, outcome: outcome,
                                  isFunny: isFunny),
                            Event(id: id + 100, move: .clap, time: 22 + ahead, beat: 44 + ahead * 2)],
                   pose: posed ? demoPose(time: 20, move: move, weight: 1, lane: lane) : nil,
                   combo: combo)
        }
        return SceneState(songTime: 20, beat: 40, players: Array(players), seed: 7, sound: .neutral)
    }
}
