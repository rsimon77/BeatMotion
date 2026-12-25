import AppKit
import AVFoundation
import MotionKit
import SwiftUI

struct SettingsView: View {
    let library: Library
    /// A táncos kamerapróba indítása.
    var handTrial: () -> Void = {}
    @Environment(\.dismiss) private var dismiss
    @Environment(\.isSnapshot) private var isSnapshot
    @State private var isTesting = false
    @State private var flash = false
    @State private var cameras: [(id: String, name: String)] = []

    var body: some View {
        @Bindable var library = library
        VStack(alignment: .leading, spacing: 12) {
            Text("Beállítások").font(Theme.display(36)).accessibilityAddTraits(.isHeader)

            // Két oszlopban, hogy a legkisebb ablakban is elférjen.
            HStack(alignment: .top, spacing: 40) {
                VStack(alignment: .leading, spacing: 16) {

                    section("Ugrálás", "Esti játékhoz kikapcsolható, hogy ne dübörögjön a padló.") {
                        switchButton("Ugrálás", isOn: library.settings.jumpingAllowed) {
                            library.settings.jumpingAllowed.toggle()
                        }
                    }

                    section("Automatikus szintváltás", "Kikapcsolva végig az a fokozat marad, amelyiket a kezdésnél választottátok.") {
                        switchButton("Automatikus szintváltás", isOn: library.settings.levelsUp) {
                            library.settings.levelsUp.toggle()
                        }
                    }

                    section("Kamerakép játék közben", "Kikapcsolva is figyeli a mozdulatokat.") {
                        switchButton("Kamerakép játék közben", isOn: library.settings.showsCamera) {
                            library.settings.showsCamera.toggle()
                        }
                    }

                    section("Videó játék közben",
                            "Kikapcsolva a zene tovább szól. A YouTube szabályai miatt a videó kicsiben a sarokban marad.") {
                        switchButton("Videó játék közben", isOn: library.settings.showsVideo) {
                            library.settings.showsVideo.toggle()
                        }
                    }

                }
                VStack(alignment: .leading, spacing: 12) {
                    section("TV késleltetése: \(Int((library.settings.screenDelay * 1000).rounded())) ms",
                            "Indítsd el a tesztet, és állítsd a csúszkát addig, amíg a koppanás és a villanás egyszerre jön.") {
                        EmptyView()
                    }
                    HStack(spacing: 20) {
                        delayControl
                        Button(isTesting ? "Teszt leállítása" : "Teszt indítása") { isTesting.toggle() }
                            .buttonStyle(.big)
                        Circle().fill(flash ? Theme.gold : Theme.night)
                            .overlay(Circle().strokeBorder(Theme.line, lineWidth: 2))
                            .frame(width: 64, height: 64)
                            .accessibilityLabel("Villanó tesztjel")
                    }

                    section("Kamera", "Alapból a Mac beépített kameráját használja.") {
                        cameraPicker
                    }

                    section("Kézpróba", "Megmérem, mennyire jól látom a kezeidet. Csak számokat mentek.") {
                        Button("Kézpróba", action: handTrial).buttonStyle(BigButtonStyle(size: 22))
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Text("Adatvédelem").font(Theme.body(24, .bold))
                        Text("A kamera képét a BeatMotion csak a memóriában dolgozza fel, a belehallgatott hangot sem menti el. "
                             + "Semmilyen felvétel nem készül, és semmit nem küld el. "
                             + "A YouTube-videókat a YouTube saját lejátszója tölti be.")
                            .font(Theme.body(20)).foregroundStyle(Theme.soft)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }

            HStack {
                Spacer()
                Button("Kész") { dismiss() }.buttonStyle(.primary).keyboardShortcut(.defaultAction)
            }
        }
        .padding(.horizontal, 32)
        .padding(.vertical, 20)
        .frame(width: 1160)
        .background(Theme.dusk)
        .foregroundStyle(Theme.text)
        .onExitCommand { dismiss() }
        .onAppear {
            guard !isSnapshot else { return }
            cameras = CameraController.devices().map { ($0.uniqueID, $0.localizedName) }
        }
        .task(id: isTesting) { await metronome() }
    }

    private func section(_ title: String, _ detail: String, @ViewBuilder control: () -> some View) -> some View {
        HStack(alignment: .center, spacing: 20) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(Theme.body(24, .bold)).monospacedDigit()
                Text(detail).font(Theme.body(20)).foregroundStyle(Theme.soft)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            control()
        }
    }

    private func switchButton(_ label: String, isOn: Bool, action: @escaping () -> Void) -> some View {
        Button(isOn ? "Bekapcsolva" : "Kikapcsolva", action: action)
            .buttonStyle(BigButtonStyle(kind: isOn ? .primary : .secondary, size: 22))
            .accessibilityLabel(label)
            .accessibilityValue(isOn ? "Bekapcsolva" : "Kikapcsolva")
    }

    @ViewBuilder private var delayControl: some View {
        @Bindable var library = library
        if isSnapshot {
            Meter(value: library.settings.screenDelay / 0.3, color: Theme.gold, label: "TV késleltetése")
        } else {
            Slider(value: $library.settings.screenDelay, in: 0...0.3) { Text("TV késleltetése") }
                .labelsHidden()
                .controlSize(.large)
        }
    }

    @ViewBuilder private var cameraPicker: some View {
        @Bindable var library = library
        if isSnapshot {
            Text("Automatikus").font(Theme.body(22)).padding(12).background(Theme.night, in: Capsule())
        } else {
            Picker("Kamera", selection: $library.settings.cameraID) {
                Text("Automatikus").tag(String?.none)
                ForEach(cameras, id: \.id) { Text($0.name).tag(String?.some($0.id)) }
                if let id = library.settings.cameraID, !cameras.contains(where: { $0.id == id }) {
                    Text("Nincs csatlakoztatva").tag(String?.some(id))
                }
            }
            .labelsHidden()
            .controlSize(.extraLarge)
            .frame(width: 280)
        }
    }

    /// Másodpercenként koppan; a villanást a beállított idővel előbb rajzolja ki, mint a játék is.
    private func metronome() async {
        flash = false
        guard isTesting else { return }
        let clock = ContinuousClock()
        var beat = clock.now + .seconds(1)
        while !Task.isCancelled {
            guard (try? await clock.sleep(until: beat - .seconds(library.settings.screenDelay))) != nil else { break }
            flash = true
            guard (try? await clock.sleep(until: beat)) != nil else { break }
            NSSound(named: "Tink")?.play()
            guard (try? await clock.sleep(until: beat + .milliseconds(120))) != nil else { break }
            flash = false
            beat += .seconds(1)
        }
        flash = false
    }
}
