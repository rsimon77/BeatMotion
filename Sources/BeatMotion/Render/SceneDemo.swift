import BeatCore
import Foundation

extension SceneState {
    /// Determinisztikus bemutató 120 BPM-en: a kezdőlap élő háttere és a pillanatképek alapja.
    static func demo(time: Double, playerCount: Int = 2, seed: UInt64 = 1,
                     sound: SoundProfile = .neutral, isWinter: Bool = false) -> SceneState {
        let spacing = 1.0
        // az oldallépést a hosszú falak váltják fel
        let moves: [Move] = [.stompLeft, .stompRight, .star, .hop, .punchLeft, .kickRight, .jump,
                             .kneeLeft, .stompRight, .stompLeft, .clapUp, .squatUp, .widePunchRight, .armsOut, .jumpUp]
        let holds = demoHolds(upTo: time + 6).filter { $0.end > time - 2 }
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
                var move = moves[(k + shift) % moves.count]
                // hosszú akadály alatt csak a szabad oldalon van feladat
                if let hold = holds.first(where: { due > $0.start - 0.3 && due < $0.end + 0.3 }) {
                    let free = freeMoves(during: hold.kind)
                    move = free[(k + shift) % free.count]
                }
                return Event(id: k, move: move, time: due, beat: due * 2, outcome: outcome,
                             isFunny: (k + lane) % 5 == 2)
            }
            let current = events.min { abs($0.time - time) < abs($1.time - time) }!
            let weight = max(0, min(1, (0.6 - abs(current.time - time)) / 0.35))
            let active = holds.first { time > $0.start - 0.5 && time < $0.end }
            let pose = demoPose(time: time, move: current.move, weight: weight, lane: lane)
            let shown = active.map { hold in
                var hold = hold
                hold.isGood = time > hold.start + 0.35
                return (hold, stand(pose, during: hold.kind, lane: lane))
            }
            return Player(id: id,
                          holds: holds.map { hold in hold.id == shown?.0.id ? shown!.0 : hold },
                          events: events,
                          pose: shown?.1 ?? pose,
                          combo: max(0, Int((time - 1) / spacing)),
                          offset: shown.map { offset(during: $0.0.kind) } ?? 0)
        }
        var scene = SceneState(songTime: time, beat: time * 2, players: players, seed: seed, sound: sound, isWinter: isWinter)
        // pergő a 2. és 4. ütésen
        let snares = (-1...1).map { SectionFollower.Hit(time: time.rounded(.down) + Double($0) + 0.5, isLow: false, isHigh: true) }
        scene.lights = .at(time: time, grid: BeatGrid(bpm: 120, anchors: [0], confidence: 1), hits: snares,
                           loudness: 0.85, section: scene.section, isCalm: false)
        return scene
    }

    /// A bemutató hosszú akadályai: 8 másodpercenként egy, sosem kétszer fal ugyanazon az oldalon.
    static func demoHolds(upTo time: Double) -> [Hold] {
        let kinds: [HoldKind] = [.wallLeft, .block, .wallRight, .beam, .wallBoth, .stripLeft, .wallLeft, .stripRight, .wallRight]
        guard time >= 4 else { return [] }
        return (0...Int((time - 4) / 8)).map { k in
            let start = 4 + Double(k) * 8, kind = kinds[k % kinds.count]
            return Hold(id: k, kind: kind, start: start, end: start + 3.5, beat: start * 2,
                        isLabelled: k < HoldKind.allCases.count)
        }
    }

    /// Falnál ennyit lép félre a bemutató játékos (törzshosszban, jobbra pozitív).
    static func offset(during kind: HoldKind) -> Double {
        switch kind {
        case .wallLeft: 1
        case .wallRight: -1
        case .wallBoth, .block, .beam, .stripLeft, .stripRight: 0
        }
    }

    /// Hosszú akadály alatt a szabad oldalon kérhető mozdulatok.
    static func freeMoves(during kind: HoldKind) -> [Move] {
        switch kind {
        case .wallLeft: [.stompRight, .punchRight, .rightHandUp]
        case .wallRight: [.stompLeft, .punchLeft, .leftHandUp]
        case .wallBoth: [.clap, .clapUp, .bothHandsUp]
        case .block, .beam: [.clapUp, .bothHandsUp, .armsOut]
        case .stripLeft: [.rightHandUp, .punchRight]
        case .stripRight: [.leftHandUp, .punchLeft]
        }
    }

    /// A bemutató játékos az akadályhoz áll: oldalra lép, terpeszt vesz, leguggol vagy kinyújtja a lábát.
    static func stand(_ pose: BodyPose, during kind: HoldKind, lane: Int) -> BodyPose {
        var pose = pose
        let unit = 0.22 / 0.72
        func move(_ joints: [Joint], _ dx: Double, _ dy: Double = 0) {
            for joint in joints { if let p = pose.points[joint] { pose.points[joint] = p + [dx * unit, dy * unit] } }
        }
        let all = Array(pose.points.keys)
        switch kind {
        case .wallLeft: move(all, 0.55)
        case .wallRight: move(all, -0.55)
        case .wallBoth: break
        case .block:
            move([.leftAnkle], -0.45)
            move([.rightAnkle], 0.45)
        case .beam: move(all.filter { $0 != .leftAnkle && $0 != .rightAnkle }, 0, -0.45)
        case .stripLeft: move([.leftAnkle], -0.45)
        case .stripRight: move([.rightAnkle], 0.45)
        }
        return pose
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

extension SceneState {
    /// Egyetlen hosszú akadály a szabad oldalon érkező feladatokkal, szemrevételezéshez.
    /// - Parameter ahead: ennyi idő múlva ér az eleje a játékoshoz (mp); negatív, ha már mellette jár.
    static func hold(_ kind: HoldKind, ahead: Double, playerCount: Int = 2, length: Double = 3.5,
                     isGood: Bool = false, isLabelled: Bool = true) -> SceneState {
        let start = 20 + ahead, free = freeMoves(during: kind)
        let players = [PlayerID.first, .second].prefix(playerCount).enumerated().map { lane, player in
            let events = (0..<3).map { k in
                let due = start + 0.5 + Double(k) * 1.1
                return Event(id: k + lane * 5 + 1, move: free[k % free.count], time: due, beat: due * 2,
                             outcome: due < 19.9 ? .hit(.great) : .upcoming)
            }
            let pose = demoPose(time: 20, move: free[0], weight: 0, lane: lane)
            return Player(id: player,
                          holds: [Hold(id: 1, kind: kind, start: start, end: start + length, beat: start * 2,
                                       isGood: isGood, isLabelled: isLabelled)],
                          events: events, pose: stand(pose, during: kind, lane: lane), offset: offset(during: kind))
        }
        return SceneState(songTime: 20, beat: 40, players: Array(players), seed: 7, sound: .neutral)
    }
}
