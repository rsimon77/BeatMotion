import CoreGraphics
import FoamCore
import Foundation
import Metal
import simd
import Testing
@testable import FoamParade

/// Metal nélküli gépen (például egy virtuális gépen) a képi tesztek kimaradnak.
@Suite(.serialized, .enabled(if: MTLCreateSystemDefaultDevice() != nil)) @MainActor struct GlassRendererTests {
    private nonisolated static let width = 960, height = 540

    private struct Picture {
        var bytes: [UInt8]
        var gpu: Double

        func gray(_ x: Int, _ y: Int) -> Double {
            let i = (y * width + x) * 4
            return Double(bytes[i]) * 0.11 + Double(bytes[i + 1]) * 0.59 + Double(bytes[i + 2]) * 0.30
        }

        /// A szomszédos képpontok átlagos különbsége, illetve az átlagos fényesség egy területen (m).
        func sharpness(_ low: SIMD2<Double>, _ high: SIMD2<Double>) -> Double { mean(low, high) { abs(gray($0 + 1, $1) - gray($0, $1)) + abs(gray($0, $1 + 1) - gray($0, $1)) } }
        func light(_ low: SIMD2<Double>, _ high: SIMD2<Double>) -> Double { mean(low, high, gray) }

        private func mean(_ low: SIMD2<Double>, _ high: SIMD2<Double>, _ value: (Int, Int) -> Double) -> Double {
            let port = FoamViewport(CGSize(width: width, height: height)), a = port.point(low), b = port.point(high)
            var sum = 0.0, count = 0.0
            for y in Int(b.y)..<Int(a.y) { for x in Int(a.x)..<Int(b.x) { sum += value(x, y); count += 1 } }
            return sum / count
        }
    }

    private func picture(_ scene: GlassScene, time: Double = 3, calm: Bool = false) throws -> Picture {
        var moment = GlassWatcher.still(scene, time: time)
        moment.isCalm = calm
        let shot = try #require(GlassRenderer.image(scene, moment, width: Self.width, height: Self.height))
        let data = try #require(shot.image.dataProvider?.data as Data?)
        return Picture(bytes: [UInt8](data), gpu: shot.gpu)
    }

    private func scene(_ glass: FoamCore.Glass?) -> GlassScene {
        GlassScene(panes: [.init(origin: [-1.1, 0.3], size: [2.2, 1.9], glass: glass)])
    }

    private var dirty: FoamCore.Glass { FoamCore.Glass(origin: [-1.1, 0.3], size: [2.2, 1.9], seed: 3) }

    @Test func azArnyalokLefordulnak() { #expect(GlassPipeline.shared != nil) }

    @Test func aTisztaUvegElesebb() throws {
        let clean = try picture(scene(nil)).sharpness([-0.9, 0.5], [0.9, 2.0]), dusty = try picture(scene(dirty)).sharpness([-0.9, 0.5], [0.9, 2.0])
        #expect(clean >= 2 * dusty, "tiszta \(clean), poros \(dusty)")
    }

    @Test func aHabVilagosit() throws {
        var foamy = dirty
        foamy.coverWithFoam()
        let foam = try picture(scene(foamy)).light([-0.9, 0.5], [0.9, 2.0]), dust = try picture(scene(dirty)).light([-0.9, 0.5], [0.9, 2.0])
        #expect(foam > dust * 1.25, "hab \(foam), por \(dust)")
    }

    /// Két ablaknál a falköz nem nyel el semmit: a szoba közepe a bal ablak jobb és a jobb ablak bal szélén folytatódik.
    @Test(arguments: RoomKind.allCases) func aKetAblakHezagNelkulMutatjaASzobat(_ room: RoomKind) throws {
        var one = GlassScene(room: room, daylight: 2.9), two = one
        one.panes = [.init(origin: [-1.4, 0.3], size: [2.8, 1.9])]
        two.panes = [-1.7, 0.3].map { .init(origin: [$0, 0.3], size: [1.4, 1.9]) }
        let wide = try picture(one), split = try picture(two), port = FoamViewport(CGSize(width: Self.width, height: Self.height))
        func difference(_ shift: Double) -> Double {
            var sum = 0.0, count = 0.0
            for x in stride(from: -1.2, to: 1.2, by: 0.02) where abs(x) > 0.12 {
                for y in stride(from: 0.5, to: 1.7, by: 0.02) {
                    let a = port.point([x, y]), b = port.point([x + (x < 0 ? -shift : shift), y])
                    sum += abs(wide.gray(Int(a.x), Int(a.y)) - split.gray(Int(b.x), Int(b.y)))
                    count += 1
                }
            }
            return sum / count
        }
        #expect(difference(0.3) < 14, "\(room): \(difference(0.3))")
        #expect(GlassScene(panes: two.panes).inward([-0.8, 1]) == [-0.5, 1] && two.inward([0.8, 1]) == [0.5, 1])
        #expect(one.inward([0.8, 1]) == [0.8, 1])
    }

    /// A letörölt folt ott látszik, ahol a játékszabály szerint van.
    @Test func aRacsHelyenVanAKep() throws {
        var glass = dirty
        glass.coverWithFoam()
        for i in 0..<20 {
            let y = 1.9 - Double(i) * 0.05
            glass.pull(from: Blade(center: [-0.4, y], across: [1, 0]), to: Blade(center: [-0.4, y - 0.05], across: [1, 0]), width: 0.4)
        }
        let image = try picture(scene(glass)), port = FoamViewport(CGSize(width: Self.width, height: Self.height)), y = Int(port.point([0, 1.35]).y)
        // A habból a szobába érő bal szél: a fényesség itt esik a legnagyobbat.
        let expected = Double(port.point([-0.6, 0]).x)
        let drop = (Int(expected) - 25...Int(expected) + 25).min { a, b in
            func change(_ x: Int) -> Double { (-6...6).reduce(0) { $0 + image.gray(x + 2, y + $1) - image.gray(x - 2, y + $1) } }
            return change(a) < change(b)
        }
        #expect(abs(Double(try #require(drop)) - expected) <= 4)
    }

    @Test func ugyanazAzIdoUgyanazAKep() throws { #expect(try picture(scene(dirty)).bytes == picture(scene(dirty)).bytes) }

    @Test func csokkentettMozgasnalANezopontAll() throws {
        var left = scene(nil), right = scene(nil)
        (left.viewpoint, right.viewpoint) = (-1, 1)
        #expect(try picture(left).bytes != picture(right).bytes)
        #expect(try picture(left, calm: true).bytes == picture(right, calm: true).bytes)
    }

    @Test func aHabfuggonyEltakarjaASzobat() throws {
        var covered = scene(nil)
        covered.curtain = 1
        var other = covered
        other.room = .museum
        let a = try picture(covered), b = try picture(other)
        let differs = zip(a.bytes, b.bytes).count { abs(Int($0) - Int($1)) > 24 }
        // A szobacsere a teli hab mögött nem vehető észre.
        #expect(Double(differs) / Double(a.bytes.count) < 0.02)
    }

    @Test(arguments: RoomKind.allCases) func aSzobaMogottVanLatnivalo(_ kind: RoomKind) throws {
        var view = scene(nil)
        view.room = kind
        #expect(try picture(view).sharpness([-1.0, 0.4], [1.0, 2.1]) > 3, "\(kind.title)")
    }

    @Test func aNapszakFolytonos() throws {
        func light(_ day: Double) throws -> Double {
            var view = scene(nil)
            view.daylight = day
            return try picture(view).light([-2.5, 0.0], [2.5, 2.6])
        }
        for day in [0.0, 0.99, 1.5, 1.99, 2.5, 2.9] { #expect(abs(try light(day + 0.02) - light(day)) <= 0.02 * 255) }
    }
}

@Suite @MainActor struct ShowcaseTests {
    @Test func aBemutatoFolytonos() {
        var last = FoamShowcase.scene(at: 0), rooms: Set<RoomKind> = [last.room]
        for frame in 1...(60 * 160) {
            let next = FoamShowcase.scene(at: Double(frame) / 60)
            // Szoba csak teli hab mögött cserélődik.
            if next.room != last.room { #expect(last.curtain > 0.98 && next.curtain == 1 && next.wipe < 0.02) }
            #expect(abs(next.daylight - last.daylight) < 0.01)
            rooms.insert(next.room)
            last = next
        }
        #expect(rooms.count == RoomKind.allCases.count)
    }
}
