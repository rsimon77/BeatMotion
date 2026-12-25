import CoreGraphics
@testable import FruitStorm
import Foundation
import SwiftUI
import Testing

/// A Gyümölcsvihar helyszínei. A képek csak a háttérből állnak: üres jelenet, kis méretben.
@MainActor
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

    /// A legjobban eltérő 16×16-os csempe átlagos eltérése: egy kis helyen történő ugrás sem vész el az átlagban.
    /// `width` a kép, illetve a kivágás szélessége.
    private func worstTile(_ a: [UInt8], _ b: [UInt8], width: Int = FruitPlaceTests.width) -> Double {
        let side = 16, columns = width / side + 1
        var sums = [Int](repeating: 0, count: columns * (a.count / 4 / width / side + 1))
        for i in a.indices where a[i] != b[i] {
            let x = i / 4 % width, y = i / 4 / width
            sums[y / side * columns + x / side] += abs(Int(a[i]) - Int(b[i]))
        }
        return Double(sums.max() ?? 0) / Double(side * side * 4)
    }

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

    @Test func aHatterFolytonosanMozog() throws {
        let size = CGSize(width: Self.width, height: Self.height)
        for place in FruitPlace.allCases {
            // Néhány tetszőleges pillanat, a játék valódi órája, és fajtánként néhány elem visszafordulása.
            var times = [0.0, 20, 61.7, 820_000_000]
            for group in place.cycles(size) {
                times += [group.first, group[group.count / 2], group.last].compactMap { $0?.wrap }
            }
            for time in times {
                let change = worstTile(try pixels(place, time: time - 1.0 / 120), try pixels(place, time: time + 1.0 / 120))
                #expect(change < 8, "\(place) \(time)")
            }
            // Ugyanakkor nem állókép.
            #expect(try worstTile(pixels(place, time: 20), pixels(place, time: 23)) > Self.noise, "\(place)")
        }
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
                #expect(change < 8, "\(place) \(mood)")
            }
            #expect(try worstTile(pixels(place, time: 20, mood: 0), pixels(place, time: 20, mood: 2)) > Self.noise, "\(place)")
        }
    }

    @Test func csokkentettMozgasnalHarmadannyiAPeholyEsAPara() {
        #expect(SnowPeaks.flakeCount(still: true) * 3 == SnowPeaks.flakeCount(still: false))
        #expect(Waterfall.mistCount(still: true) * 3 == Waterfall.mistCount(still: false))
    }

    @Test func csokkentettMozgasnalAllnakAMozgoElemek() throws {
        // A fák, a szélmalom és a holdjáró helye; a holdjárót ott nézzük, ahol állva is van.
        let spots: [(FruitPlace, String, ClosedRange<Double>, ClosedRange<Double>, Double)] = [
            (.beach, "pálma", 0.9...1, 0.2...0.5, 20),
            (.waterfall, "bal fa", 0...0.12, 0...0.45, 20),
            (.waterfall, "jobb fa", 0.88...1, 0...0.45, 20),
            (.orchard, "almafa", 0...0.12, 0.33...0.62, 20),
            (.orchard, "szélmalom", 0.42...0.56, 0.3...0.6, 20),
            (.moon, "holdjáró", 0.4...0.5, 0.65...0.74, 38.7),
        ]
        for (place, name, x, y, time) in spots {
            let width = Int(x.upperBound * Double(Self.width)) - Int(x.lowerBound * Double(Self.width))
            func change(still: Bool) throws -> Double {
                try worstTile(region(pixels(place, time: time, still: still), x, y),
                              region(pixels(place, time: time + 2, still: still), x, y), width: width)
            }
            #expect(try change(still: true) < Self.noise, "\(name)")
            #expect(try change(still: false) > Self.noise, "\(name)")
        }
        // A havas kép (fenyők) a hóesés nélkül teljesen áll.
        func scenery(_ time: Double, still: Bool) throws -> [UInt8] {
            try pixels(Canvas { context, size in
                SnowPeaks.scenery(context, size, floor: size.height * 0.9, clock: time, mood: 0, still: still)
            })
        }
        #expect(try worstTile(scenery(20, still: true), scenery(47, still: true)) < Self.noise)
        #expect(try worstTile(region(scenery(20, still: false), 0...0.1, 0.4...0.8), region(scenery(22, still: false), 0...0.1, 0.4...0.8),
                              width: Int(0.1 * Double(Self.width))) > Self.noise)
        // A kertben és a Holdon semmi sem mozdul, a víz és a hóesés viszont jóval szelídebben megmarad.
        for place in [FruitPlace.orchard, .moon] {
            #expect(try worstTile(pixels(place, time: 20, still: true), pixels(place, time: 47, still: true)) < Self.noise, "\(place)")
        }
        for place in [FruitPlace.waterfall, .snow] {
            let calm = difference(try pixels(place, time: 20, still: true), try pixels(place, time: 23, still: true))
            let lively = difference(try pixels(place, time: 20), try pixels(place, time: 23))
            #expect(calm < lively * 0.75, "\(place) \(calm) \(lively)")
        }
    }
}
