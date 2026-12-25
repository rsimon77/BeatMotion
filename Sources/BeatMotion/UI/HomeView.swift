import AppKit
import BeatCore
import MotionKit
import SwiftUI
import UniformTypeIdentifiers

struct HomeView: View {
    let model: AppModel
    @State private var link = ""
    @State private var isDropTargeted = false
    @State private var songToDelete: Song?
    @State private var songToRestyle: Song?
    @State private var pasteMonitor: Any?
    @Environment(\.isSnapshot) private var isSnapshot

    var body: some View {
        @Bindable var model = model
        ZStack {
            // A legutóbbi zene világa látszik a háttérben.
            SongBackdrop(song: model.library.songs.first, dim: 0.45,
                         playerCount: model.library.settings.players.count)
            VStack(alignment: .leading, spacing: 24) {
                header
                HStack(alignment: .top, spacing: 24) {
                    VStack(spacing: 24) {
                        dropZone
                        LibraryList(model: model, songToDelete: $songToDelete, songToRestyle: $songToRestyle)
                    }
                    PlayerPicker(model: model)
                        .frame(width: 440)
                }
            }
            .padding(32)
            .frame(maxWidth: 1760)
        }
        .onDrop(of: [.fileURL, .url, .plainText], isTargeted: $isDropTargeted, perform: drop)
        .fileImporter(isPresented: $model.showFileImporter, allowedContentTypes: AppModel.fileTypes) { result in
            switch result {
            case .success(let url): model.open(url: url)
            case .failure: model.homeError = "A fájlt nem sikerült megnyitni. Próbáld újra."
            }
        }
        .sheet(isPresented: $model.showSettings) {
            SettingsView(library: model.library, handTrial: model.handTrial)
        }
        .sheet(isPresented: .init(get: { model.isAskingNames }, set: { if !$0 { model.showNames = false } })) {
            NamesView(settings: model.library.settings, isFirstTime: model.library.settings.needsNames,
                      addsPlayer: model.addsPlayer, cancel: { model.showNames = false }) { names in
                model.library.settings.setNames(names)
                model.showNames = false
            }
        }
        .confirmationDialog("Törlöd ezt a zenét?", isPresented: .init(
            get: { songToDelete != nil }, set: { if !$0 { songToDelete = nil } }), presenting: songToDelete
        ) { song in
            Button("Törlés", role: .destructive) { model.remove(song) }
            Button("Mégse", role: .cancel) {}
        } message: { song in
            Text("\(song.title): a zene és a legjobb eredmények eltűnnek a listából. A fájl megmarad.")
        }
        .confirmationDialog("Új látványvilágot kérsz?", isPresented: .init(
            get: { songToRestyle != nil }, set: { if !$0 { songToRestyle = nil } }), presenting: songToRestyle
        ) { song in
            Button("Új látványvilág") { model.newWorld(for: song) }
            Button("Mégse", role: .cancel) {}
        } message: { song in
            Text("\(song.title): új színek, új pálya és új táncmozdulatok jönnek. A legjobb eredmények megmaradnak.")
        }
        .onAppear(perform: watchPaste)
        .onDisappear {
            if let pasteMonitor { NSEvent.removeMonitor(pasteMonitor) }
            pasteMonitor = nil
        }
    }

    private var header: some View {
        HStack {
            Text("BeatMotion").font(Theme.display(52)).neon(Theme.sun, radius: 18)
                .accessibilityAddTraits(.isHeader)
            Spacer()
            Button(action: model.chooseGame) { Label("Játékválasztó", systemImage: "square.grid.2x2.fill") }
                .buttonStyle(.big)
            Button { model.showSettings = true } label: { Label("Beállítások", systemImage: "gearshape.fill") }
                .buttonStyle(.big)
        }
    }

    private var dropZone: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Dobd ide a zenét!").font(Theme.display(48)).minimumScaleFactor(0.6).lineLimit(1)
                .fixedSize(horizontal: false, vertical: true).layoutPriority(1)
                .neon(Theme.turquoise)
            Text("Húzz ide egy YouTube-linket vagy egy zenefájlt, vagy nyomd meg a ⌘V-t.")
                .font(Theme.body(24)).foregroundStyle(Theme.soft).fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 16) {
                linkField
                Button("Indítás", action: submit)
                    .buttonStyle(.primary)
                    .disabled(link.trimmingCharacters(in: .whitespaces).isEmpty)
            }
            Button { model.showFileImporter = true } label: { Label("Fájl kiválasztása", systemImage: "folder.fill") }
                .buttonStyle(.big)
            if let error = model.homeError {
                Label(error, systemImage: "exclamationmark.triangle.fill")
                    .font(Theme.body(22, .bold)).foregroundStyle(Theme.sun)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .panel(border: isDropTargeted ? Theme.gold : Theme.sun)
        .scaleEffect(isDropTargeted ? 1.01 : 1)
    }

    private var linkField: some View {
        Group {
            if isSnapshot {
                Text("YouTube-link").foregroundStyle(Theme.text.opacity(0.5))
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                TextField("YouTube-link", text: $link)
                    .textFieldStyle(.plain)
                    .onSubmit(submit)
                    .accessibilityLabel("YouTube-link")
            }
        }
        .font(Theme.body(24))
        .padding(.horizontal, 22)
        .frame(height: 64)
        .background(Theme.night, in: Capsule(style: .circular))
        .overlay(Capsule(style: .circular).strokeBorder(Theme.line, lineWidth: 2))
    }

    private func submit() {
        guard !link.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        if model.open(text: link) { link = "" }
    }

    private func drop(_ providers: [NSItemProvider]) -> Bool {
        guard let provider = providers.first else { return false }
        if provider.canLoadObject(ofClass: URL.self) {
            _ = provider.loadObject(ofClass: URL.self) { url, _ in
                guard let url else { return }
                Task { @MainActor in if model.isHome, !model.isAskingNames { model.open(url: url) } }
            }
        } else {
            _ = provider.loadObject(ofClass: String.self) { text, _ in
                guard let text else { return }
                Task { @MainActor in if model.isHome, !model.isAskingNames { model.open(text: text) } }
            }
        }
        return true
    }

    /// ⌘V a képernyő bármely pontján, a beviteli mezőben is azonnal indít, ha jó a link.
    private func watchPaste() {
        guard pasteMonitor == nil, !isSnapshot else { return }
        pasteMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            guard event.modifierFlags.intersection(.deviceIndependentFlagsMask) == .command,
                  event.charactersIgnoringModifiers == "v" else { return event }
            let handled = MainActor.assumeIsolated { paste() }
            return handled ? nil : event
        }
    }

    private func paste() -> Bool {
        guard model.isHome, !model.isAskingNames, !model.showSettings, !model.showFileImporter else { return false }
        let pasteboard = NSPasteboard.general
        if let file = (pasteboard.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true])
                       as? [URL])?.first {
            model.open(url: file)
            return true
        }
        let text = pasteboard.string(forType: .string) ?? ""
        // A mezőbe gépelés közben a nem-link szöveg rendesen beilleszthető marad.
        if YouTubeLink.videoID(from: text) == nil, NSApp.keyWindow?.firstResponder is NSText { return false }
        model.open(text: text)
        return true
    }
}

struct LibraryList: View {
    let model: AppModel
    @Binding var songToDelete: Song?
    @Binding var songToRestyle: Song?
    @Environment(\.isSnapshot) private var isSnapshot
    @FocusState private var focused: UUID?
    @State private var hovered: UUID?

    private var queue: PreparationQueue { model.preparation }

    /// Amit még elő lehet készíteni.
    private var unprepared: [Song] {
        model.library.songs.filter { !$0.isMissing && queue.status(of: $0.id) != .ready && !queue.contains($0.id) }
    }

    /// Ezen a kártyán lüktet a boombox: a kijelölt, különben a legfrissebb előkészített zene.
    private var lively: UUID? {
        let ready = model.library.songs.map(\.id).filter { queue.status(of: $0) == .ready }
        return [hovered, focused].compactMap { $0 }.first(where: ready.contains) ?? ready.first
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Zenéid").font(Theme.display(30)).accessibilityAddTraits(.isHeader)
                Spacer(minLength: 8)
                if unprepared.count >= 2 {
                    Button { model.prepare(unprepared) } label: { Label("Összes előkészítése", systemImage: "waveform") }
                        .buttonStyle(BigButtonStyle(size: 20))
                }
            }
            if model.library.songs.isEmpty {
                Text("Még nincs itt zene. Dobd be az elsőt, és legközelebb egy kattintással indul!")
                    .font(Theme.body(24)).foregroundStyle(Theme.soft)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            } else if isSnapshot {
                // A görgetőt a PNG-rajzolás nem tudja megjeleníteni.
                rows.frame(minHeight: 0, maxHeight: .infinity, alignment: .top).clipped()
            } else {
                ScrollView { rows.padding(8) }.padding(-8)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .panel(border: Theme.violet.opacity(0.7))
    }

    private func winterTitle(_ song: Song) -> String {
        song.isWinter ? "Téli világ kikapcsolása" : "Téli világ bekapcsolása"
    }

    private var rows: some View {
        VStack(spacing: 10) {
            ForEach(model.library.songs) { song in
              HStack(spacing: 12) {
                Button { model.play(song) } label: {
                    SongRow(song: song, settings: model.library.settings, status: queue.status(of: song.id),
                            isQueued: queue.contains(song.id), failure: queue.failures[song.id],
                            boombox: song.id == lively ? queue.maps[song.id] : nil)
                }
                    .buttonStyle(RowStyle())
                    .focused($focused, equals: song.id)
                    .onHover { inside in
                        if inside { hovered = song.id } else if hovered == song.id { hovered = nil }
                    }
                    .contextMenu {
                        Button("Ritmus javítása") { model.fixRhythm(of: song) }.disabled(song.isMissing)
                        Button("Új látványvilág") { songToRestyle = song }
                        Button(winterTitle(song)) { model.toggleWinter(for: song) }
                        Button("Törlés", role: .destructive) { songToDelete = song }
                    }
                    .accessibilityAction(named: "Új látványvilág") { songToRestyle = song }
                    .accessibilityAction(named: winterTitle(song)) { model.toggleWinter(for: song) }
                    .accessibilityAction(named: "Ritmus javítása") { model.fixRhythm(of: song) }
                    .accessibilityAction(named: "Törlés") { songToDelete = song }
                prepareButton(song)
              }
            }
        }
    }

    @ViewBuilder private func prepareButton(_ song: Song) -> some View {
        let status = queue.status(of: song.id)
        if !song.isMissing, status != .ready, !queue.contains(song.id) {
            let title = status == .partial ? "Folytatás" : "Előkészítés"
            Button(title) { model.prepare([song]) }
                .buttonStyle(BigButtonStyle(size: 20))
                .fixedSize()
                .accessibilityLabel("\(title): \(song.title)")
        }
    }
}

private struct RowStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View { Face(configuration: configuration) }

    private struct Face: View {
        let configuration: Configuration
        @Environment(\.isFocused) private var isFocused
        @State private var isHovered = false

        var body: some View {
            let shape = RoundedRectangle(cornerRadius: 18)
            configuration.label
                .background(Theme.dusk.opacity(isHovered || configuration.isPressed ? 1 : 0.65), in: shape)
                .overlay(shape.strokeBorder(isFocused ? .white : isHovered ? Theme.gold : .clear, lineWidth: 3))
                .contentShape(shape)
                .onHover { isHovered = $0 }
        }
    }
}

private struct SongRow: View {
    let song: Song
    let settings: Settings
    let status: PreparationQueue.Status
    let isQueued: Bool
    let failure: String?
    let boombox: SongMap?

    var body: some View {
        let missing = song.isMissing
        HStack(spacing: 18) {
            Image(systemName: missing ? "questionmark.circle.fill" : "play.circle.fill")
                .font(.system(size: 40)).foregroundStyle(missing ? Theme.sun : Theme.gold)
            VStack(alignment: .leading, spacing: 4) {
                Text(song.title).font(Theme.body(24, .bold)).lineLimit(1)
                HStack(spacing: 14) {
                    Text(missing ? "Hiányzik a fájl" : song.grid.map(\.tempoText) ?? "Még nincs ritmusa")
                        .font(Theme.body(20)).foregroundStyle(missing ? Theme.sun : Theme.soft)
                    if !missing { preparationLabel }
                }
                .lineLimit(1)
                if let failure, !missing, status != .ready {
                    Text(failure).font(Theme.body(20)).foregroundStyle(Theme.sun).lineLimit(2)
                }
            }
            Spacer(minLength: 12)
            if let boombox { BoomboxBadge(map: boombox).id(song.id) }
            ForEach(settings.namedPlayers) { player in
                if let best = song.best[player.rawValue] {
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(settings.name(of: player)).font(Theme.body(20))
                        Text(best.pont).font(Theme.body(24, .heavy)).monospacedDigit()
                    }
                    .foregroundStyle(player.color)
                    .fixedSize()
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .opacity(missing ? 0.7 : 1)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private var preparationLabel: some View {
        if isQueued {
            Label("Előkészítés alatt…", systemImage: "hourglass").font(Theme.body(20, .bold)).foregroundStyle(Theme.gold)
        } else if status == .ready {
            Label("Előkészítve", systemImage: "checkmark.seal.fill").font(Theme.body(20, .bold))
                .foregroundStyle(Theme.turquoise)
        } else if status == .partial {
            Label("Félig kész", systemImage: "circle.lefthalf.filled").font(Theme.body(20, .bold))
                .foregroundStyle(Theme.gold)
        }
    }
}

/// Ki táncol, hol áll, és milyen nehézséggel.
struct PlayerPicker: View {
    let model: AppModel
    private var library: Library { model.library }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                Text("Ki táncol?").font(Theme.display(34)).accessibilityAddTraits(.isHeader)
                Spacer(minLength: 8)
                Button { model.editNames() } label: { Label("Nevek", systemImage: "pencil") }
                    .buttonStyle(BigButtonStyle(kind: .secondary, size: 20))
                    .accessibilityLabel("Nevek módosítása")
                    .help("Nevek módosítása")
            }
            let players = library.settings.players, named = library.settings.namedPlayers
            HStack(spacing: 12) {
                count("Egyedül", "person.fill", isOn: players.count == 1) {
                    library.settings.players = Array(players.prefix(1))
                }
                count("Ketten", "person.2.fill", isOn: players.count == 2) {
                    if named.count < 2 { return model.editNames(addingPlayer: true) }
                    library.settings.players += named.filter { !players.contains($0) }
                }
            }
            if players.count == 1, named.count > 1 {
                HStack(spacing: 12) {
                    ForEach(named) { player in choice(player) }
                }
            }
            ForEach(Array(players.enumerated()), id: \.element) { index, player in
                card(player, side: players.count == 2 ? (index == 0 ? "Bal oldalon áll" : "Jobb oldalon áll") : nil)
                if index == 0, players.count == 2 {
                    Button { library.settings.players.reverse() } label: {
                        Label("Helycsere", systemImage: "arrow.up.arrow.down")
                    }
                    .buttonStyle(.quiet)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, -8)
                }
            }
            Text(library.settings.levelsUp ? "A választott fokozatról indultok. Ha teljesül, tánc közben magától jön a következő."
                 : "Végig a választott fokozaton táncoltok. Az automatikus szintváltás a beállításokban kapcsolható be.")
                .font(Theme.body(20)).foregroundStyle(Theme.soft).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .frame(maxHeight: .infinity, alignment: .top)
        .panel(border: Theme.turquoise.opacity(0.7))
    }

    private func count(_ title: String, _ image: String, isOn: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) { Label(title, systemImage: image).frame(maxWidth: .infinity) }
            .buttonStyle(ChoiceStyle(color: Theme.gold, isOn: isOn, size: 26))
            .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    /// Egyedül játszva: melyikük táncol.
    private func choice(_ player: PlayerID) -> some View {
        let isOn = library.settings.players.contains(player)
        return Button { library.settings.players = [player] } label: {
            Label(library.settings.name(of: player), systemImage: isOn ? "checkmark.circle.fill" : "circle")
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(ChoiceStyle(color: player.color, isOn: isOn, size: 24))
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    private func card(_ player: PlayerID, side: String?) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text(library.settings.name(of: player)).font(Theme.display(26)).lineLimit(1).minimumScaleFactor(0.6).foregroundStyle(player.color)
                Spacer()
                if let side { Text(side).font(Theme.body(20)).foregroundStyle(Theme.soft) }
            }
            HStack(spacing: 8) {
                ForEach(Difficulty.allCases, id: \.self) { difficulty in
                    let isOn = library.settings.difficulty(of: player) == difficulty
                    Button { library.settings.difficulty[player.rawValue] = difficulty } label: {
                        Text("\(difficulty.level). \(difficulty.title)").minimumScaleFactor(0.7).frame(maxWidth: .infinity)
                    }
                    .buttonStyle(ChoiceStyle(color: player.color, isOn: isOn, size: 20))
                    .accessibilityLabel("\(library.settings.name(of: player)) nehézsége: \(difficulty.title)")
                    .accessibilityAddTraits(isOn ? .isSelected : [])
                }
            }
        }
        .padding(16)
        .background(player.color.opacity(0.14), in: RoundedRectangle(cornerRadius: 20))
        .overlay(RoundedRectangle(cornerRadius: 20).strokeBorder(player.color, lineWidth: 2))
    }
}
