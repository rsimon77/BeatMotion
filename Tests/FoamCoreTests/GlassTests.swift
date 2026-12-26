import BeatCore
@testable import FoamCore
import Foundation
import Testing

@Suite struct GlassTests {
    private static let sponge = 0.30, squeegee = 0.36

    /// Egy játékos ablaka: 1,4 × 1,9 m, az alja 0,3 m magasan.
    private func glass(foamed: Bool = false, seed: UInt64 = 7) -> Glass {
        var glass = Glass(origin: [-0.7, 0.3], size: [1.4, 1.9], seed: seed)
        if foamed { glass.coverWithFoam() }
        return glass
    }

    /// Függőleges húzás fentről az ablak alá, vízszintes éllel.
    private func pullDown(_ glass: inout Glass, x: Double, to bottom: Double = 0.2) {
        glass.pull(from: Blade(center: [x, 2.3], across: [1, 0]), to: Blade(center: [x, bottom], across: [1, 0]), width: Self.squeegee)
    }

    private func run(_ glass: inout Glass, seconds: Double) {
        for _ in 0..<Int((seconds / Glass.step).rounded()) { glass.advance() }
    }

    @Test func azUjUvegKoszos() {
        let glass = glass()
        #expect(glass.columns == 140 && glass.rows == 190 && glass.cells.count == 140 * 190)
        #expect(glass.cells.allSatisfy { (0.55...1).contains($0.x) && $0.y == 0 && $0.z == 0 && $0.w == 0 })
        // Foltos, nem egyenletes.
        let dirt = glass.cells.map(\.x)
        #expect(dirt.max()! - dirt.min()! > 0.2)
        #expect(glass.foamedShare == 0 && glass.wipedShare == 0 && glass.streakShare == 0)
    }

    @Test func egySzivacsvonasBehaboz() throws {
        var glass = glass()
        glass.rub(from: [-0.5, 1.2], to: [0.5, 1.2], width: Self.sponge)
        let middle = try #require(glass[[0, 1.2]]), above = try #require(glass[[0, 1.4]])
        #expect(middle.y == 1 && middle.z == 1)
        #expect(above.y == 0 && above.z == 0)
    }

    @Test func aSzarazSzivacsGyengebb() throws {
        var glass = glass()
        glass.rub(from: [-0.05, 1.2], to: [0.05, 1.2], width: Self.sponge, strength: 0.4)
        let cell = try #require(glass[[0, 1.2]])
        #expect(abs(cell.z - 0.4) < 0.001 && abs(cell.y - 0.4 * 0.10 / 0.15) < 0.001)
    }

    @Test(arguments: [5, 30]) func aKepszamNemSzamit(pieces: Int) {
        var whole = glass(), split = glass()
        let start: SIMD2<Double> = [-0.4, 0.9], end: SIMD2<Double> = [0.35, 1.5]
        whole.rub(from: start, to: end, width: Self.sponge)
        for i in 0..<pieces {
            let a = Double(i) / Double(pieces), b = Double(i + 1) / Double(pieces)
            split.rub(from: start + (end - start) * a, to: start + (end - start) * b, width: Self.sponge)
        }
        let worst = zip(whole.cells, split.cells).map { a, b -> Float in
            let gap: GlassCell = a - b
            return max(gap.max(), -gap.min())
        }.max()!
        #expect(worst <= 0.001)
    }

    @Test func felMeterEgyKepkockaAlattIsFolytonos() {
        var glass = glass(foamed: true)
        glass.pull(from: Blade(center: [0, 1.7], across: [1, 0]), to: Blade(center: [0, 1.2], across: [1, 0]), width: Self.squeegee)
        for y in stride(from: 1.22, through: 1.68, by: 0.01) {
            for x in stride(from: -0.13, through: 0.13, by: 0.01) {
                let cell = glass[[x, y]]!
                #expect(cell.x < 0.1 && cell.z < 0.1, "\(x), \(y)")
            }
        }
        #expect(glass[[0, 1.1]]!.z == 1 && glass[[0.3, 1.4]]!.z == 1)
    }

    @Test func aFerdeElIsHezagNelkulHuz() {
        var glass = glass(foamed: true)
        // Forduló él: a szomszédos szakaszok közös éllel illeszkednek.
        let blades = (0...10).map { i -> Blade in
            let angle = Double(i) * 0.08
            return Blade(center: [Double(i) * 0.02, 1.8 - Double(i) * 0.08], across: [cos(angle), sin(angle)])
        }
        for (a, b) in zip(blades, blades.dropFirst()) { glass.pull(from: a, to: b, width: Self.squeegee) }
        for (a, b) in zip(blades, blades.dropFirst()) {
            #expect(glass[(a.center + b.center) / 2]!.x == 0)
        }
        // A szakaszok illesztésénél sincs kihagyott pont; az utolsó él már a sáv határa.
        for blade in blades.dropFirst().dropLast() { #expect(glass[blade.center]!.x == 0) }
    }

    @Test func aLehuzoCsakAzOldottKosztViszi() {
        var glass = glass()
        let before = glass.cells
        pullDown(&glass, x: 0)
        #expect(glass.cells == before)
        glass.coverWithFoam()
        pullDown(&glass, x: 0)
        #expect(glass[[0, 1.2]]!.x == 0)
    }

    @Test func aHuzasMegmondjaMennyitTisztitott() {
        var glass = glass(foamed: true)
        let blade = { (y: Double) in Blade(center: [0, y], across: [1, 0]) }
        let first = glass.pull(from: blade(1.7), to: blade(1.2), width: Self.squeegee)
        #expect(abs(Double(first) - 36 * 50) < 100)
        #expect(abs(glass.wipedShare - Double(first) / Double(glass.cells.count)) < 1e-9)
        // Ami már tiszta, az nem számít újra.
        #expect(glass.pull(from: blade(1.7), to: blade(1.2), width: Self.squeegee) == 0)
    }

    @Test func azAtfedoHuzasFelszediACsikot() {
        var glass = glass(foamed: true)
        pullDown(&glass, x: -0.7 + Self.squeegee / 2)
        #expect(glass.streakShare > 0)
        for i in 1..<5 { pullDown(&glass, x: -0.7 + Self.squeegee / 2 + Double(i) * (Self.squeegee - 0.05)) }
        #expect(glass.streakShare == 0)
        #expect(glass.wipedShare == 1)
    }

    @Test func aHabLecsuszikDeAzOldottsagMarad() {
        var glass = glass(foamed: true)
        run(&glass, seconds: 5)
        #expect(glass[[0, 2.19]]!.z < 0.1)
        #expect(glass[[0, 1.0]]!.z > 0.95)
        #expect(glass.foamedShare == 1)
    }

    @Test func aCsorgasNemRontjaATisztat() {
        var glass = glass(foamed: true)
        // Egy vízszintes sáv: fölötte hab van, abból csúszna rá.
        glass.pull(from: Blade(center: [-0.8, 1.3], across: [0, 1]), to: Blade(center: [0.8, 1.3], across: [0, 1]), width: Self.squeegee)
        let before = glass.wipedShare
        var dripped = false
        for _ in 0..<600 {
            glass.advance()
            dripped = dripped || !glass.drips.isEmpty
        }
        #expect(dripped)
        #expect(before > 0.15 && glass.wipedShare == before)
    }

    @Test func aNyomHatMasodpercAlattFelszarad() {
        var glass = glass()
        glass.addDrip(at: [0, 2.0], size: 0.01)
        var speeds: [Double] = [], wettest: Float = 0
        for _ in 0..<900 where !glass.drips.isEmpty {
            speeds.append(glass.drips[0].speed)
            glass.advance()
            wettest = max(wettest, glass.cells.map(\.w).max()!)
        }
        #expect(glass.drips.isEmpty, "a cseppnek ki kell futnia az ablakból")
        #expect(speeds.allSatisfy { (0.15...0.4).contains($0) })
        #expect(wettest > 0.2 && wettest <= 0.3)
        run(&glass, seconds: 6.2)
        #expect(glass.cells.allSatisfy { $0.w == 0 })
    }

    @Test func azOsszeeroCseppekEgyesulnek() {
        var glass = glass()
        glass.addDrip(at: [0, 1.5], size: 0.01)
        glass.addDrip(at: [0.005, 1.5], size: 0.01)
        glass.advance()
        #expect(glass.drips.count == 1 && glass.drips[0].size > 0.01)
    }

    @Test func legfeljebbHatvanCsepp() {
        var glass = glass()
        for i in 0..<100 { glass.addDrip(at: [-0.65 + Double(i % 10) * 0.14, 0.4 + Double(i / 10) * 0.18], size: 0.005) }
        #expect(glass.drips.count == 60)
    }

    @Test func aFoltAlattNemOldodikTeljesen() {
        var glass = glass()
        glass.rub(from: [-0.5, 1.2], to: [0.5, 1.2], width: Self.sponge)
        glass.cap([0, 1.2], radius: 0.12, loosened: 0.5)
        #expect(glass[[0, 1.2]]!.y == 0.5 && glass[[0.05, 1.2]]!.y == 0.5 && glass[[0.3, 1.2]]!.y == 1)
    }

    @Test func azOblitesUtanCsillog() {
        var glass = glass(foamed: true)
        pullDown(&glass, x: 0)
        glass.addDrip(at: [0, 2.0], size: 0.01)
        glass.rinse()
        #expect(glass.wipedShare == 1 && glass.streakShare == 0 && glass.drips.isEmpty)
    }

    @Test func ugyanabbolAMagbolUgyanazAzUveg() {
        func play(_ seed: UInt64) -> Glass {
            var glass = glass(foamed: true, seed: seed)
            pullDown(&glass, x: 0)
            run(&glass, seconds: 3)
            return glass
        }
        let a = play(3), b = play(3)
        #expect(!a.drips.isEmpty)
        #expect(a.cells == b.cells && a.drips.map(\.position) == b.drips.map(\.position))
        #expect(glass(seed: 3).cells != glass(seed: 4).cells)
    }

    @Test func azUvegenKivuliMozdulatNemSzamit() {
        var glass = glass(foamed: true)
        let before = glass.cells
        glass.rub(from: [3, 1], to: [4, 5], width: Self.sponge)
        glass.pull(from: Blade(center: [-9, -9], across: [1, 0]), to: Blade(center: [-5, -9], across: [0, 1]), width: Self.squeegee)
        glass.cap([9, 9], radius: 0.2, loosened: 0)
        #expect(glass.cells == before)
        #expect(glass[[0.71, 1]] == nil && glass[[0, 0.29]] == nil)
    }
}
