import CoreGraphics
@testable import FruitStorm
import Foundation
import Metal
import SwiftUI
import Testing

/// A Gyümölcsvihar helyszínei. A képek csak a háttérből állnak: üres jelenet, kis méretben.
@Suite(.serialized, .enabled(if: MTLCreateSystemDefaultDevice() != nil)) @MainActor
struct FruitPlaceTests {
    private static let width = 480, height = 270

    private func pixels(_ place: FruitPlace, time: Double, still: Bool = false, mood: Double = 0) throws -> [UInt8] {
        try pixels(FruitStage(scene: FruitScene(time: time, place: place, mood: mood), players: 2, isSnapshot: true, reduceMotion: still))
    }

    private func pixels(_ view: some View) throws -> [UInt8] {
        let renderer = ImageRenderer(content: view.frame(width: Double(Self.width), height: Double(Self.height)))
        let image = try #require(renderer.cgImage)
        var data = [UInt8](repeating: 0, count: Self.width * Self.height * 4)
        data.withUnsafeMutableBytes { buffer in
            let context = CGContext(data: buffer.baseAddress, width: Self.width, height: Self.height, bitsPerComponent: 8,
                                    bytesPerRow: Self.width * 4, space: CGColorSpaceCreateDeviceRGB(),
                                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
            context?.draw(image, in: CGRect(x: 0, y: 0, width: Self.width, height: Self.height))
        }
        return data
    }

    /// A csatornánkénti átlagos eltérés (0…255).
    private func difference(_ a: [UInt8], _ b: [UInt8]) -> Double {
        Double(zip(a, b).reduce(0) { $0 + abs(Int($1.0) - Int($1.1)) }) / Double(a.count)
    }

    /// Ugyanaz a kép kétszer rajzolva is eltérhet csatornánként 1–2 árnyalattal (a legrosszabb csempén kb. 0,02);
    /// egy valóban mozduló elem ennél nagyságrenddel többet változtat.
    private static let noise = 0.2

    /// A 16×16-os csempék átlagos eltérése: egy kis helyen történő változás sem vész el az átlagban.
    private func tiles(_ a: [UInt8], _ b: [UInt8]) -> [Double] {
        let side = 16, columns = Self.width / side
        var sums = [Int](repeating: 0, count: columns * (Self.height / side + 1))
        for i in a.indices where a[i] != b[i] { sums[i / 4 / Self.width / side * columns + i / 4 % Self.width / side] += abs(Int(a[i]) - Int(b[i])) }
        return sums.map { Double($0) / Double(side * side * 4) }
    }

    private func worstTile(_ a: [UInt8], _ b: [UInt8]) -> Double { tiles(a, b).max() ?? 0 }

    /// A kép egy téglalapja, a méretek arányában megadva.
    private func region(_ data: [UInt8], _ x: ClosedRange<Double>, _ y: ClosedRange<Double>) -> [UInt8] {
        let columns = Int(x.lowerBound * Double(Self.width))..<Int(x.upperBound * Double(Self.width))
        return (Int(y.lowerBound * Double(Self.height))..<Int(y.upperBound * Double(Self.height))).flatMap { row in
            data[(row * Self.width + columns.lowerBound) * 4..<(row * Self.width + columns.upperBound) * 4]
        }
    }

    @Test func mindenHelyszinnekVanMagyarNeve() {
        #expect(FruitPlace.allCases == [.beach, .waterfall, .orchard, .snow, .moon])
        #expect(FruitPlace.allCases.map(\.title) == ["Tengerpart", "Őserdei vízesés", "Gyümölcsöskert", "Havas hegyek", "Holdbázis"])
    }

    @Test func mindenHelyszinMasKepetAd() throws {
        let images = try FruitPlace.allCases.map { try pixels($0, time: 20) }
        for i in images.indices {
            for j in images.indices where j > i {
                #expect(difference(images[i], images[j]) > 20, "\(FruitPlace.allCases[i]) – \(FruitPlace.allCases[j])")
            }
        }
    }

    @Test(arguments: FruitPlace.allCases) func aHatterFolytonosanMozog(_ place: FruitPlace) throws {
        for time in [0.5, 20, 61.7, 7199.5] {
            // Egy gyors szereplő a saját csempéit nagyon átfesti; hogy ő nem ugrik, azt a `LandTests` méri. Itt az ég, a víz és a fények számítanak.
            let changes = tiles(try pixels(place, time: time - 1.0 / 120), try pixels(place, time: time + 1.0 / 120)).sorted()
            #expect(changes[changes.count / 2] < 0.5, "\(place) \(time)")
            #expect(changes.count { $0 > 12 } * 20 < changes.count, "\(place) \(time)")
        }
        // Ugyanakkor nem állókép.
        #expect(try worstTile(pixels(place, time: 20), pixels(place, time: 23)) > Self.noise, "\(place)")
    }

    @Test func aHullamvaltasSimanViszAt() {
        #expect(FruitScene.mood(from: 0, to: 1, elapsed: -1) == 0)
        #expect(FruitScene.mood(from: 0, to: 1, elapsed: 0) == 0)
        #expect(FruitScene.mood(from: 0, to: 1, elapsed: 1.5) == 0.5)
        #expect(FruitScene.mood(from: 0, to: 1, elapsed: 3) == 1)
        #expect(FruitScene.mood(from: 1, to: 2, elapsed: 100) == 2)
        #expect(FruitScene.mood(from: 2, to: 0, elapsed: 0) == 2 && FruitScene.mood(from: 2, to: 0, elapsed: 3) == 0)
        // Lágyan indul.
        #expect(FruitScene.mood(from: 0, to: 1, elapsed: 0.1) < 0.01)
        #expect(FruitScene(wave: 0).mood == 0 && FruitScene(wave: 2).mood == 2)
    }

    @Test func aKozeliHullamertekekKepeAligKulonbozik() throws {
        for place in FruitPlace.allCases {
            for mood in [0.0, 0.5, 0.99, 1.0, 1.98] {
                let change = worstTile(try pixels(place, time: 20, mood: mood), try pixels(place, time: 20, mood: mood + 0.02))
                #expect(change < 12, "\(place) \(mood)")
            }
            #expect(try worstTile(pixels(place, time: 20, mood: 0), pixels(place, time: 20, mood: 2)) > Self.noise, "\(place)")
        }
    }

    /// A víz, a felhők és a szereplők csökkentett mozgásnál is élnek, de jóval szelídebben.
    @Test(arguments: FruitPlace.allCases) func csokkentettMozgasnalSzelidebb(_ place: FruitPlace) throws {
        var calm = 0.0, lively = 0.0
        for time in [6.0, 20, 33] {
            calm += difference(try pixels(place, time: time, still: true), try pixels(place, time: time + 0.5, still: true))
            lively += difference(try pixels(place, time: time), try pixels(place, time: time + 0.5))
        }
        #expect(calm < lively * 0.9, "\(place) \(calm) \(lively)")
    }

    /// Középen, a repülő gyümölcsök mögött a háttér se nem vakító, se nem sötét folt (a Hold fekete ege kivétel).
    @Test(arguments: FruitPlace.allCases, [0.0, 2]) func aGyumolcsokMogottNyugodtAHatter(_ place: FruitPlace, _ mood: Double) throws {
        let middle = region(try pixels(place, time: 20, mood: mood), 0.3...0.7, 0.15...0.6)
        let light = Double(middle.enumerated().filter { $0.offset % 4 != 3 }.reduce(0) { $0 + Int($1.element) }) / Double(middle.count / 4 * 3)
        #expect(light < 225 && (place == .moon || light > 40), "\(place) \(light)")
    }
}
