import Foundation
import MotionKit
import Testing
@testable import FruitStorm

private let loops = (0..<3).map { FruitMusic.loop(wave: $0) }
private let effects = Dictionary(uniqueKeysWithValues: FruitCue.allCases.map { ($0, FruitEffects.canvas(for: $0)) })

private func rms(_ samples: some Collection<Double>) -> Double {
    (samples.reduce(0) { $0 + $1 * $1 } / Double(max(1, samples.count))).squareRoot()
}

private func peak(_ canvas: SoundCanvas) -> Double { max(canvas.left.map(abs).max() ?? 0, canvas.right.map(abs).max() ?? 0) }

@Suite struct FruitSoundTests {
    @Test func mindenJelnekVanHangja() {
        for (cue, sound) in effects {
            let seconds = Double(sound.left.count) / SoundCanvas.rate
            #expect(seconds > 0.1 && seconds < 3.5, "\(cue)")
            #expect(peak(sound) > 0.2, "\(cue)")
            // nem kattan: csöndből indul és csöndbe ér
            for channel in [sound.left, sound.right] {
                #expect(abs(channel.first!) < 0.02 && abs(channel.last!) < 0.02, "\(cue)")
            }
        }
        // a kaktusz szelídebb, mint a szelés és a rúgás
        #expect(peak(effects[.cactus]!) < peak(effects[.slice]!))
        #expect(peak(effects[.cactus]!) < peak(effects[.kick]!))
    }

    @Test func semmiNemTorzit() {
        for sound in loops + Array(effects.values) {
            for channel in [sound.left, sound.right] {
                #expect(channel.allSatisfy { $0.isFinite })
                #expect(channel.map(abs).max()! <= 1.0)
            }
        }
    }

    @Test func aZeneVarratNelkulIsmetlodik() {
        for (wave, music) in loops.enumerated() {
            #expect(music.wraps)
            // 8 ütem, 112 BPM
            #expect(music.left.count == Int((32.0 * 60 / 112 * SoundCanvas.rate).rounded()))
            // a lecsengés átfordul az elejére: az első minta nem csönd
            #expect(abs(music.left[0]) + abs(music.right[0]) > 0.001, "\(wave)")
            for channel in [music.left, music.right] {
                let steps = zip(channel.dropFirst(), channel).map { abs($0 - $1) }.sorted()
                #expect(abs(channel.first! - channel.last!) <= steps[steps.count * 99 / 100], "\(wave)")

                let count = channel.count, window = Int(0.15 * SoundCanvas.rate)
                func change(_ at: Int) -> Double {
                    let before = (at - window..<at).map { channel[($0 + count) % count] }
                    let after = (at..<at + window).map { channel[$0 % count] }
                    return rms(after) / rms(before)
                }
                let inner = (1..<8).map { change($0 * count / 8) }
                #expect(change(0) < inner.max()! * 1.3 && change(0) > inner.min()! * 0.7, "\(wave): \(change(0)) \(inner)")
            }
        }
    }

    @Test func aHullamokZenejeKulonbozik() {
        #expect(loops[0].left != loops[1].left && loops[1].left != loops[2].left && loops[0].left != loops[2].left)
        // egyre teltebb
        let levels = loops.map { rms($0.left + $0.right) }
        #expect(levels[0] > 0.07 && levels[1] > levels[0] * 1.05 && levels[2] > levels[1] * 1.05, "\(levels)")
        // a határon túli hullámszám a szélső sávot adja
        #expect(FruitMusic.loop(wave: 7).left == loops[2].left)
    }
}
