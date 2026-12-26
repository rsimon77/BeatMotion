import AppKit
import BeatCore
@testable import BeatMotion
import FoamCore
@testable import FoamParade
import Foundation
import MotionKit
import SwiftUI
import Testing

@MainActor
struct FoamDemoTests {
    @Test func aDemobanMindenLenyegesLatszik() throws {
        let demo = try #require(FoamDemo())
        let events = demo.highlights
        #expect(events.contains { if case .pane(_, .foamed) = $0 { true } else { false } })
        #expect(events.contains { if case .pigeonLanded = $0 { true } else { false } })
        #expect(events.contains { if case .pigeonLeft(_, chased: true) = $0 { true } else { false } })
        #expect(events.count { if case .bigPull = $0 { true } else { false } } == 2)
        #expect(events.contains(.rise(to: 1)))
        // A részletek nem fedik egymást, és minden képkocka pontosan egyszer jön.
        let frames = (75..<765).compactMap { demo.frame(at: Double($0) / FrameRecorder.rate) }
        #expect(frames.count == 690 && zip(frames, frames.dropFirst()).allSatisfy { $0 < $1 } && demo.starts.allSatisfy { $0 > 0 })
        #expect(demo.frame(at: 1) == nil && demo.frame(at: 26) == nil)
        // A folyamatos hangok mellett is pontosan 30 mp, és nem torzít.
        let sound = demo.sound()
        #expect(abs(Double(sound.left.count) / SoundCanvas.rate - 30) < 0.01)
        #expect(sound.left.allSatisfy { abs($0) <= 1 } && sound.left.contains { abs($0) > 0.1 })
    }

    @Test func aMintakepekElkeszulnek() throws {
        let directory = FileManager.default.temporaryDirectory.appending(path: "hab-kepek-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: directory) }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        var names: [String] = []
        try FoamSnapshots.moments(players: 2) { name, view in
            names.append(name)
            let renderer = ImageRenderer(content: view.environment(\.isSnapshot, true).frame(width: 480, height: 270))
            let image = try #require(renderer.cgImage), file = directory.appending(path: "\(name).png")
            try #require(NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])).write(to: file)
            #expect(try #require(try file.resourceValues(forKeys: [.fileSizeKey]).fileSize) > 5000, "\(name)")
        }
        #expect(Set(names) == ["habozas", "lehuzas", "buborek", "nagy-lehuzas", "emelkedes", "emelkedes-nyugodt", "galamb", "szel", "szel-nyugodt", "eredmeny"])
    }

    @Test func aHabDemonakIsVanKapcsoloja() {
        #expect(Command(["BeatMotion", "--demo-sound", "foam", "/tmp/x.wav"]) == .demoSound("foam", into: "/tmp/x.wav"))
    }
}
