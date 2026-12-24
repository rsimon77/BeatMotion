import AVFoundation
import AppKit
import BeatCore
import BubbleDiver
import MotionKit
import QuartzCore
import SwiftUI

/// Indító intro: élőben rajzolt, saját zenéjű 4,8 másodperc a kezdőlap előtt. Bármely gombra átugrik.
struct IntroView: View {
    let onEnd: @MainActor () -> Void
    @State private var show = IntroShow()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation) { _ in
            IntroLayout(frame: IntroTimeline(time: show.time(), reduceMotion: reduceMotion), clock: { show.time() })
        }
        .ignoresSafeArea()
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("BeatMotion bevezető. Mozdulj a zenére! Bármelyik gombbal tovább.")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { skip() }
        .task { await run() }
        .onDisappear { show.removeMonitor() }
    }

    private func run() async {
        show.watchInput(skip)
        await show.start()
        while !Task.isCancelled, !show.isOver, show.time() < IntroTimeline.handoff {
            try? await Task.sleep(for: .milliseconds(20))
        }
        finish()
    }

    private func skip() {
        show.fadeOut()
        finish()
    }

    private func finish() {
        guard !show.isOver else { return }
        show.isOver = true
        show.removeMonitor()
        onEnd()
    }
}

/// A lejátszó, az óra és a billentyűfigyelés; a nézet újraépítései között is megmarad.
@MainActor
private final class IntroShow {
    var isOver = false
    private var player: AVAudioPlayer?
    private var clock = IntroClock()
    private var started: CFTimeInterval?
    private var monitor: Any?

    /// Az intro ideje; amíg a hang készül, nulla.
    func time() -> Double {
        guard let started else { return 0 }
        let audio = player.flatMap { $0.isPlaying ? $0.currentTime : nil }
        return clock.time(wall: CACurrentMediaTime() - started, audio: audio)
    }

    func start() async {
        // az árnyalók fordítása előre, hogy a kép ne maradjon le a zenéről
        _ = NeonPipeline.shared
        OceanStage.prepare()
        let data = await Task.detached(priority: .userInitiated) { IntroMusic.wav(IntroMusic.render()) }.value
        guard !isOver, !Task.isCancelled else { return }
        player = try? AVAudioPlayer(data: data)
        player?.volume = 0.6
        player?.play()
        started = CACurrentMediaTime()
    }

    func fadeOut() {
        guard let player else { return }
        player.setVolume(0, fadeDuration: 0.2)
        // a feladat a lejátszót is életben tartja, amíg el nem halkul
        Task {
            try? await Task.sleep(for: .milliseconds(250))
            player.stop()
        }
    }

    func watchInput(_ skip: @escaping @MainActor () -> Void) {
        guard monitor == nil else { return }
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .leftMouseDown, .rightMouseDown]) { event in
            // a ⌘Q és társai a szokott módon működnek
            if event.type == .keyDown, event.modifierFlags.contains(.command) { return event }
            // az ablak fejlécének gombjai (bezárás, teljes képernyő) is élnek
            if event.type != .keyDown,
               MainActor.assumeIsolated({ event.window.map { !$0.contentLayoutRect.contains(event.locationInWindow) } ?? false }) {
                return event
            }
            MainActor.assumeIsolated { skip() }
            return nil
        }
    }

    func removeMonitor() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
    }
}

/// Az intro egy képkockája.
struct IntroLayout: View {
    let frame: IntroTimeline
    /// Élőben a pálya minden képkockánál ebből kéri az időt; állóképnél a `frame` ideje marad.
    var clock: (@MainActor () -> Double)?

    private static let turquoise = Color(red: 0.184, green: 0.902, blue: 0.827)
    private static let purple = Color(red: 0.706, green: 0.420, blue: 1.0)
    private static let wordColors = [Theme.gold, turquoise, Theme.sun]

    var body: some View {
        GeometryReader { geometry in
            let size = geometry.size
            // 1920×1080-ra tervezve
            let unit = min(size.width / 1920, size.height / 1080)
            ZStack {
                backdrop
                flyers(size: size, unit: unit)
                burst(size: size, unit: unit)
                if let word = frame.word { wordView(word, unit: unit) }
                logo(unit: unit)
                if !frame.reduceMotion, frame.time < IntroTimeline.drop {
                    Text("Bármelyik gomb: tovább")
                        .font(Theme.body(30 * unit)).foregroundStyle(Theme.text.opacity(0.7))
                        .shadow(color: .black, radius: 4)
                        .position(x: size.width / 2, y: size.height - 46 * unit)
                }
            }
            .frame(width: size.width, height: size.height)
            .clipped()
        }
    }

    @ViewBuilder private var backdrop: some View {
        if frame.reduceMotion {
            LinearGradient(colors: [Theme.night, Theme.dusk, Theme.night], startPoint: .top, endPoint: .bottom)
        } else {
            let clock = clock, still = frame.time
            NeonStage(id: "intro", scene: { _ in Self.scene(at: clock?() ?? still) })
                .equatable()
            // a kinyíló világ visszahúzódik a felirat mögött
            Theme.night.opacity(0.14 * (1 - frame.tunnel))
        }
    }

    /// A játék saját világa: fényalagút, majd a naplementés út.
    private static func scene(at time: Double) -> SceneState {
        let frame = IntroTimeline(time: time)
        let players = PlayerID.allCases.prefix(2).map { SceneState.Player(id: $0, events: [], pose: nil) }
        var scene = SceneState(songTime: 20 + frame.sceneTime, beat: frame.beats, players: players, seed: 7,
                               sound: SoundProfile(energy: 0.8, bass: 0.7, brightness: 0.45, punch: 0.7))
        // cukorkaország: a legvidámabb világ fogadja a gyerekeket
        scene.place = .candyLand
        scene.section = .intense
        scene.intro = frame.tunnel
        scene.loudness = 0.9
        return scene
    }

    // MARK: Alakzatok, gyűrűk, szikrák

    private static let shapes = ["star.fill", "🦄", "heart.fill", "🍩", "music.note", "🐸", "bolt.fill", "🍕",
                                 "star.fill", "🐙", "music.note", "🍉", "heart.fill"]

    private func flyers(size: CGSize, unit: CGFloat) -> some View {
        ForEach(frame.flyers) { flyer in
            let p = flyer.progress
            // közelítve gyorsul és nő, mintha elrepülne mellettünk
            let reach = 0.10 + 0.62 * p * p + 0.12 * p
            let name = Self.shapes[flyer.id % Self.shapes.count]
            let color = [Theme.gold, Self.turquoise, Theme.sun, Self.purple][flyer.id % 4]
            let side = (70 + 240 * p * p) * unit
            Group {
                if name.contains(".") {
                    Image(systemName: name).resizable().scaledToFit().frame(width: side, height: side)
                        .foregroundStyle(color).neon(color, radius: 22 * unit)
                } else {
                    Text(name).font(.system(size: side)).shadow(color: color, radius: 18 * unit)
                }
            }
            .rotationEffect(.radians((p - 0.5) * (flyer.id % 2 == 0 ? 1.6 : -1.6)))
            .opacity(min(1, p * 5) * min(1, (1 - p) * 4) * frame.contentOpacity)
            .position(x: size.width / 2 + cos(flyer.angle) * reach * size.width * 0.78,
                      y: size.height / 2 + sin(flyer.angle) * reach * size.height * 0.95)
        }
    }

    private func burst(size: CGSize, unit: CGFloat) -> some View {
        let centre = CGPoint(x: size.width / 2, y: size.height * 0.46)
        return Canvas { context, _ in
            for (i, p) in frame.rings.enumerated() {
                let r = (80 + 1100 * (1 - pow(1 - p, 2))) * unit
                let ring = Path(ellipseIn: CGRect(x: centre.x - r, y: centre.y - r * 0.62, width: 2 * r, height: 1.24 * r))
                let color = i % 2 == 0 ? Theme.gold : Self.turquoise
                context.stroke(ring, with: .color(color.opacity(0.28 * (1 - p))), lineWidth: 38 * unit * (1 - p))
                context.stroke(ring, with: .color(color.opacity(0.95 * (1 - p))), lineWidth: 9 * unit * (1 - p) + 1)
            }
            guard let p = frame.sparks else { return }
            var rng = SplitMix64(seed: 4_800)
            func random() -> Double { Double(rng.next() >> 11) * 0x1p-53 }
            let colors = [Theme.gold, Theme.sun, Self.turquoise, Self.purple, .white]
            for i in 0..<90 {
                let angle = random() * 2 * .pi, speed = 0.35 + 0.65 * random()
                let fly = (1 - pow(1 - p, 3)) * speed * 1050 * unit
                let fall = 260 * p * p * unit
                func point(_ d: Double) -> CGPoint {
                    CGPoint(x: centre.x + cos(angle) * d * 1.25, y: centre.y + sin(angle) * d * 0.75 + fall)
                }
                var line = Path()
                line.move(to: point(max(0, fly - 60 * unit * (1 - p))))
                line.addLine(to: point(fly))
                context.stroke(line, with: .color(colors[i % colors.count].opacity(1 - p * p)),
                               style: StrokeStyle(lineWidth: (4 + 8 * random()) * unit * (1 - 0.5 * p), lineCap: .round))
            }
        }
        .opacity(frame.contentOpacity)
    }

    // MARK: Feliratok

    private func wordView(_ word: IntroTimeline.Word, unit: CGFloat) -> some View {
        let color = Self.wordColors[word.index]
        return chunky(word.text, size: 230 * unit, colors: [.white, color], glow: color, unit: unit)
            .rotationEffect(.degrees(word.index == 1 ? 5 : -5))
            .scaleEffect(word.scale)
            .opacity(word.opacity)
    }

    private func logo(unit: CGFloat) -> some View {
        ZStack {
            // puha sötét folt: a felirat a világos tájon is kiugrik
            Ellipse()
                .fill(RadialGradient(colors: [Theme.night.opacity(0.78), Theme.night.opacity(0)], center: .center,
                                     startRadius: 0, endRadius: 500 * unit))
                .frame(width: 1000 * unit, height: 1000 * unit)
                .scaleEffect(x: 2, y: 0.55)
                .opacity(frame.logoOpacity)
                .offset(y: -40 * unit)
            title(unit: unit)
        }
        .opacity(frame.contentOpacity)
    }

    private func title(unit: CGFloat) -> some View {
        VStack(spacing: 34 * unit) {
            chunky("BeatMotion", size: 196 * unit, colors: [.white, Theme.gold, Theme.sun], glow: Theme.sun, unit: unit)
                .scaleEffect(frame.logoScale)
                .opacity(frame.logoOpacity)
            Text("Mozdulj a zenére!")
                .font(Theme.display(66 * unit))
                .foregroundStyle(Theme.text)
                .padding(.horizontal, 48 * unit).padding(.vertical, 18 * unit)
                .background(Theme.night.opacity(0.82), in: Capsule(style: .circular))
                .overlay(Capsule(style: .circular).strokeBorder(Self.turquoise, lineWidth: 5 * unit)
                    .shadow(color: Self.turquoise, radius: 12 * unit))
                .opacity(frame.taglineOpacity)
        }
        .frame(maxHeight: .infinity)
        .padding(.bottom, 80 * unit)
    }

    /// Vastag, térhatású neonfelirat, ami bármilyen háttér előtt olvasható.
    private func chunky(_ text: String, size: CGFloat, colors: [Color], glow: Color, unit: CGFloat) -> some View {
        let label = Text(text).font(Theme.display(size)).lineLimit(1).fixedSize()
        return ZStack {
            // sötét körvonal és mélység: eltolt másolatok a betűk mögött
            ForEach(0..<16, id: \.self) { i in
                let angle = Double(i) / 16 * 2 * .pi
                label.foregroundStyle(Theme.night)
                    .offset(x: cos(angle) * 9 * unit, y: sin(angle) * 9 * unit + 8 * unit)
            }
            label.foregroundStyle(LinearGradient(colors: colors, startPoint: .top, endPoint: .bottom))
        }
        .compositingGroup()
        .neon(glow, radius: 42 * unit)
    }
}
