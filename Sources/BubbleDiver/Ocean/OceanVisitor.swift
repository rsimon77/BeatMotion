import BubbleCore
import CoreGraphics
import simd

/// A tenger kamerája. A képkocka és a vendégállat ugyanebből számol, így az orr pontosan a kért pontra kerül.
struct OceanCamera {
    var eye, right, up, forward: V3
    /// A fél látószögek tangense.
    var wide, tall: Float

    static let near: Float = 0.2

    init(time: Double, aspect: Float) {
        let t = Float(time.truncatingRemainder(dividingBy: 7200))
        // Alig érezhető lebegés, mintha a kamera is a vízben lenne.
        eye = V3(0.16 * sin(t * 0.13), 2.55 + 0.07 * sin(t * 0.21), 4)
        let target = V3(0.25 * sin(t * 0.09), 3.6 + 0.08 * sin(t * 0.17), -10)
        forward = normalize(target - eye)
        right = normalize(cross(forward, [0, 1, 0]))
        up = cross(right, forward)
        tall = tan(0.44)
        wide = tall * aspect
    }

    /// Kamerabeli irány (x jobbra, y fel, z előre) a világban.
    func turn(_ v: V3) -> V3 { right * v.x + up * v.y + forward * v.z }
    func world(_ v: V3) -> V3 { eye + turn(v) }
}

/// Nagy állat, amely a távolból beúszik, megböki orrával a kupola üvegét, majd elúszik.
/// A mozgása tisztán a `tau` = most − `hitsAt` függvénye, −4…+4 mp között.
package struct OceanVisitor: Equatable, Sendable {
    package var animal: Dive.Animal
    /// A nézet egységnyi koordinátái, az origó bal felül.
    package var spot: CGPoint
    /// −1 vagy 1: erről az oldalról jön.
    package var side: Double
    /// Ekkor éri az üveget, a `CACurrentMediaTime` órája szerint.
    package var hitsAt: Double

    package init(animal: Dive.Animal, spot: CGPoint, side: Double, hitsAt: Double) {
        self.animal = animal
        self.spot = spot
        self.side = side
        self.hitsAt = hitsAt
    }

    /// Alak és viselkedés állatonként.
    struct Look {
        var model: OceanModel
        /// Méret, és az orr mélysége ütközéskor.
        var size, depth: Float
        /// Az orr a hálóban.
        var nose: V3
        /// Ennyire fordul el a szembenézéstől, emeli a fejét és dől meg az üvegnél (radián).
        var yaw, pitch, roll: Float
        var material, kind, amount: Float
        /// Az úszócsapás üteme jövet és menet (radián/mp).
        var fast, slow: Double
        /// Az úszás fázisa ütközéskor.
        var phase: Double = 0
        var color: V3 = .one, color2: V3 = .one
    }

    var look: Look {
        switch animal {
        case .whale: Look(model: .whale, size: 9.5, depth: 4.8, nose: [0.5, -0.001, 0], yaw: 0.66, pitch: 0.04, roll: 0.06,
                          material: 9, kind: 2, amount: 0.06, fast: 4.2, slow: 2.6)
        case .fish: Look(model: .parrot, size: 2.6, depth: 2.5, nose: [0.5, 0, 0], yaw: 0.75, pitch: 0.02, roll: 0.06,
                         material: 7, kind: 1, amount: 0.085, fast: 12, slow: 8, color: [0.02, 0.36, 0.72], color2: [0.08, 0.78, 0.40])
        case .turtle: Look(model: .turtle, size: 2.6, depth: 2.3, nose: [0.515, 0.04, 0], yaw: 0.55, pitch: -0.22, roll: 0.22,
                           material: 10, kind: 4, amount: 0.23, fast: 5.6, slow: 3.6)
        case .manta: Look(model: .manta, size: 2.8, depth: 3.7, nose: [0.36, -0.015, 0], yaw: 0.10, pitch: 0.85, roll: 0.14,
                          material: 12, kind: 5, amount: 0.22, fast: 4.6, slow: 3.2,
                          // Az ütközés pillanatában a szárnyak fent; a világos hasa dereng.
                          phase: 2.6, color: [0.76, 1, 1])
        }
    }

    /// Egy pillanatnyi testtartás a világban.
    struct Pose {
        var heading, top, flank, center: V3
    }

    static let span = 4.0
    private static let start: Double = 0.6

    private static func ease(_ a: Double, _ b: Double, _ t: Double) -> Float {
        let x = Float(min(1, max(0, (t - a) / (b - a))))
        return x * x * (3 - 2 * x)
    }

    func pose(tau: Double, camera: OceanCamera, calm: Bool = false) -> Pose {
        let look = look, t = min(Self.span, max(-Self.span, tau))
        // A haladás oldala: a másik felé tart, mint ahonnan jött.
        let s: Float = side < 0 ? 1 : -1
        let ndc = SIMD2(Float(spot.x) * 2 - 1, 1 - Float(spot.y) * 2)
        let nose = V3(ndc.x * camera.wide, ndc.y * camera.tall, 1) * look.depth
        // Irány fordulásból (0: a kamera felé) és emelkedésből, kamerakoordinátákban.
        func aim(_ yaw: Float, _ pitch: Float) -> V3 { [s * sin(yaw) * cos(pitch), sin(pitch), -cos(yaw) * cos(pitch)] }
        let toEye = -normalize(nose)
        // Alacsony pontnál kevésbé néz fölfelé, hogy a hosszú farka ne érjen le a zátonyra.
        let tail = look.model == .whale ? look.size * 0.42 : 0.9
        let level = asin(min(1, max(-0.5, (camera.world(nose).y - tail) / look.size))) - asin(camera.forward.y)
        let yaw = atan2(s * toEye.x, -toEye.z) + look.yaw, pitch = min(asin(toEye.y), level)
        // Alacsony pontnál kevésbé ágaskodik, hogy a farka ne érjen a homokba.
        let room = asin(min(1, max(0, camera.world(nose).y - 0.6) / (look.size * 1.1))) - pitch
        let lift = min(look.pitch, max(0, room))
        let impact = aim(yaw, pitch)

        func body(_ yaw: Float, _ pitch: Float, _ roll: Float, noseAt: V3? = nil, centerAt: V3 = .zero) -> Pose {
            let heading = normalize(camera.turn(aim(yaw, pitch)))
            let level = normalize(cross(heading, [0, 1, 0])), over = cross(level, heading)
            let top = over * cos(roll) + level * sin(roll), flank = cross(heading, top)
            var center = camera.world(centerAt)
            if let noseAt { center = camera.world(noseAt) - (heading * look.nose.x + top * look.nose.y + flank * look.nose.z) * look.size }
            return Pose(heading: heading, top: top, flank: flank, center: center)
        }

        if t <= 0 {
            // Messziről, ívben érkezik, az üvegnél már lassan.
            let q = Float((t + Self.span) / Self.span), q2 = q * q, q3 = q2 * q
            let far = V3(-s * 13 + nose.x, nose.y + 3, 36)
            let first = normalize(V3(s * 0.62, -0.1, -0.78)) * 50
            let last = impact * Float((calm ? 2.2 : 4) * Self.span)
            let point = far * (2 * q3 - 3 * q2 + 1) + first * (q3 - 2 * q2 + q)
            let rest = nose * (3 * q2 - 2 * q3) + last * (q3 - q2)
            let slope0 = far * (6 * q2 - 6 * q) + first * (3 * q2 - 4 * q + 1)
            let slope1 = nose * (6 * q - 6 * q2) + last * (3 * q2 - 2 * q)
            let along = normalize(slope0 + slope1)
            let settle = Self.ease(-1.6, 0, t)
            return body(atan2(s * along.x, -along.z), asin(along.y) + lift * settle, s * look.roll * settle, noseAt: point + rest)
        }

        // Visszapattan, még az üveg felé nézve.
        let hit = body(yaw, pitch + lift, s * look.roll, noseAt: nose)
        let recoil: Float = calm ? 0.35 * Self.ease(0, 0.9, t) : 0.6 * (1 - exp(-Float(t) * 8))
        let shake: Float = calm ? 0 : exp(-Float(t) * 5.5) * sin(Float(t) * 23)
        // Megfordul, és a túloldal felé, felfelé elúszik.
        func turned(_ at: Double) -> (yaw: Float, pitch: Float, roll: Float) {
            let k = Self.ease(Self.start, 1.9, at), late = Self.ease(1.9, 3.6, at)
            return (yaw + (2.4 - yaw) * k + 0.45 * late, pitch + lift + (0.2 - pitch - lift) * k,
                    s * (look.roll * (1 - k) + 0.18 * sin(.pi * k)))
        }
        var away = V3.zero
        if t > Self.start {
            // Az út a sebesség integrálja (Simpson-szabály), így folytonos és mindig előre úszik.
            let steps = 24, h = (t - Self.start) / Double(steps)
            for i in 0...steps {
                let at = Self.start + Double(i) * h, weight: Float = i == 0 || i == steps ? 1 : i % 2 == 1 ? 4 : 2
                let way = turned(at)
                away += aim(way.yaw, way.pitch) * Self.ease(Self.start, 3, at) * weight
            }
            away *= Float(h) / 3 * 15
        }
        let now = turned(t)
        let offset = hit.center - camera.eye
        let center = V3(dot(offset, camera.right), dot(offset, camera.up), dot(offset, camera.forward)) - impact * recoil + away
        var pose = body(now.yaw + 0.05 * shake, now.pitch + 0.08 * shake, now.roll + 0.11 * shake, centerAt: center)
        // Fordulás közben felemelkedik, hogy a farka ne söpörje a zátonyt.
        pose.center.y += max(0, look.size * 0.5 - hit.center.y) * Self.ease(0.1, 1.2, t)
        return pose
    }

    func matrix(tau: Double, camera: OceanCamera, calm: Bool = false) -> simd_float4x4 {
        let pose = pose(tau: tau, camera: camera, calm: calm), size = look.size
        return simd_float4x4(V4(pose.heading * size, 0), V4(pose.top * size, 0), V4(pose.flank * size, 0), V4(pose.center, 1))
    }

    /// A kirajzolandó példány; az útja előtt és után nincs.
    func group(tau: Double, camera: OceanCamera, calm: Bool = false) -> OceanScene.Group? {
        guard abs(tau) <= Self.span else { return nil }
        let look = look, matrix = matrix(tau: tau, camera: camera, calm: calm)
        // A messzeségben teljesen a víz színébe vész, így nem pattan elő és nem tűnik el hirtelen.
        let far = dot(xyz(matrix.columns.3) - camera.eye, camera.forward)
        let haze = tau < 0 ? Self.ease(20, 35, Double(far)) : Self.ease(16, 31, Double(far))
        let phase = look.phase + (tau < 0 ? look.fast : look.slow) * tau * (calm ? 0.6 : 1)
        return (look.model, [OceanInstance(model: matrix, color: V4(look.color, 1), color2: V4(look.color2, 1),
                                           anim: [Float(phase), look.amount, look.kind, look.material], extra: [0.3, haze, 0, 0])])
    }
}
