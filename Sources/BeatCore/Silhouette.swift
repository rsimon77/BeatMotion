import Foundation

/// Egy ember körvonala: az első hurok a legnagyobb külső, a többi lyuk vagy leszakadt rész.
/// Ugyanazok a koordináták, mint a `BodyPose`-nál.
public struct Outline: Equatable, Sendable {
    public var loops: [[SIMD2<Double>]]
    public init(loops: [[SIMD2<Double>]]) { self.loops = loops }

    /// Páros-páratlan szabály, így a lyuk kívül van.
    public func contains(_ p: SIMD2<Double>) -> Bool {
        var inside = false
        for loop in loops {
            guard var a = loop.last else { continue }
            for b in loop {
                if (a.y > p.y) != (b.y > p.y), p.x < a.x + (p.y - a.y) / (b.y - a.y) * (b.x - a.x) { inside.toggle() }
                a = b
            }
        }
        return inside
    }
}

/// Zárt sokszögek műveletei.
public enum Contour {
    public static func area(_ loop: [SIMD2<Double>]) -> Double {
        guard var a = loop.last else { return 0 }
        var sum = 0.0
        for b in loop { sum += a.x * b.y - b.x * a.y; a = b }
        return sum / 2
    }

    /// Marching squares. A rács (x, y) eleme a (x+0,5, y+0,5) pontban van; a rácson kívül 0.
    public static func trace(_ grid: [Float], width: Int, height: Int, level: Float) -> [[SIMD2<Double>]] {
        guard width > 0, height > 0, grid.count >= width * height else { return [] }
        let w = width + 2, h = height + 2
        var v = [Float](repeating: -level.magnitude - 1, count: w * h)
        for y in 0..<height {
            for x in 0..<width { v[(y + 1) * w + x + 1] = grid[y * width + x] }
        }

        var points: [Int: SIMD2<Double>] = [:]
        var links: [Int: [Int]] = [:]
        // Élazonosító: a bal felső sarok indexe * 2, függőleges élnél + 1.
        func crossing(_ a: Int, _ b: Int, _ id: Int) -> Int {
            if points[id] == nil {
                // A perem felé félúton zárunk, különben a metszéspont az érték nagyságától függne.
                let edge = a % w == 0 || a % w == w - 1 || a < w || a >= w * (h - 1)
                    || b % w == 0 || b % w == w - 1 || b < w || b >= w * (h - 1)
                let t = edge ? 0.5 : Double((level - v[a]) / (v[b] - v[a]))
                let pa = SIMD2(Double(a % w) - 0.5, Double(a / w) - 0.5)
                let pb = SIMD2(Double(b % w) - 0.5, Double(b / w) - 0.5)
                points[id] = pa + (pb - pa) * t
            }
            return id
        }
        func link(_ a: Int, _ b: Int) {
            links[a, default: []].append(b)
            links[b, default: []].append(a)
        }

        for y in 0..<h - 1 {
            for x in 0..<w - 1 {
                let i = y * w + x
                let tl = v[i] >= level, tr = v[i + 1] >= level
                let bl = v[i + w] >= level, br = v[i + w + 1] >= level
                if tl == tr, tl == bl, tl == br { continue }
                var cut: [Int] = []
                // Sorrend: felső, jobb, alsó, bal.
                if tl != tr { cut.append(crossing(i, i + 1, i * 2)) }
                if tr != br { cut.append(crossing(i + 1, i + w + 1, (i + 1) * 2 + 1)) }
                if bl != br { cut.append(crossing(i + w, i + w + 1, (i + w) * 2)) }
                if tl != bl { cut.append(crossing(i, i + w, i * 2 + 1)) }
                if cut.count == 2 {
                    link(cut[0], cut[1])
                } else if cut.count == 4 {
                    // Nyeregpont: a cella közepe dönti el, mi tartozik össze.
                    let center = (v[i] + v[i + 1] + v[i + w] + v[i + w + 1]) / 4 >= level
                    if center == tl {
                        link(cut[0], cut[1]); link(cut[2], cut[3])
                    } else {
                        link(cut[0], cut[3]); link(cut[1], cut[2])
                    }
                }
            }
        }

        var loops: [[SIMD2<Double>]] = []
        var visited = Set<Int>()
        for start in links.keys.sorted() where !visited.contains(start) {
            var loop: [SIMD2<Double>] = [], current: Int? = start
            while let id = current {
                visited.insert(id)
                loop.append(points[id]!)
                current = links[id]?.first { !visited.contains($0) }
            }
            if loop.count > 2 { loops.append(loop) }
        }
        return loops
    }

    /// Douglas–Peucker zárt sokszögre.
    public static func simplify(_ loop: [SIMD2<Double>], tolerance: Double) -> [SIMD2<Double>] {
        guard loop.count > 3 else { return loop }
        // Két biztosan megmaradó pont: a nehézponttól legtávolabbi, és attól a legtávolabbi.
        let center = loop.reduce(.zero, +) / Double(loop.count)
        let first = loop.indices.max { distance(loop[$0], center) < distance(loop[$1], center) }!
        let turned = Array(loop[first...] + loop[..<first])
        let far = turned.indices.max { distance(turned[$0], turned[0]) < distance(turned[$1], turned[0]) }!
        let closed = turned + [turned[0]]
        var keep = [Bool](repeating: false, count: closed.count)
        keep[0] = true; keep[far] = true
        var stack = [(0, far), (far, closed.count - 1)]
        while let (a, b) = stack.popLast() {
            guard b - a > 1 else { continue }
            var worst = a, most = tolerance
            for i in a + 1..<b {
                let d = distance(closed[i], segment: closed[a], closed[b])
                if d > most { most = d; worst = i }
            }
            guard worst != a else { continue }
            keep[worst] = true
            stack.append((a, worst)); stack.append((worst, b))
        }
        return turned.indices.filter { keep[$0] }.map { turned[$0] }
    }

    /// Chaikin-féle sarokvágás.
    public static func smooth(_ loop: [SIMD2<Double>], passes: Int) -> [SIMD2<Double>] {
        var result = loop
        for _ in 0..<passes where result.count > 2 {
            var next: [SIMD2<Double>] = []
            next.reserveCapacity(result.count * 2)
            for i in result.indices {
                let a = result[i], b = result[(i + 1) % result.count]
                next.append(a * 0.75 + b * 0.25)
                next.append(a * 0.25 + b * 0.75)
            }
            result = next
        }
        return result
    }

    /// Egyenletes ívhossz szerinti újramintázás, azonos körüljárással (a képkockák közti átmenethez).
    public static func resample(_ loop: [SIMD2<Double>], count: Int) -> [SIMD2<Double>] {
        guard loop.count > 1, count > 0 else { return loop }
        let ordered = area(loop) < 0 ? loop.reversed() : loop
        let lengths = ordered.indices.map { distance(ordered[$0], ordered[($0 + 1) % ordered.count]) }
        let total = lengths.reduce(0, +)
        guard total > 0 else { return loop }
        var result: [SIMD2<Double>] = [], i = 0, start = 0.0
        for k in 0..<count {
            let target = total * Double(k) / Double(count)
            while i < ordered.count - 1, start + lengths[i] <= target { start += lengths[i]; i += 1 }
            let t = lengths[i] > 0 ? (target - start) / lengths[i] : 0
            result.append(ordered[i] + (ordered[(i + 1) % ordered.count] - ordered[i]) * t)
        }
        return result
    }

    /// Úgy forgatja el a pontok sorrendjét, hogy a legjobban illeszkedjen a mintához.
    public static func align(_ loop: [SIMD2<Double>], to reference: [SIMD2<Double>]) -> [SIMD2<Double>] {
        let n = loop.count
        guard n == reference.count, n > 1 else { return loop }
        var best = 0, bestCost = Double.infinity
        for shift in 0..<n {
            var cost = 0.0
            for i in 0..<n where cost < bestCost {
                let d = loop[(i + shift) % n] - reference[i]
                cost += d.x * d.x + d.y * d.y
            }
            if cost < bestCost { best = shift; bestCost = cost }
        }
        return Array(loop[best...] + loop[..<best])
    }
}

func distance(_ p: SIMD2<Double>, segment a: SIMD2<Double>, _ b: SIMD2<Double>) -> Double {
    let ab = b - a, length = ab.x * ab.x + ab.y * ab.y
    guard length > 0 else { return distance(p, a) }
    let ap = p - a, t = max(0, min(1, (ap.x * ab.x + ap.y * ab.y) / length))
    return distance(p, a + ab * t)
}

/// Körvonalak és játékosok összerendelése.
public enum SilhouetteMatcher {
    private static let torso: [Joint] = [.neck, .root, .leftShoulder, .rightShoulder, .leftHip, .rightHip]

    /// Játékosonként annak a körvonalnak az indexe, amelyben a törzse van; `nil`, ha egyikben sincs.
    /// Összeérő játékosok ugyanazt az indexet kaphatják.
    public static func match(_ outlines: [Outline], players: [BodyPose?]) -> [Int?] {
        players.map { pose in
            guard let pose else { return nil }
            let core = torso.compactMap { pose[$0] }
            guard !core.isEmpty else { return nil }
            var best: Int?, bestScore = 0.0
            for (i, outline) in outlines.enumerated() {
                let inside = Double(core.count(where: outline.contains)) / Double(core.count)
                guard inside >= 0.5 else { continue }
                let all = Double(pose.points.values.count(where: outline.contains)) / Double(pose.points.count)
                if inside + all > bestScore { best = i; bestScore = inside + all }
            }
            return best
        }
    }

    /// Egy körvonalpont megosztása: `mix` 0 az első, 1 a második gazdáé; `visibility` 0, ha idegené.
    public struct Share: Equatable, Sendable {
        public var mix: Double
        public var visibility: Double
    }

    /// Pontonként a legközelebbi csontváz dönt, a határon puha átmenettel.
    public static func shares(of loop: [SIMD2<Double>], between owners: [BodyPose],
                              strangers: [BodyPose]) -> [Share] {
        let scale = owners.compactMap(\.torso).first ?? 0.2
        let soft = scale * 0.35
        let skeletons = owners.map(segments), others = strangers.map(segments)
        func nearest(_ p: SIMD2<Double>, _ skeleton: [(SIMD2<Double>, SIMD2<Double>)]) -> Double {
            skeleton.reduce(.infinity) { min($0, distance(p, segment: $1.0, $1.1)) }
        }
        func ramp(_ x: Double) -> Double {
            let t = max(0, min(1, x / soft + 0.5))
            return t * t * (3 - 2 * t)
        }
        return loop.map { p in
            let own = skeletons.map { nearest(p, $0) }
            let mix = own.count > 1 ? ramp(own[0] - own[1]) : 0
            let other = others.reduce(Double.infinity) { min($0, nearest(p, $1)) }
            let visibility = other.isFinite ? ramp(other - (own.min() ?? .infinity)) : 1
            return Share(mix: mix, visibility: visibility)
        }
    }

    private static func segments(_ pose: BodyPose) -> [(SIMD2<Double>, SIMD2<Double>)] {
        let bones = Joint.bones.compactMap { a, b in pose[a].flatMap { p in pose[b].map { (p, $0) } } }
        return bones + pose.points.values.map { ($0, $0) }
    }
}

/// Testhelyzetből rajzolt emberalak, amíg nincs maszk, illetve a helykitöltő sziluetthez.
public enum BodyShape {
    private struct Capsule { var a, b: SIMD2<Double>; var ra, rb: Double }

    /// Álló, kissé széttárt karú alak; `height` a teljes magassága.
    public static func standing(x: Double, floor: Double, height: Double) -> BodyPose {
        let layout: [Joint: SIMD2<Double>] = [
            .nose: [0, 0.89], .neck: [0, 0.79], .root: [0, 0.50],
            .leftShoulder: [-0.115, 0.775], .rightShoulder: [0.115, 0.775],
            .leftElbow: [-0.19, 0.62], .rightElbow: [0.19, 0.62],
            .leftWrist: [-0.23, 0.465], .rightWrist: [0.23, 0.465],
            .leftHip: [-0.07, 0.49], .rightHip: [0.07, 0.49],
            .leftKnee: [-0.09, 0.27], .rightKnee: [0.09, 0.27],
            .leftAnkle: [-0.105, 0.045], .rightAnkle: [0.105, 0.045],
        ]
        return BodyPose(time: 0, points: layout.mapValues { SIMD2(x, floor) + $0 * height })
    }

    /// - Parameter build: a törzs és a végtagok vastagsága; 1 a zömök, kis méretben is olvasható alak.
    public static func outline(of pose: BodyPose, build: Double = 1) -> Outline {
        // Törzshossz nélkül a váll- vagy csípőszélességből becsülünk.
        let width = pose[.leftShoulder].flatMap { l in pose[.rightShoulder].map { distance(l, $0) * 1.25 } }
        let unit = max(0.06, min(0.45, pose.torso ?? width ?? 0.22))
        var capsules: [Capsule] = []
        func bone(_ a: Joint, _ b: Joint, _ ra: Double, _ rb: Double) {
            if let p = pose[a], let q = pose[b] { capsules.append(Capsule(a: p, b: q, ra: ra * unit * build, rb: rb * unit * build)) }
        }
        bone(.neck, .root, 0.25, 0.22)
        bone(.leftShoulder, .rightShoulder, 0.15, 0.15)
        bone(.leftShoulder, .leftHip, 0.15, 0.14)
        bone(.rightShoulder, .rightHip, 0.15, 0.14)
        bone(.leftHip, .rightHip, 0.19, 0.19)
        bone(.leftShoulder, .leftElbow, 0.14, 0.10); bone(.leftElbow, .leftWrist, 0.10, 0.075)
        bone(.rightShoulder, .rightElbow, 0.14, 0.10); bone(.rightElbow, .rightWrist, 0.10, 0.075)
        bone(.leftHip, .leftKnee, 0.19, 0.13); bone(.leftKnee, .leftAnkle, 0.13, 0.085)
        bone(.rightHip, .rightKnee, 0.19, 0.13); bone(.rightKnee, .rightAnkle, 0.13, 0.085)
        for wrist in [Joint.leftWrist, .rightWrist] {
            if let p = pose[wrist] { capsules.append(Capsule(a: p, b: p, ra: 0.10 * unit * build, rb: 0.10 * unit * build)) }
        }
        if let head = pose[.nose] ?? pose[.neck].map({ $0 + [0, 0.38 * unit] }) {
            let top = head + [0, 0.07 * unit]
            // A fej kevésbé karcsúsodik, mint a test.
            let r = 0.27 * unit * (1 + build) / 2
            capsules.append(Capsule(a: head, b: top, ra: r, rb: r))
            if let neck = pose[.neck] { capsules.append(Capsule(a: neck, b: head, ra: 0.11 * unit * build, rb: 0.11 * unit * build)) }
        }
        guard !capsules.isEmpty else { return Outline(loops: []) }

        let reach = unit * 0.4
        var low = capsules[0].a, high = capsules[0].a
        for c in capsules {
            for (p, r) in [(c.a, c.ra), (c.b, c.rb)] {
                low = SIMD2(min(low.x, p.x - r - reach), min(low.y, p.y - r - reach))
                high = SIMD2(max(high.x, p.x + r + reach), max(high.y, p.y + r + reach))
            }
        }
        let cell = max(unit / 20, max(high.x - low.x, high.y - low.y) / 240)
        let columns = Int(((high.x - low.x) / cell).rounded(.up)), rows = Int(((high.y - low.y) / cell).rounded(.up))
        // Távolságmező: a kapszulák puha uniója, a hajlatok így lekerekednek.
        let blend = unit * 0.07
        var field = [Double](repeating: unit, count: columns * rows)
        for c in capsules {
            let pad = max(c.ra, c.rb) + blend * 2
            let x0 = max(0, Int((min(c.a.x, c.b.x) - pad - low.x) / cell))
            let x1 = min(columns - 1, Int((max(c.a.x, c.b.x) + pad - low.x) / cell))
            let y0 = max(0, Int((min(c.a.y, c.b.y) - pad - low.y) / cell))
            let y1 = min(rows - 1, Int((max(c.a.y, c.b.y) + pad - low.y) / cell))
            guard x0 <= x1, y0 <= y1 else { continue }
            let ab = c.b - c.a, length = ab.x * ab.x + ab.y * ab.y
            for y in y0...y1 {
                for x in x0...x1 {
                    let p = low + SIMD2(Double(x) + 0.5, Double(y) + 0.5) * cell, ap = p - c.a
                    let t = length > 0 ? max(0, min(1, (ap.x * ab.x + ap.y * ab.y) / length)) : 0
                    let d = distance(p, c.a + ab * t) - (c.ra + (c.rb - c.ra) * t)
                    let old = field[y * columns + x], h = max(0, blend - abs(old - d)) / blend
                    field[y * columns + x] = min(old, d) - h * h * blend / 4
                }
            }
        }
        // A törzs teli: karcsú alaknál se nyíljon rés a gerinc és a törzs széle között.
        if let ls = pose[.leftShoulder], let rs = pose[.rightShoulder], let lh = pose[.leftHip], let rh = pose[.rightHip] {
            let halves = [Outline(loops: [[ls, rs, rh]]), Outline(loops: [[ls, rh, lh]])]
            for i in field.indices where field[i] > -unit * 0.05 {
                let p = low + SIMD2(Double(i % columns) + 0.5, Double(i / columns) + 0.5) * cell
                if halves.contains(where: { $0.contains(p) }) { field[i] = -unit * 0.05 }
            }
        }
        let loops = Contour.trace(field.map { Float(-$0 / unit) }, width: columns, height: rows, level: 0)
            .map { loop in Contour.smooth(Contour.simplify(loop.map { low + $0 * cell }, tolerance: cell * 0.4), passes: 2) }
            .sorted { abs(Contour.area($0)) > abs(Contour.area($1)) }
        // Az apró lyukak csak zavarnak.
        return Outline(loops: loops.filter { abs(Contour.area($0)) > unit * unit * 0.05 })
    }
}
