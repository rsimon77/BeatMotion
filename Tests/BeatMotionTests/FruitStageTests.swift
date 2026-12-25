import AppKit
import BeatCore
import CoreGraphics
import FruitCore
@testable import FruitStorm
import Foundation
import MotionKit
import SwiftUI
import Testing

/// A Gyümölcsvihar látványa. `FRUIT_SNAPSHOT_DIR` megadásával a képek megnézhetők maradnak.
@MainActor
struct FruitStageTests {
    private let kept = ProcessInfo.processInfo.environment["FRUIT_SNAPSHOT_DIR"].map { URL(filePath: $0) }

    /// A gyümölcs egymagában, egy átlátszó négyzet közepén.
    private func pixels(_ kind: FruitKind, half: Double? = nil) throws -> [UInt8] {
        let renderer = ImageRenderer(content: Canvas { context, _ in
            var context = context
            context.translateBy(x: 100, y: 100)
            if let half { FruitArt.half(context, kind, radius: 60, side: half) } else { FruitArt.whole(context, kind, radius: 60) }
        }.frame(width: 200, height: 200))
        let image = try #require(renderer.cgImage)
        var data = [UInt8](repeating: 0, count: 200 * 200 * 4)
        data.withUnsafeMutableBytes { buffer in
            let context = CGContext(data: buffer.baseAddress, width: 200, height: 200, bitsPerComponent: 8, bytesPerRow: 800,
                                    space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
            context?.draw(image, in: CGRect(x: 0, y: 0, width: 200, height: 200))
        }
        return data
    }

    private func opaque(_ data: [UInt8]) -> Int { stride(from: 3, to: data.count, by: 4).count { data[$0] > 200 } }

    @Test func mindenGyumolcsnekVanRajza() throws {
        let drawn = try FruitKind.allCases.map { try pixels($0) }
        for (kind, data) in zip(FruitKind.allCases, drawn) {
            // A test legalább a sugár-kör jó részét kitölti, a fél pedig kisebb, de látható.
            #expect(opaque(data) > 4000, "\(kind)")
            guard kind != .cactus else { continue }
            let half = try pixels(kind, half: 1)
            #expect(opaque(half) > 1500 && opaque(half) < opaque(data) && half != data, "\(kind)")
        }
        #expect(Set(drawn).count == FruitKind.allCases.count)
    }

    @Test func aKepekElkeszulnek() throws {
        let directory = kept ?? FileManager.default.temporaryDirectory.appending(path: "fruit-\(UUID().uuidString)")
        defer { if kept == nil { try? FileManager.default.removeItem(at: directory) } }
        // Megnézésre teljes méretben, különben kicsiben, hogy a teszt gyors legyen.
        let small = [("1920", CGSize(width: 480, height: 270)), ("1280", CGSize(width: 320, height: 180))]
        if kept == nil {
            try FruitSnapshots.write(to: directory, sizes: small, image: quickly)
        } else {
            try FruitSnapshots.write(to: directory)
        }
        let least = kept == nil ? 5_000 : 50_000
        for width in [1920, 1280] {
            for name in ["hullam-1", "hullam-2", "hullam-3", "kaktusz", "oriasdinnye", "nyugodt"] {
                let file = directory.appending(path: "gyumolcs-\(name)-\(width).png")
                let size = try #require(try file.resourceValues(forKeys: [.fileSizeKey]).fileSize, "\(name)")
                #expect(size > least)
            }
        }
        for place in FruitPlace.allCases where place != .beach {
            for name in ["\(place.rawValue)-1920", "\(place.rawValue)-1280", "\(place.rawValue)-nyugodt"] {
                let file = directory.appending(path: "gyumolcs-hely-\(name).png")
                let size = try #require(try file.resourceValues(forKeys: [.fileSizeKey]).fileSize, "\(name)")
                #expect(size > least)
            }
        }
        for place in FruitPlace.allCases {
            let file = directory.appending(path: "gyumolcs-hely-\(place.rawValue)-kaktusz.png")
            #expect(try #require(try file.resourceValues(forKeys: [.fileSizeKey]).fileSize) > least, "\(place)")
        }
        if let kept {
            try catalog(kept)
            try extras(kept)
        }
    }

    /// Ablak és várakozás nélküli képírás.
    private func quickly(_ view: AnyView, _ size: CGSize, _ url: URL) throws {
        let renderer = ImageRenderer(content: view.frame(width: size.width, height: size.height))
        let image = try #require(renderer.cgImage)
        try #require(NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])).write(to: url)
    }

    private func box(_ x: Double) -> Outline { Outline(loops: [[[x - 0.2, 0], [x + 0.2, 0], [x, 1.8]]]) }

    @Test func azOriasFeleiAJatekosokHelyetKovetik() {
        #expect(FruitStage.leftPlayer([box(-1.4), box(1.4)]) == 0)
        #expect(FruitStage.leftPlayer([box(1.4), box(-1.4)]) == 1)
        #expect(FruitStage.leftPlayer([box(1.4), nil]) == 0 && FruitStage.leftPlayer([]) == 0)
    }

    @Test func azOriasTalalataiLatszanak() throws {
        func ring(_ players: Int, _ hits: [Int], swapped: Bool = false) throws -> Data {
            let giant = Fruit(id: 3, kind: .giant, player: 0, move: nil, start: 8, flight: 4, radius: 0.7, target: [0, 1.7], enterX: 0)
            let outlines = swapped ? [box(1.4), box(-1.4)] : [box(-1.4), box(1.4)]
            let scene = FruitScene(fruits: [giant], outlines: Array(outlines.prefix(players)), time: 10, giantHits: hits)
            let renderer = ImageRenderer(content: FruitStage(scene: scene, players: players, isSnapshot: true).frame(width: 640, height: 360))
            return try #require(renderer.cgImage?.dataProvider?.data as Data?)
        }
        #expect(try ring(2, [1, 0]) != ring(2, [0, 0]))
        #expect(try ring(2, [1, 0]) != ring(2, [0, 1]))
        #expect(try Set([ring(1, [0]), ring(1, [1]), ring(1, [2])]).count == 3)
    }

    @Test func azElrugottGyumolcsNemEsikVisszaEsElhalvanyul() {
        for direction: SIMD2<Double> in [[0, 1], [1, 0], [-0.7, -0.7]] {
            let heights = (0...40).map { FruitStage.kickOffset(direction, age: Double($0) / 20, scale: 100).y }
            #expect(zip(heights, heights.dropFirst()).allSatisfy { $1 < $0 }, "\(direction)")
        }
        #expect(FruitStage.kickOpacity(age: 0.5) == 1)
        #expect(FruitStage.kickOpacity(age: FruitStage.effectTime - 0.1) < 0.3 && FruitStage.kickOpacity(age: FruitStage.effectTime) == 0)
    }

    @Test func aGurulasSzogeATalalatkorNemUgrik() {
        let melon = Fruit(id: 5, kind: .melon, player: 1, move: nil, start: 8, flight: 3, radius: 0.19, target: [1.8, 0.2], enterX: 3.4)
        let stage = FruitStage(scene: FruitScene(), players: 2, isSnapshot: true, reduceMotion: false)
        #expect(abs(stage.kickAngle(melon, hitAt: 9.9, age: 0, toward: [1, 0]) - stage.angle(melon, at: 9.9)) < 1e-9)
    }

    /// Csak megnézésre: szétvágott óriásdinnye és egyjátékos kép.
    private func extras(_ directory: URL) throws {
        let giant = Fruit(id: 3, kind: .giant, player: 0, move: nil, start: 8, flight: 4, radius: 0.45, target: [0, 1.8],
                          enterX: 0, state: .hit(time: 9.7, direction: [0.3, 1], player: 0))
        let kiwi = Fruit(id: 4, kind: .kiwi, player: 0, move: nil, start: 8.7, flight: 2.6, radius: 0.16, target: [-0.6, 1.6], enterX: -0.8)
        let waiting = Fruit(id: 6, kind: .giant, player: 0, move: nil, start: 8, flight: 4, radius: 0.7, target: [0, 1.7], enterX: 0)
        let kicked = Fruit(id: 7, kind: .melon, player: 0, move: nil, start: 8, flight: 3, radius: 0.19, target: [-1.8, 0.2],
                           enterX: -3.4, state: .hit(time: 9.6, direction: [0.1, 1], player: 0))
        let person = FruitSnapshots.outline(.bothHandsUp, x: 0)
        let apart = [FruitSnapshots.outline(.leftHandUp, x: -1.4)]
        for (name, players, fruits, outlines, hits) in [
            ("orias-talalat", 2, [giant], [], []), ("egyedul", 1, [kiwi], [], []), ("orias-egyedul-1", 1, [waiting], [person], [1]),
            ("orias-egyedul-2", 1, [waiting], [person], [2]), ("rugas-fel", 2, [kicked], apart, []),
        ] {
            let scene = FruitScene(fruits: fruits, outlines: outlines, time: 10, wave: 3, giantHits: hits)
            let view = AnyView(FruitStage(scene: scene, players: players, isSnapshot: true))
            try SnapshotImage.write(view, size: CGSize(width: 1280, height: 720), to: directory.appending(path: "gyumolcs-\(name).png"))
        }
    }

    /// Csak megnézésre: minden gyümölcs egészben és félbevágva, egy lapon.
    private func catalog(_ directory: URL) throws {
        let view = AnyView(Canvas { context, _ in
            for (i, kind) in FruitKind.allCases.enumerated() {
                var top = context
                top.translateBy(x: 110 + Double(i) * 210, y: 140)
                FruitArt.whole(top, kind, radius: 80)
                guard kind != .cactus else { continue }
                for side in [-1.0, 1.0] {
                    var half = context
                    half.translateBy(x: 110 + Double(i) * 210 + side * 45, y: 380)
                    FruitArt.half(half, kind, radius: 75, side: side)
                }
            }
        })
        try SnapshotImage.write(view, size: CGSize(width: 1900, height: 500), to: directory.appending(path: "gyumolcs-katalogus.png"))
    }
}
