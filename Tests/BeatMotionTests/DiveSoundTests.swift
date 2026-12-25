import AVFoundation
import BeatCore
import Foundation
import MotionKit
import Testing
@testable import BubbleCore
@testable import BubbleDiver

private func rms(_ samples: some Collection<Float>) -> Double {
    (samples.reduce(0) { $0 + Double($1) * Double($1) } / Double(max(1, samples.count))).squareRoot()
}

private func peak(_ sound: StereoSound) -> Float { max(sound.left.map(abs).max()!, sound.right.map(abs).max()!) }

/// A nulla átmenetek sűrűsége: a hangszín fényességének durva mértéke.
private func brightness(_ samples: [Float]) -> Double {
    let crossings = zip(samples, samples.dropFirst()).count { ($0 < 0) != ($1 < 0) }
    return Double(crossings) / Double(samples.count) * DiveMusic.sampleRate / 2
}

@Suite struct DiveMusicTests {
    static let tracks = Dictionary(uniqueKeysWithValues: DiveMusic.Track.allCases.map { ($0, DiveMusic.render($0)) })
    private var rate: Double { DiveMusic.sampleRate }

    @Test func determinisztikus() {
        for track in [DiveMusic.Track.calm, .wave3] { #expect(DiveMusic.render(track) == Self.tracks[track]) }
    }

    @Test func nincsTorzitasEsNemNema() {
        for (track, music) in Self.tracks {
            #expect(music.left.count == music.right.count)
            #expect(music.left != music.right, "sztereó")
            for channel in [music.left, music.right] {
                #expect(channel.allSatisfy { $0.isFinite })
                #expect(channel.map(abs).max()! < 0.9, "\(track)")
                #expect(rms(channel) > 0.08, "\(track)")
            }
        }
    }

    /// A hurok varratánál nincs kattanás, és a hangerő sem ugrik nagyobbat, mint bármelyik ütemhatáron.
    @Test func aHurokVarrataNemHallatszik() {
        for (track, music) in Self.tracks {
            for channel in [music.left, music.right] {
                let steps = zip(channel.dropFirst(), channel).map { abs($0 - $1) }.sorted()
                #expect(abs(channel.first! - channel.last!) <= steps[steps.count * 99 / 100], "\(track)")

                let count = channel.count, window = Int(0.15 * rate), bars = DiveMusic.bars
                func change(_ at: Int) -> Double {
                    let before = (at - window..<at).map { channel[($0 + count) % count] }
                    let after = (at..<at + window).map { channel[$0 % count] }
                    return rms(after) / rms(before)
                }
                let inner = (1..<bars).map { change($0 * count / bars) }
                #expect(change(0) < inner.max()! * 1.3 && change(0) > min(inner.min()! * 0.7, 0.75), "\(track): \(change(0))")
                // a lecsengés átér az elejére: nem csöndből indul
                #expect(rms(channel.prefix(Int(0.02 * rate))) > 0.02, "\(track)")
            }
        }
    }

    @Test func aSavokHangereJeHasonlo() {
        let levels = Self.tracks.values.map { rms($0.left + $0.right) }
        #expect(levels.max()! / levels.min()! < 1.3, "\(levels)")
    }

    @Test func egyreGyorsabbEsLegalabbNyolcUtem() {
        let tempos = DiveMusic.Track.allCases.map(\.tempo)
        #expect(tempos == [72, 96, 108, 122])
        #expect(DiveMusic.bars >= 8)
        for (track, music) in Self.tracks {
            let seconds = Double(DiveMusic.bars * 4) * 60 / track.tempo
            #expect(abs(Double(music.left.count) / rate - seconds) < 0.001, "\(track)")
        }
    }

    @Test func aDallamDorHangsorbanVanEsEnekelheto() {
        let scale: Set<Int> = [2, 4, 5, 7, 9, 11, 0]
        #expect(DiveMusic.melody.count >= 24)
        #expect(DiveMusic.melody.allSatisfy { scale.contains($0.note % 12) })
        #expect(DiveMusic.melody.allSatisfy { (57...76).contains($0.note) }, "gyerekhang terjedelme")
        #expect(DiveMusic.chords.count == DiveMusic.bars)
        #expect(Set(DiveMusic.chords).count >= 4)
        #expect(DiveMusic.chords.joined().allSatisfy { scale.contains($0 % 12) })
        // ugrás legfeljebb egy oktáv
        #expect(zip(DiveMusic.melody, DiveMusic.melody.dropFirst()).allSatisfy { abs($0.note - $1.note) <= 12 })
    }

    @Test func tompaViziHangzas() {
        for (track, music) in Self.tracks { #expect(brightness(music.left) < 2_500, "\(track)") }
    }
}

@Suite struct DiveEffectTests {
    static let effects = Dictionary(uniqueKeysWithValues: DiveCue.allCases.map { ($0, DiveCue.render($0)) })
    private var rate: Double { DiveMusic.sampleRate }

    @Test func determinisztikus() {
        for cue in DiveCue.allCases { #expect(DiveCue.render(cue) == Self.effects[cue], "\(cue)") }
    }

    @Test func nincsTorzitasNemNemaEsNemKattan() {
        for (cue, sound) in Self.effects {
            #expect(sound.left.count == sound.right.count)
            #expect(sound.left.allSatisfy { $0.isFinite } && sound.right.allSatisfy { $0.isFinite })
            #expect(peak(sound) <= 0.95 && peak(sound) > 0.2, "\(cue)")
            #expect(abs(sound.left.first!) < 0.02 && abs(sound.left.last!) < 0.02, "\(cue)")
        }
    }

    @Test func aRepedesHalk() {
        #expect(peak(Self.effects[.crack]!) < peak(Self.effects[.impact]!) / 2)
        #expect(peak(Self.effects[.crack]!) < peak(Self.effects[.seal]!) / 2)
    }

    @Test func aHosszak() {
        func seconds(_ cue: DiveCue) -> Double { Double(Self.effects[cue]!.left.count) / rate }
        #expect(seconds(.approach) == 4.0)
        #expect(abs(seconds(.flood) - 2) < 0.3)
        #expect(seconds(.seal) < 0.6 && seconds(.crack) < 0.6)
        #expect(seconds(.lose) < 3.5 && seconds(.win) < 3.5)
    }

    @Test func aKozeledesAVegenALegerosebb() {
        let left = Self.effects[.approach]!.left, half = Int(0.5 * rate)
        let levels = stride(from: 0, to: left.count, by: half).map { rms(left[$0..<min($0 + half, left.count)]) }
        #expect(levels.last! == levels.max()!)
        #expect(zip(levels, levels.dropFirst()).allSatisfy { $1 > $0 * 0.9 }, "\(levels)")
        #expect(levels.last! > 4 * levels.first!)
    }
}

@Suite struct DiveCueTests {
    private struct Step { var old: Dive, new: Dive, cues: [DiveCue] }

    /// Egy teljes merülés képkockánként; a `plays` mondja meg, mikor tartja a lékekre a kezét-lábát.
    private static func play(seed: UInt64 = 1, plays: (Dive) -> Bool) -> [Step] {
        let space = BodySpace(torso: 0.24, hipHeight: 0.45, homeX: 0.5)
        var dive = Dive(map: StageMap(spaces: [space]), difficulty: .easy, hasLegs: [true], start: 0, seed: seed)
        var steps: [Step] = [], time = 0.0
        while !dive.isFinished, time < 200 {
            var points: [Joint: SIMD2<Double>] = [:]
            for (joint, p) in NeonFigure.neutral.joints { points[joint] = space.image(SIMD2(Double(p.x), Double(p.y))) }
            points[.leftElbow] = nil
            points[.rightElbow] = nil
            if plays(dive) {
                var hands: [Limb] = [.leftHand, .rightHand], feet: [Limb] = [.leftFoot, .rightFoot]
                for leak in dive.leaks {
                    guard let limb = leak.isFoot ? feet.popLast() : hands.popLast() else { continue }
                    points[limb.joint] = space.image(leak.center)
                }
            }
            time += 1.0 / 30
            let old = dive
            dive.add([BodyPose(time: time, points: points)], time: time)
            steps.append(Step(old: old, new: dive, cues: DiveCue.cues(from: old, to: dive)))
        }
        return steps
    }

    private static let good = play { _ in true }
    private static let idle = play { _ in false }

    private func count(_ cue: DiveCue, _ steps: [Step]) -> Int { steps.count { $0.cues.contains(cue) } }

    @Test func valtozasNelkulNincsJelzes() {
        #expect(DiveCue.cues(from: Self.good[0].old, to: Self.good[0].old) == [])
    }

    @Test func egyKepenEgyJelzesbolCsakEgy() {
        for step in Self.good + Self.idle { #expect(Set(step.cues).count == step.cues.count) }
    }

    @Test func hullamLekEsBetomes() {
        #expect(count(.waveStart, Self.good) == 3)
        for step in Self.good {
            let known = Set(step.old.leaks.map(\.id))
            let opened = step.new.leaks.filter { !known.contains($0.id) }
            #expect(step.cues.contains(.crack) == opened.contains { $0.kind == .crack })
            #expect(step.cues.contains(.impact) == opened.contains { $0.kind == .impact })
            #expect((step.cues.contains(.seal) || step.cues.contains(.impactSealed)) == (step.new.sealed > step.old.sealed))
        }
        // van olyan kép, ahol egyszerre több repedés nyílik
        #expect(Self.good.contains { step in step.new.leaks.count - step.old.leaks.count > 1 && step.cues == [.crack] })
    }

    @Test func nagyAllatEsMeglepetes() {
        #expect(count(.approach, Self.good) == 2)
        #expect(count(.impact, Self.good) == 2)
        #expect(count(.impactSealed, Self.good) == 2)
        #expect(count(.surpriseAppears, Self.good) == 2)
        #expect(count(.surpriseCaught, Self.good) == 2)
        #expect(count(.flood, Self.good) == 0)
    }

    @Test func gyozelemEgyszerAVegen() {
        #expect(count(.win, Self.good) == 1)
        #expect(Self.good.last!.cues.contains(.win))
        #expect(count(.lose, Self.good) == 0)
    }

    @Test func kimaradtLeknelBetorAViz() {
        #expect(count(.flood, Self.idle) > 2)
    }

    @Test func veresegnelCsakAVereseg() {
        #expect(Self.idle.last!.new.isLost && Self.idle.last!.new.isFinished)
        #expect(count(.lose, Self.idle) == 1)
        #expect(count(.win, Self.idle) == 0)
        let index = Self.idle.firstIndex { $0.new.isLost }!
        #expect(Self.idle[index].cues == [.lose])
        #expect(Self.idle[(index + 1)...].allSatisfy { $0.cues.isEmpty })
    }
}

struct DiveSoundPlaybackTests {
    /// Lejátszás nélkül: a rendszer lejátszója elfogadja az elkészült hangokat.
    @Test(arguments: DiveCue.allCases) func aLejatszoBetolti(cue: DiveCue) throws {
        let player = try AVAudioPlayer(data: DiveCue.render(cue).wav(sampleRate: DiveMusic.sampleRate))
        #expect(player.duration > 0.05 && player.numberOfChannels == 2)
    }
}
