import BubbleCore
import CoreGraphics
import simd
import Testing
@testable import BubbleDiver

@Suite struct OceanVisitorTests {
    static let spots = [CGPoint(x: 0.5, y: 0.5), CGPoint(x: 0.22, y: 0.4), CGPoint(x: 0.78, y: 0.45), CGPoint(x: 0.3, y: 0.72), CGPoint(x: 0.68, y: 0.28)]
    static let aspects: [Float] = [16.0 / 9, 4.0 / 3]

    private func each(_ animal: Dive.Animal, _ check: (OceanVisitor, OceanCamera, Bool) -> Void) {
        for spot in Self.spots {
            for side in [-1.0, 1] {
                for aspect in Self.aspects {
                    for calm in [false, true] {
                        check(OceanVisitor(animal: animal, spot: spot, side: side, hitsAt: 100), OceanCamera(time: 41, aspect: aspect), calm)
                    }
                }
            }
        }
    }

    /// Egységnyi nézetkoordináta, az origó bal felül.
    private func project(_ p: V3, _ camera: OceanCamera) -> (x: Float, y: Float, depth: Float) {
        let v = p - camera.eye, depth = dot(v, camera.forward)
        return (0.5 + dot(v, camera.right) / (depth * camera.wide) / 2, 0.5 - dot(v, camera.up) / (depth * camera.tall) / 2, depth)
    }

    @Test(arguments: Dive.Animal.allCases)
    func azOrrUtkozeskorAKertPontonVan(animal: Dive.Animal) {
        each(animal) { visitor, camera, calm in
            let nose = visitor.matrix(tau: 0, camera: camera, calm: calm) * V4(visitor.look.nose, 1)
            let shown = project(xyz(nose), camera)
            #expect(abs(shown.x - Float(visitor.spot.x)) < 0.02)
            #expect(abs(shown.y - Float(visitor.spot.y)) < 0.02)
        }
    }

    @Test(arguments: Dive.Animal.allCases)
    func aMozgasEsAzIranyFolytonos(animal: Dive.Animal) {
        each(animal) { visitor, camera, calm in
            var last = visitor.pose(tau: -4, camera: camera, calm: calm)
            for i in 1...480 {
                let next = visitor.pose(tau: -4 + Double(i) / 60, camera: camera, calm: calm)
                #expect(distance(next.center, last.center) < 0.45, "\(i)")
                #expect(dot(next.heading, last.heading) > cos(0.12), "\(i)")
                #expect(dot(next.top, last.top) > cos(0.15), "\(i)")
                last = next
            }
        }
    }

    @Test(arguments: Dive.Animal.allCases)
    func nemMetsziAKozeliSikotEsNemMegyAFenekAla(animal: Dive.Animal) {
        let points = animal.mesh.vertices.map(\.position)
        each(animal) { visitor, camera, calm in
            var closest = Float.infinity, lowest = Float.infinity
            for tau in stride(from: -4.0, through: 4, by: 0.1) {
                let matrix = visitor.matrix(tau: tau, camera: camera, calm: calm)
                for i in stride(from: 0, to: points.count, by: 7) {
                    let p = xyz(matrix * points[i])
                    closest = min(closest, dot(p - camera.eye, camera.forward))
                    lowest = min(lowest, p.y - Reef.ground(p.x, p.z))
                }
            }
            // Az uszonycsapás is belefér a ráhagyásba.
            #expect(closest > OceanCamera.near + 0.6)
            #expect(lowest > 0, "\(visitor.spot) \(visitor.side)")
        }
    }

    @Test(arguments: Dive.Animal.allCases)
    func azElejenEsAVegenMesszeVan(animal: Dive.Animal) {
        each(animal) { visitor, camera, calm in
            for tau in [-4.0, 4] {
                let group = visitor.group(tau: tau, camera: camera, calm: calm)
                let instance = group?.instances.first
                #expect(instance.map { project(xyz($0.model.columns.3), camera).depth > 25 } == true)
                // Teljesen a vízbe vész.
                #expect((instance?.extra.y ?? 0) > 0.95)
            }
            #expect(visitor.group(tau: -4.01, camera: camera) == nil)
            #expect(visitor.group(tau: 4.01, camera: camera) == nil)
        }
    }

    @Test func vendegNelkulUgyanazATenger() {
        let plain = OceanScene.creatures(at: 41), same = OceanScene.creatures(at: 41, visitor: nil, tau: 0, aspect: 16 / 9)
        #expect(plain.map(\.model) == same.map(\.model))
        #expect(plain.flatMap(\.instances).map(\.model) == same.flatMap(\.instances).map(\.model))
        let visitor = OceanVisitor(animal: .whale, spot: CGPoint(x: 0.5, y: 0.5), side: 1, hitsAt: 0)
        let joined = OceanScene.creatures(at: 41, visitor: visitor, tau: 0, aspect: 16 / 9)
        #expect(joined.flatMap(\.instances).count == plain.flatMap(\.instances).count + 1)
    }
}

private extension Dive.Animal {
    var mesh: OceanMesh {
        OceanVisitor(animal: self, spot: .zero, side: 1, hitsAt: 0).look.model.mesh
    }
}
