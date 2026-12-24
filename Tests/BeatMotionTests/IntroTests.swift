import AVFoundation
import Foundation
import Testing
@testable import BeatMotion

@Suite struct IntroMusicTests {
    static let music = IntroMusic.render()
    private var rate: Double { IntroMusic.sampleRate }

    @Test func lengthIsBetweenFourAndFiveSeconds() {
        let seconds = Double(Self.music.left.count) / rate
        #expect(seconds >= 4 && seconds <= 5)
        #expect(Self.music.left.count == Self.music.right.count)
    }

    @Test func samplesAreFiniteLimitedAndAudible() {
        for channel in [Self.music.left, Self.music.right] {
            #expect(channel.allSatisfy { $0.isFinite })
            let peak = channel.map(abs).max()!
            #expect(peak <= 0.9)
            #expect(peak > 0.5)
            let rms = (channel.reduce(0) { $0 + Double($1 * $1) } / Double(channel.count)).squareRoot()
            #expect(rms > 0.08)
        }
        #expect(Self.music.left != Self.music.right, "sztereó, nem kétszer ugyanaz")
    }

    @Test func startsAndEndsSilentWithoutClicks() {
        for channel in [Self.music.left, Self.music.right] {
            #expect(channel.first == 0)
            #expect(channel.suffix(200).allSatisfy { $0 == 0 })
            #expect(channel.prefix(20).allSatisfy { abs($0) < 0.2 })
            // a lecsengés vége egyre halkabb
            let tail = channel.suffix(Int(0.1 * rate)).map(abs).max()!
            #expect(tail < 0.12)
        }
    }

    @Test func isDeterministic() {
        let again = IntroMusic.render()
        #expect(again.left == Self.music.left && again.right == Self.music.right)
    }

    /// Minden ütésen dob szól: a mély tartomány ereje hirtelen megugrik.
    @Test func kickLandsOnEveryBeat() {
        var low = 0.0
        let k = 1 - exp(-2 * .pi * 130 / rate)
        let bass = Self.music.left.map { sample -> Double in
            low += k * (Double(sample) - low)
            return low
        }
        func energy(_ from: Double, _ to: Double) -> Double {
            let range = max(0, Int(from * rate))..<max(0, Int(to * rate))
            return bass[range].reduce(0) { $0 + $1 * $1 } / Double(max(1, range.count))
        }
        for beat in 0...8 {
            let time = Double(beat) * IntroTimeline.beat
            let after = energy(time, time + 0.06)
            #expect(after > 0.004, "\(beat). ütés")
            #expect(after > 1.8 * energy(time - 0.05, time), "\(beat). ütés")
        }
    }

    @Test @MainActor func wavPlaysBackInMemory() throws {
        let data = IntroMusic.wav(Self.music)
        let player = try AVAudioPlayer(data: data)
        #expect(abs(player.duration - IntroTimeline.duration) < 0.01)
        #expect(player.numberOfChannels == 2)
    }
}

@Suite struct IntroTimelineTests {
    private func at(_ beat: Double, reduceMotion: Bool = false) -> IntroTimeline {
        IntroTimeline(time: beat * IntroTimeline.beat, reduceMotion: reduceMotion)
    }

    @Test func oneWordOnEachOfTheFirstBeats() {
        #expect(at(0.5).word == nil)
        for (beat, text) in [(1.0, "Táncolj!"), (2.0, "Ugorj!"), (3.0, "Nyerj!")] {
            let word = at(beat + 0.4).word
            #expect(word?.text == text)
            #expect(word?.opacity == 1)
            #expect(abs((word?.scale ?? 0) - 1) < 0.08)
            #expect((at(beat + 0.02).word?.scale ?? 0) > 1.4, "nagyban csapódik be")
        }
        #expect(at(4.2).word == nil)
    }

    @Test func tunnelThenLogoAtTheDrop() {
        #expect(at(0).tunnel == 1)
        #expect(at(3.9).tunnel == 1)
        #expect(at(5.5).tunnel == 0)
        #expect(at(3.9).logoOpacity == 0)
        #expect(at(4.3).logoOpacity == 1)
        #expect(at(4.02).logoScale > 1.5)
        #expect(abs(at(5).logoScale - 1) < 0.1)
        #expect(at(4.1).taglineOpacity == 0)
        #expect(at(6).taglineOpacity == 1)
    }

    @Test func everythingIsOverAtTheEnd() {
        #expect(!IntroTimeline(time: 4.7).isFinished)
        let end = IntroTimeline(time: IntroTimeline.duration)
        #expect(end.isFinished)
        #expect(end.contentOpacity == 0)
        #expect(end.word == nil)
        #expect(IntroTimeline(time: IntroTimeline.handoff).contentOpacity == 1)
        #expect(IntroTimeline.duration == 4.8)
    }

    @Test func reducedMotionOnlyFadesTheLogo() {
        for i in 0...48 {
            let frame = IntroTimeline(time: Double(i) / 10, reduceMotion: true)
            #expect(frame.word == nil)
            #expect(frame.tunnel == 0)
            #expect(frame.logoScale == 1)
            #expect(frame.flyers.isEmpty)
            #expect(frame.rings.isEmpty)
            #expect(frame.sparks == nil)
        }
        #expect(IntroTimeline(time: 0, reduceMotion: true).logoOpacity == 0)
        #expect(IntroTimeline(time: 2.4, reduceMotion: true).logoOpacity == 1)
        #expect(IntroTimeline(time: 4.8, reduceMotion: true).logoOpacity * IntroTimeline(time: 4.8, reduceMotion: true).contentOpacity == 0)
    }

    @Test func clockFollowsAudioAndNeverStalls() {
        var clock = IntroClock()
        #expect(clock.time(wall: 0.10, audio: 0.05) == 0.05)
        #expect(clock.time(wall: 0.20, audio: 0.16) == 0.16)
        // a lejátszó a végén nullára ugorhat vagy megállhat: az idő nem mehet visszafelé
        #expect(clock.time(wall: 0.21, audio: 0) == 0.16)
        #expect(clock.time(wall: 0.50, audio: nil) == 0.50)
        // beragadt hang mellett is véget ér
        #expect(clock.time(wall: 6, audio: 0.2) == IntroTimeline.duration)
    }
}

@Suite @MainActor struct IntroAppTests {
    private func library() -> Library {
        Library(file: FileManager.default.temporaryDirectory.appending(path: "beatmotion-intro-\(UUID().uuidString).json"))
    }

    @Test func onlyTheRealStartPlaysTheIntro() {
        #expect(!AppModel(library: library()).isIntroPlaying)
        let model = AppModel(library: library(), playsIntro: true)
        #expect(model.isIntroPlaying)
        #expect(!model.isHome, "a kezdőlap menüparancsai addig nem élnek")
        #expect(!model.isAskingNames, "a neveket csak az intro után kéri")
        model.endIntro()
        #expect(!model.isHome && !model.isAskingNames, "előbb játékot választanak")
        model.goHome()
        #expect(model.isAskingNames)
        #expect(!model.isIntroPlaying)
        #expect(model.isHome)
    }
}
