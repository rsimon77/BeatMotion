import BeatCore
import Foundation

/// Bábu, amely a szabályos testhelyzetekkel végigjátssza a menetet: a teszteknek és a demóvideónak.
public struct FoamPuppet: Sendable {
    /// A suhintás sebessége, ha a játék gyors mozdulatot kér (m/s). A test is vele dől, és a játék a csípőhöz képest mér.
    private static let fast = 4.6
    private static let shoulder = SIMD2(0.19, 0.64), hipWidth = 0.11
    /// Felkar, alkar a tenyérrel; comb, lábszár (m).
    private static let arm = (0.34, 0.38), leg = (0.54, 0.54)
    private static let ankle = 0.06, footSpeed = 2.2, bodySpeed = 1.6

    private let stage: StageMap, space: BodySpace, player: Int, speed: Double
    private let home: Double
    private var hands: [SIMD2<Double>], feet: [SIMD2<Double>], hip: SIMD2<Double>
    private var time: Double?
    /// A söprés útja a két kéznek, és hol tart.
    private var path: [[SIMD2<Double>]] = [], step = 0, stagePlanned: Pane.Stage?
    private var window = -1
    /// Oda-vissza dörzsöléshez, suhintáshoz: hányadik mozdulatnál jár.
    private var strokes = 0, target: SIMD2<Double>?
    private var heldSince: Double?

    public init(stage: StageMap, space: BodySpace, player: Int, speed: Double) {
        self.stage = stage
        self.space = space
        self.player = player
        self.speed = speed
        home = stage.homes[player]
        hip = [home, 1.12]
        hands = [[home - 0.45, 1.2], [home + 0.45, 1.2]]
        feet = [[home - 0.17, Self.ankle], [home + 0.17, Self.ankle]]
    }

    /// A következő testhelyzet a játék mostani állására; `time` a kamera ideje.
    public mutating func pose(for game: FoamGame, time now: Double) -> BodyPose {
        let delta = min(0.1, max(0, now - (time ?? now)))
        time = now
        let pane = game.panes[player]
        if window != game.window || stagePlanned != pane.stage {
            plan(pane, squeegee: pane.stage == .wipe ? game.difficulty.squeegee : game.difficulty.sponge)
            (window, stagePlanned) = (game.window, pane.stage)
        }
        var goals = [SIMD2(home - 0.45, 1.25 + 0.05 * sin(now * 2)), SIMD2(home + 0.45, 1.25 + 0.05 * cos(now * 2))]
        var pace = [speed, speed], foot = feet.indices.map { SIMD2(hip.x + ($0 == 0 ? -0.17 : 0.17), Self.ankle) }, ducks = false

        switch game.phase {
        case .washing:
            if let pigeon = game.pigeon, pigeon.player == player, now.isFinite {
                (goals, pace) = swipe(pigeon.position + [0, 0.1], goals)
            } else if pane.stage == .foam, let stain = pane.stains.first(where: { !$0.isDone }) {
                (goals, pace) = clean(stain, goals, now, delta)
            } else if pane.stage == .foam || pane.stage == .wipe {
                advanceSweep(delta)
                goals = path.map { $0[min(step, $0.count - 1)] }
            } else if let bubble = game.bubbles.first(where: { $0.player == player && !$0.isLow }) {
                goals[bubble.position.x < hip.x ? 0 : 1] = bubble.position
            }
            if pane.wetness == 0, pane.stage == .foam, let pedal = game.pedals[player].first {
                let i = pedal.position.x < home ? 0 : 1
                foot[i] = pedal.position
            } else if let bubble = game.bubbles.first(where: { $0.player == player && $0.isLow }) {
                foot[bubble.position.x < home ? 0 : 1] = bubble.position
            }
            ducks = game.gust != nil
        case .bigPull(let since):
            let isDown = game.time - since > 1.2
            goals = [[home - 0.22, isDown ? 0.72 : 1.95], [home + 0.22, isDown ? 0.72 : 1.95]]
            pace = isDown ? [1.6, 1.6] : [2.4, 2.4]
        case .rising, .finished: break
        }
        for i in 0..<2 {
            hands[i] = Self.toward(hands[i], goals[i], pace[i] * delta)
            feet[i] = Self.toward(feet[i], foot[i], Self.footSpeed * delta)
        }
        follow(delta, ducks: ducks)
        return body(at: now)
    }

    // MARK: Feladatok

    /// Mindkét kéz a saját felét járja be, függőleges sávokban; a párhuzamos út miatt a test középen marad köztük.
    private mutating func plan(_ pane: Pane, squeegee width: Double) {
        let half = pane.glass.size.x / 2, columns = Int((half / (width - 0.07)).rounded(.up)), top = 2.05, bottom = 0.42
        path = [-1.0, 0].map { side in
            let left = home + side * half
            var points: [SIMD2<Double>] = []
            for i in 0...columns {
                let x = left + min(half, (Double(i) + 0.2) * half / Double(columns)), ends = [SIMD2(x, top), SIMD2(x, bottom)]
                points += i % 2 == 0 ? ends : ends.reversed()
            }
            return points
        }
        step = 0
    }

    private mutating func advanceSweep(_ delta: Double) {
        let near = zip(hands, path).allSatisfy { length($0 - $1[min(step, $1.count - 1)]) < 0.02 }
        guard near else { return }
        step += 1
        // Ha a végére ért, és még nem elég, visszafelé is végigjárja.
        if step >= path[0].count {
            path = path.map { $0.reversed() }
            step = 1
        }
    }

    private mutating func clean(_ stain: Stain, _ rest: [SIMD2<Double>], _ now: Double, _ delta: Double) -> ([SIMD2<Double>], [Double]) {
        let i = stain.center.x < home ? 0 : 1
        var goals = rest, pace = [speed, speed]
        switch stain.kind {
        case .web: return swipe(stain.center, rest)
        case .mud, .dropping:
            let ends = [stain.center - [0.17, 0], stain.center + [0.17, 0]]
            if length(hands[i] - ends[strokes % 2]) < 0.02 { strokes += 1 }
            goals[i] = ends[strokes % 2]
        case .sticker:
            if let since = heldSince {
                let pulls = now - since > 0.45
                goals[i] = pulls ? stain.corner + stain.peel * 0.5 : stain.corner
                if now - since > 1.6 { heldSince = nil }
            } else {
                goals[i] = stain.corner
                if length(hands[i] - stain.corner) < 0.02 { heldSince = now }
            }
            pace[i] = max(speed, 1)
        }
        return (goals, pace)
    }

    /// Hátrahúzás, majd gyors mozdulat a célon át.
    private mutating func swipe(_ center: SIMD2<Double>, _ rest: [SIMD2<Double>]) -> ([SIMD2<Double>], [Double]) {
        let i = center.x < home ? 0 : 1, side = i == 0 ? -1.0 : 1
        let ends = [center - [side * 0.42, 0.05], center + [side * 0.12, 0.03]]
        if length(hands[i] - ends[strokes % 2]) < 0.02 { strokes += 1 }
        var goals = rest, pace = [speed, speed]
        goals[i] = ends[strokes % 2]
        pace[i] = strokes % 2 == 1 ? Self.fast : 1.4
        return (goals, pace)
    }

    // MARK: Test

    /// A test oda dől, guggol és lép, ahonnan a kezek és a lábak elérik a céljukat.
    private mutating func follow(_ delta: Double, ducks: Bool) {
        let reach = Self.arm.0 + Self.arm.1 - 0.03
        var aim = SIMD2((hands[0].x + hands[1].x) / 2, 1.12)
        for foot in feet where abs(foot.x - home) > 0.5 { aim.x = home + (foot.x - home) * 0.45 }
        aim.x = min(home + 0.7, max(home - 0.7, aim.x))
        for (i, hand) in hands.enumerated() {
            let side = i == 0 ? -1.0 : 1, across = hand.x - aim.x - side * Self.shoulder.x
            let down = max(0, reach * reach - across * across).squareRoot()
            aim.y = min(aim.y, hand.y + down - Self.shoulder.y)
        }
        if ducks { aim.y = min(aim.y, 0.78) }
        aim.y = max(0.5, aim.y)
        hip = Self.toward(hip, aim, Self.bodySpeed * delta)
    }

    private func body(at now: Double) -> BodyPose {
        var points: [Joint: SIMD2<Double>] = [.root: hip, .neck: hip + [0, 0.72], .nose: hip + [0, 1.0]]
        let sides: [(Double, Joint, Joint, Joint, Joint, Joint, Joint)] = [
            (-1, .leftShoulder, .leftElbow, .leftWrist, .leftHip, .leftKnee, .leftAnkle),
            (1, .rightShoulder, .rightElbow, .rightWrist, .rightHip, .rightKnee, .rightAnkle),
        ]
        for (i, joint) in sides.enumerated() {
            let shoulder = hip + [joint.0 * Self.shoulder.x, Self.shoulder.y], hipJoint = hip + [joint.0 * Self.hipWidth, 0]
            let elbow = Self.bend(shoulder, hands[i], Self.arm.0, Self.arm.1, side: joint.0, down: true)
            points[joint.1] = shoulder
            points[joint.2] = elbow
            // A `Limb.tip` a csuklón túl, az alkar negyedével mér.
            points[joint.3] = elbow + (hands[i] - elbow) / 1.25
            points[joint.4] = hipJoint
            points[joint.5] = Self.bend(hipJoint, feet[i], Self.leg.0, Self.leg.1, side: joint.0, down: false)
            points[joint.6] = feet[i]
        }
        return BodyPose(time: now, points: points.mapValues(image))
    }

    /// A színpad pontja a kamera képén; a csípő helyét a színpad nyújtja, a testet a játékos mérete.
    private func image(_ point: SIMD2<Double>) -> SIMD2<Double> {
        func root(_ x: Double) -> Double { stage.root(of: BodyPose(time: 0, points: [.root: [x, 0]]), player: player)!.x }
        let zero = root(0), center = (hip.x - zero) / (root(1) - zero)
        return space.image([point.x - hip.x + space.figure([center, 0]).x, point.y])
    }

    /// Könyök vagy térd: kifelé hajlik; ha a cél túl messze van, egyenes.
    private static func bend(_ a: SIMD2<Double>, _ b: SIMD2<Double>, _ upper: Double, _ lower: Double, side: Double, down: Bool) -> SIMD2<Double> {
        let way = b - a, long = max(1e-6, length(way)), u = way / long
        guard long < upper + lower else { return a + way * upper / (upper + lower) }
        let along = min(upper, max(-upper, (upper * upper - lower * lower + long * long) / (2 * long)))
        let high = max(0, upper * upper - along * along).squareRoot()
        var out = SIMD2(-u.y, u.x)
        // A könyök kifelé és lefelé, a térd kifelé mutat.
        if (out * (down ? [side * 0.8, -0.6] : [side, 0.2])).sum() < 0 { out = -out }
        return a + u * along + out * high
    }

    private static func toward(_ from: SIMD2<Double>, _ to: SIMD2<Double>, _ step: Double) -> SIMD2<Double> {
        let way = to - from, long = length(way)
        return long <= step ? to : from + way * (step / long)
    }
}
