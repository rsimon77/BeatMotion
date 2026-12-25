import BeatCore

/// A játékosok sziluettje a kamera maszkjából, mindig a legfrissebb testhelyzethez igazítva.
///
/// A maszk kb. 12-szer készül el másodpercenként, a testhelyzet 30-szor; a kettő közt a körvonal a csontokkal mozog.
package struct PlayerOutlines {
    private struct Moment {
        var time: Double
        var players: [BodyPose?]
        var strangers: [BodyPose]
    }

    private struct Mask {
        var rig: SilhouetteRig
        /// Az előző maszk, amelyből áttűnünk, hogy a körvonal ne ugráljon.
        var previous: SilhouetteRig?
        var takenAt: Double, shownAt: Double
    }

    /// A lágy maszk széle és a fénylő körvonal kövérít: ennyivel karcsúbbra rajzoljuk a valódi sziluettet.
    private static let build = 0.88
    /// A testhelyzetből rajzolt, karcsú emberalak vastagsága.
    package static let fallbackBuild = 0.66
    private static let samples = 260, blend = 0.1
    /// Ennyi ideig használható egy maszk; utána a testhelyzetből rajzolunk emberalakot.
    private static let lifetime = 0.8

    /// Játékosonként, a kamera koordinátáiban. Látható játékosnak mindig van.
    package private(set) var current: [Outline?] = []
    private var masks: [Mask?] = []
    private var history: [Moment] = []
    private var lastFrame = -Double.infinity

    package init() {}

    /// - Parameter found: a képen látott összes alak, a nézelődők levágásához.
    package mutating func update(_ poses: [BodyPose?], found: [BodyPose], frame: SilhouetteFrame?, time: Double) {
        if masks.count != poses.count { masks = Array(repeating: nil, count: poses.count) }
        if let last = history.last, last.players.count == poses.count {
            for i in poses.indices {
                // Ha a követés átugrott valaki másra, a régi körvonal nem az övé.
                guard let a = last.players[i]?.center, let b = poses[i]?.center else { continue }
                if distance(a, b) > 0.25 { masks[i] = nil }
            }
        }
        let owned = poses.compactMap { $0?.center }
        let strangers = found.filter { pose in
            guard let center = pose.center, pose[.neck] != nil, pose[.root] != nil else { return false }
            return owned.allSatisfy { distance($0, center) > 0.2 }
        }
        history.append(Moment(time: time, players: poses, strangers: strangers))
        history.removeAll { time - $0.time > 1 }

        if let frame, frame.time != lastFrame {
            lastFrame = frame.time
            // A maszk egy korábbi képről készült: az akkori testhelyzethez kötjük.
            if let moment = history.last(where: { abs($0.time - frame.time) < 0.001 }), moment.players.count == poses.count {
                bind(frame, moment, now: time)
            }
        }
        current = poses.indices.map { i in
            guard let pose = poses[i] else { return nil }
            guard let mask = masks[i], time - mask.takenAt < Self.lifetime else { return BodyShape.outline(of: pose, build: Self.fallbackBuild) }
            var outline = mask.rig.outline(for: pose, build: Self.build)
            let mix = (time - mask.shownAt) / Self.blend + 0.35
            if mix < 1, let old = mask.previous?.outline(for: pose, build: Self.build).loops.first, let new = outline.loops.first, old.count == new.count {
                outline.loops[0] = zip(old, new).map { $0 + ($1 - $0) * mix }
            }
            return outline
        }
    }

    private mutating func bind(_ frame: SilhouetteFrame, _ moment: Moment, now: Double) {
        let matches = SilhouetteMatcher.match(frame.outlines, players: moment.players)
        for i in moment.players.indices {
            guard let pose = moment.players[i], let match = matches[i] else { continue }
            let others = moment.players.indices.compactMap { $0 == i ? nil : moment.players[$0] } + moment.strangers
            var loops = frame.outlines[match].loops
            if !others.isEmpty {
                // Összeérő embereknél egy maszk készül: mindenki a hozzá közelebbi részt kapja.
                loops = loops.map { loop in
                    zip(loop, SilhouetteMatcher.shares(of: loop, between: [pose], strangers: others)).filter { $1.visibility >= 0.5 }.map(\.0)
                }
            }
            loops.removeAll { $0.count < 3 }
            guard let outer = loops.first else { continue }
            let previous = masks[i].flatMap { now - $0.takenAt < Self.lifetime ? $0.rig : nil }
            loops[0] = Contour.resample(outer, count: Self.samples)
            if let old = previous?.outline(for: pose).loops.first { loops[0] = Contour.align(loops[0], to: old) }
            masks[i] = Mask(rig: SilhouetteRig(Outline(loops: loops), pose: pose), previous: previous, takenAt: frame.time, shownAt: now)
        }
    }

    private func distance(_ a: SIMD2<Double>, _ b: SIMD2<Double>) -> Double {
        let d = a - b
        return (d * d).sum().squareRoot()
    }
}
