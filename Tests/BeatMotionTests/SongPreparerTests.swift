import AVFoundation
import BeatCore
import Foundation
import Testing
@testable import BeatMotion

@MainActor @Suite struct SongPreparerTests {
    private static func folder() -> URL { FileManager.default.temporaryDirectory.appending(path: "terkep-\(UUID().uuidString)") }

    /// Lábdob 120-as tempóban.
    private static func drums(_ seconds: Double, rate: Double = 22050) -> [Float] {
        (0..<Int(seconds * rate)).map { i in
            let t = (Double(i) / rate).truncatingRemainder(dividingBy: 0.5)
            return Float(0.8 * exp(-t * 25) * sin(2 * .pi * 60 * t))
        }
    }

    private static let map = SongMap(duration: 100, grid: BeatGrid(bpm: 120, anchors: [0], confidence: 1), heard: [0...40])

    @Test func serultFajlFelreKerul() throws {
        let store = SongMapStore(folder: Self.folder())
        defer { try? FileManager.default.removeItem(at: store.folder) }
        let id = UUID()
        #expect(store.load(id) == nil)
        #expect(store.store(Self.map, for: id))
        #expect(store.load(id) == Self.map)
        var newer = Self.map
        newer.version = 99
        store.store(newer, for: id)
        #expect(store.load(id) == nil)
        try Data("nem json".utf8).write(to: store.folder.appending(path: "\(id.uuidString).json"))
        #expect(store.load(id) == nil)
        let names = try FileManager.default.contentsOfDirectory(atPath: store.folder.path)
        #expect(!names.isEmpty && names.allSatisfy { $0.contains("serult") }, "\(names)")
    }

    @Test func aZenetarErintetlenMarad() throws {
        let folder = Self.folder()
        defer { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let library = folder.appending(path: "zenetar.json"), content = Data("zenetár".utf8)
        try content.write(to: library)
        let store = SongMapStore(folder: folder.appending(path: "terkepek")), id = UUID()
        store.add(Self.map, for: id)
        _ = store.load(id)
        store.remove(id)
        #expect(store.load(id) == nil)
        #expect(try Data(contentsOf: library) == content)
    }

    @Test func megszakitasUtanMaradAKeszResz() async throws {
        let store = SongMapStore(folder: Self.folder()), id = UUID()
        defer { try? FileManager.default.removeItem(at: store.folder) }
        // csak az első szakasz készült el, utána megszakították
        await SongPreparer.absorb(samples: Self.drums(20), sampleRate: 22050, from: 0, duration: 60, id: id, store: store)
        let part = try #require(store.load(id))
        #expect(!part.isReady && abs(part.coverage - 1.0 / 3) < 0.01)
        #expect(PreparationPlan.passes(map: part, duration: 60) == [.init(start: 12)])
        await SongPreparer.absorb(samples: Self.drums(48), sampleRate: 22050, from: 12, duration: 60, id: id, store: store)
        #expect(store.load(id)?.isReady == true)
    }

    @Test func aHianyzoReszeketHallgatjaUjra() {
        #expect(PreparationPlan.passes(map: nil, duration: 100) == [.init(start: 0)])
        var map = Self.map
        map.heard = [0...30, 50...80, 82...100]
        #expect(PreparationPlan.passes(map: map, duration: 100) == [.init(start: 22, end: 58)])
        map.heard = [20...100]
        map.danceStart = 20
        #expect(PreparationPlan.passes(map: map, duration: 100).isEmpty)
        #expect(PreparationPlan.progress(map: Self.map, current: 30...60, duration: 100) == 0.6)
        #expect(PreparationPlan.progress(map: nil, current: nil, duration: 100) == 0)
    }

    @Test func aReklamEsATekeresUjSzakasztKezd() {
        var splitter = SegmentSplitter(jumpLimit: 0.5, patience: 2)
        #expect(splitter.observe(offset: 10) == .init())
        #expect(splitter.observe(offset: 10.1) == .init())
        #expect(splitter.observe(offset: nil) == .init(finished: 10.1, reset: true))
        #expect(splitter.observe(offset: nil) == .init(reset: true))
        #expect(splitter.observe(offset: 2) == .init())
        #expect(splitter.observe(offset: 30) == .init(finished: 2, reset: true))
        #expect(splitter.offset == 30)
        _ = splitter.observe(offset: nil)
        _ = splitter.observe(offset: nil)
        #expect(splitter.observe(offset: nil).giveUp)
        // a `--analyze` csak megállásnál vág
        var plain = SegmentSplitter()
        _ = plain.observe(offset: 1)
        #expect(plain.observe(offset: 50) == .init())
    }

    @Test func aSajatFajlLejatszasNelkulElkeszul() async throws {
        let folder = Self.folder()
        defer { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let url = folder.appending(path: "dob.wav")
        do {
            let format = try #require(AVAudioFormat(standardFormatWithSampleRate: 22050, channels: 1))
            let samples = Self.drums(15)
            let buffer = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(samples.count)))
            buffer.frameLength = buffer.frameCapacity
            samples.withUnsafeBufferPointer { buffer.floatChannelData![0].update(from: $0.baseAddress!, count: samples.count) }
            try AVAudioFile(forWriting: url, settings: format.settings).write(from: buffer)
        }
        let preparer = SongPreparer(store: SongMapStore(folder: folder.appending(path: "terkepek")))
        let song = Song(title: "Dob", source: .file(path: url.path), seed: 1)
        preparer.prepare(song: song)
        await preparer.wait()
        #expect(preparer.state == .done)
        #expect(abs((preparer.map?.grid.bpm ?? 0) - 120) < 1 && preparer.player == nil)
        preparer.prepare(song: Song(title: "Nincs", source: .file(path: "/nincs.wav"), seed: 1))
        await preparer.wait()
        if case .failed = preparer.state {} else { Issue.record("\(preparer.state)") }
    }
}
