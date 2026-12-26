import CoreGraphics
import Foundation
import Metal
import simd
import Testing
@testable import FoamCore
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

    // MARK: Foltok és szerszámok

    /// A két kép eltérése egy területen (m).
    private func difference(_ a: Picture, _ b: Picture, _ center: SIMD2<Double>, _ half: Double) -> Double {
        let port = FoamViewport(CGSize(width: Self.width, height: Self.height))
        let low = port.point(center - SIMD2(half, half)), high = port.point(center + SIMD2(half, half))
        var sum = 0.0, count = 0.0
        for y in max(0, Int(high.y))..<min(Self.height, Int(low.y)) {
            for x in max(0, Int(low.x))..<min(Self.width, Int(high.x)) {
                sum += abs(a.gray(x, y) - b.gray(x, y))
                count += 1
            }
        }
        return sum / count
    }

    private func stain(_ kind: StainKind, at center: SIMD2<Double>, progress: Double = 0) -> Stain {
        var stain = Stain(id: 0, kind: kind, center: center, peel: kind == .sticker ? [1, 0] : .zero)
        stain.progress = progress
        return stain
    }

    private func stained(_ stains: [Stain]) -> GlassScene {
        var view = scene(nil)
        view.panes[0].stains = stains
        return view
    }

    /// A pókháló a sarokban ül, a többi a megadott helyen.
    private func spot(_ kind: StainKind) -> SIMD2<Double> { kind == .web ? [-0.9, 2.0] : [0.35, 1.2] }

    @Test(arguments: StainKind.allCases) func aFoltAHelyenLatszik(_ kind: StainKind) throws {
        let center = spot(kind), clean = try picture(stained([])), dirty = try picture(stained([stain(kind, at: center)]))
        #expect(difference(clean, dirty, center, 0.1) > 6, "\(kind): \(difference(clean, dirty, center, 0.1))")
        #expect(difference(clean, dirty, [center.x < 0 ? 0.7 : -0.7, 0.8], 0.2) < 0.5)
    }

    @Test(arguments: StainKind.allCases) func aKeszFoltNemLatszik(_ kind: StainKind) throws {
        let clean = try picture(stained([])), done = try picture(stained([stain(kind, at: spot(kind), progress: 1)]))
        let changed = zip(clean.bytes, done.bytes).map { abs(Int($0) - Int($1)) }
        #expect(changed.max() == 0, "\(kind): \(changed.count { $0 > 0 }) bájt, legfeljebb \(changed.max() ?? 0)")
    }

    @Test(arguments: StainKind.allCases) func aFoltFokozatosanTunikEl(_ kind: StainKind) throws {
        let center = spot(kind), clean = try picture(stained([]))
        let amounts = try [0.0, 0.5, 0.97].map { difference(clean, try picture(stained([stain(kind, at: center, progress: $0)])), center, 0.2) }
        #expect(amounts[1] < amounts[0] && amounts[2] < amounts[1] * 0.8, "\(kind): \(amounts)")
    }

    private func tool(_ kind: ToolLook.Kind, at center: SIMD2<Double>, velocity: SIMD2<Double> = .zero, isTouching: Bool = true) -> ToolLook {
        let width = kind == .wideSqueegee ? 1.2 : kind == .brush ? 0.24 : 0.32
        return ToolLook(kind: kind, blade: Blade(center: center, across: [1, 0]), velocity: velocity, width: width, isTouching: isTouching)
    }

    private func tooled(_ tools: [ToolLook]) -> GlassScene {
        var view = scene(nil)
        view.tools = tools
        return view
    }

    @Test(arguments: ToolLook.Kind.allCases) func aSzerszamAHelyenLatszik(_ kind: ToolLook.Kind) throws {
        let clean = try picture(tooled([])), used = try picture(tooled([tool(kind, at: [0, 1.3])]))
        #expect(difference(clean, used, [0, 1.3], 0.08) > 12, "\(kind): \(difference(clean, used, [0, 1.3], 0.08))")
        #expect(difference(clean, used, [0, 0.5], 0.15) < 0.5 && difference(clean, used, [0, 2.0], 0.1) < 0.5)
    }

    @Test(arguments: ToolLook.Kind.allCases) func aMozgasEsAzElemelkedesLatszik(_ kind: ToolLook.Kind) throws {
        let still = try picture(tooled([tool(kind, at: [0, 1.3])]))
        let moving = try picture(tooled([tool(kind, at: [0, 1.3], velocity: [0.3, -1.5])]))
        let lifted = try picture(tooled([tool(kind, at: [0, 1.3], isTouching: false)]))
        #expect(difference(still, moving, [0, 1.3], 0.2) > 1)
        #expect(difference(still, lifted, [0, 1.25], 0.2) > 1)
    }

    private var everything: GlassScene {
        var view = stained(StainKind.allCases.enumerated().map { stain($1, at: [-0.8 + Double($0) * 0.5, $1 == .web ? 2.0 : 1.0], progress: 0.3) })
        view.tools = ToolLook.Kind.allCases.enumerated().map { tool($1, at: [-0.8 + Double($0) * 0.5, 1.5], velocity: [0.5, 0.5]) }
        return view
    }

    @Test func foltokkalIsUgyanazAKep() throws { #expect(try picture(everything).bytes == picture(everything).bytes) }

    @Test func aSokFoltEsSzerszamNemOmlikOssze() throws {
        var view = everything
        view.panes[0].stains = (0..<40).map { stain(.mud, at: [-1.0 + Double($0) * 0.05, 1.0]) }
        view.tools = (0..<30).map { tool(.sponge, at: [-1.0 + Double($0) * 0.07, 1.6]) }
        _ = try picture(view)
    }

    /// Két ablaknál a folt és a szerszám az üveg koordinátáján marad, nem tolódik a szobával.
    @Test func ketAblaknalAzUvegenMarad() throws {
        var view = scene(nil)
        view.panes = [-1.7, 0.3].map { .init(origin: [$0, 0.3], size: [1.4, 1.9]) }
        let clean = try picture(view)
        view.panes[0].stains = [stain(.mud, at: [-1.0, 1.2])]
        view.tools = [tool(.sponge, at: [1.0, 1.2])]
        let used = try picture(view)
        #expect(difference(clean, used, [-1.0, 1.2], 0.08) > 6 && difference(clean, used, [1.0, 1.2], 0.08) > 12)
        #expect(difference(clean, used, [-0.55, 1.2], 0.1) < 0.5 && difference(clean, used, [0.55, 1.2], 0.1) < 0.5)
    }

    // MARK: Emelkedés

    private func lifted(_ lift: Double, _ room: RoomKind = .livingRoom) -> GlassScene {
        // Teli hab: a mögötte látható szoba a nézőponttal mozdul, az üveg síkja pontosan a kamerával.
        var foam = dirty
        foam.coverWithFoam()
        var view = scene(foam)
        view.panes[0].stains = [stain(.mud, at: [0.35, 1.2])]
        view.room = room
        view.lift = lift
        return view
    }

    /// Egy emeletnyi emelkedés két vége egyforma: itt lehet észrevétlenül szobát váltani.
    @Test func azEmeletVeganASzobaNemLatszik() throws {
        let up = try picture(lifted(3.4)), down = try picture(lifted(-3.4, .museum))
        let mean = zip(up.bytes, down.bytes).reduce(0.0) { $0 + Double(abs(Int($1.0) - Int($1.1))) } / Double(up.bytes.count)
        #expect(mean < 0.3, "\(mean)")
    }

    /// Emelkedés közben az ablak a folttal együtt pontosan annyit süllyed, amennyit a `FoamViewport` szerint kell.
    @Test func emelkedeskorAzAblakSullyed() throws {
        let shift = 96, lift = Double(shift) / FoamViewport(CGSize(width: Self.width, height: Self.height)).scale
        let still = try picture(lifted(0)), moved = try picture(lifted(lift)), port = FoamViewport(CGSize(width: Self.width, height: Self.height))
        let low = port.point([-0.8, 1.0]), high = port.point([0.8, 1.9])
        func difference(_ offset: Int) -> Double {
            var sum = 0.0, count = 0.0
            for y in Int(high.y)..<Int(low.y) {
                for x in Int(low.x)..<Int(high.x) {
                    sum += abs(still.gray(x, y) - moved.gray(x, y + offset))
                    count += 1
                }
            }
            return sum / count
        }
        #expect(difference(shift) < 4 && difference(shift) * 3 < difference(shift - 6), "\(difference(shift)) \(difference(shift - 6))")
    }

    @Test func aKotelLatszikEsKileng() throws {
        var view = lifted(0)
        let still = try picture(view)
        view.sway = 2 * .pi / 180
        let moved = try picture(view)
        // A deszkánál áll, fönt mozdul; csak a két szélen.
        let edge = Double(Self.width) / FoamViewport(CGSize(width: Self.width, height: Self.height)).scale / 2
        for side in [-1.0, 1] {
            #expect(difference(still, moved, [side * (edge - 0.12), 2.3], 0.12) > 1)
            #expect(difference(still, moved, [side * (edge - 0.12), -0.12], 0.08) < 0.5)
        }
        #expect(difference(still, moved, [0, 1.3], 0.5) == 0)
    }

    @Test func aSzerszamAzAllvannyalMarad() throws {
        var view = lifted(3.4)
        let empty = try picture(view)
        view.tools = [tool(.sponge, at: [0, 1.3])]
        view.pedals = [PedalLook(x: 1.2, press: 0, glow: 0)]
        let used = try picture(view)
        #expect(difference(empty, used, [0, 1.3], 0.08) > 12 && difference(empty, used, [1.2, 0.1], 0.08) > 12)
    }

    // MARK: Galamb és pedál

    private func pigeon(_ age: Double, leaving: Double? = nil, chased: Bool = false) -> GlassScene {
        var view = scene(nil)
        view.pigeon = PigeonLook(place: [-0.4, 0.45], age: age, leaving: leaving, chased: chased)
        return view
    }

    @Test func aGalambBerepulTipegEsElmegy() throws {
        let away = try picture(pigeon(5, leaving: 1.2)), standing = try picture(pigeon(2))
        #expect(difference(away, standing, [-0.4, 0.45], 0.1) > 15)
        for other in [pigeon(0.1), pigeon(5), pigeon(5, leaving: 0.6), pigeon(5, leaving: 0.6, chased: true)] {
            #expect(difference(standing, try picture(other), [-0.4, 0.45], 0.2) > 3)
        }
        #expect(difference(try picture(pigeon(5, leaving: 0.6)), try picture(pigeon(5, leaving: 0.6, chased: true)), [-0.4, 0.8], 0.8) > 0.5)
    }

    /// A peckesen távozó galamb pöttyent egyet.
    @Test func aGalambPottyent() throws {
        #expect(difference(try picture(pigeon(5, leaving: 0.3)), try picture(pigeon(5, leaving: 0.3, chased: true)), [-0.45, 0.85], 0.35) > 0.5)
    }

    @Test func aPedalLatszikLenyomhatoEsVilagit() throws {
        func pedal(_ press: Double, _ glow: Double) throws -> Picture {
            var view = scene(nil)
            view.pedals = [PedalLook(x: 0.6, press: press, glow: glow)]
            return try picture(view)
        }
        let clean = try picture(scene(nil)), idle = try pedal(0, 0)
        #expect(difference(clean, idle, [0.6, 0.08], 0.1) > 15)
        #expect(difference(idle, try pedal(1, 0), [0.6, 0.2], 0.3) > 1)
        #expect(difference(idle, try pedal(0, 1), [0.6, 0.1], 0.25) > 3)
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
