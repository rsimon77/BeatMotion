import BeatCore
import MotionKit
import Observation
import SwiftUI

/// A táncos kamerapróba menete: beállás → próba → eredmény.
@MainActor @Observable
final class DanceTrialModel {
    enum Phase {
        /// 0…1, mennyire állt már be.
        case standing(Double)
        case trial(DanceTrial)
        case done(DanceTrialResult)
    }

    private(set) var phase = Phase.standing(0)
    /// A játékos sziluettje a kamera koordinátáiban.
    private(set) var outline: Outline?
    private(set) var saveError: String?
    let camera: CameraController

    @ObservationIgnored private let cameraID: String?
    @ObservationIgnored private let file: URL
    @ObservationIgnored private var tracker = PlayerTracker(playerCount: 1)
    @ObservationIgnored private var collector = CalibrationCollector()
    @ObservationIgnored private var silhouettes = PlayerOutlines()

    /// - Parameter phase: csak a mintaképek indulnak máshonnan, mint a beállásból.
    init(camera: CameraController, cameraID: String? = nil, file: URL = DanceTrialResult.defaultFile,
         phase: Phase = .standing(0)) {
        self.phase = phase
        self.camera = camera
        self.cameraID = cameraID
        self.file = file
    }

    func start() {
        tracker = PlayerTracker(playerCount: 1)
        collector = CalibrationCollector()
        silhouettes = PlayerOutlines()
        outline = nil
        saveError = nil
        phase = .standing(0)
        camera.watchPlayers(deviceID: cameraID) { [weak self] poses, time in self?.frame(poses, time) }
    }

    func stop() { camera.stopWatching() }

    func frame(_ found: [BodyPose], _ time: Double) {
        let players = tracker.assign(found, time: time)
        silhouettes.update(players, found: found, frame: camera.silhouettes, time: time)
        let pose = players.first.flatMap { $0 }
        // Csak a külső körvonal, hogy ne legyen lyuk a sziluetten.
        outline = silhouettes.current.first.flatMap { $0 }.flatMap { $0.loops.first }.map { Outline(loops: [$0]) }
        switch phase {
        case .standing:
            guard let pose else { return }
            if let calibration = collector.add(pose) {
                phase = .trial(DanceTrial(calibration: calibration))
            } else {
                phase = .standing(collector.progress)
            }
        case .trial(var trial):
            trial.add(pose, time: time)
            guard let result = trial.result else {
                phase = .trial(trial)
                return
            }
            phase = .done(result)
            camera.stopWatching()
            do { try result.append(to: file) } catch {
                NSLog("BeatMotion: a táncpróba nem menthető: \(error)")
                saveError = "Az eredményt nem sikerült elmenteni."
            }
        case .done: break
        }
    }
}

/// A táncos kamerapróba képernyője; a `onClose` visz vissza.
struct DanceTrialView: View {
    @State private var model: DanceTrialModel
    private let onClose: () -> Void
    @Environment(\.isSnapshot) private var isSnapshot

    init(camera: CameraController, cameraID: String? = nil, file: URL = DanceTrialResult.defaultFile,
         onClose: @escaping () -> Void) {
        _model = State(initialValue: DanceTrialModel(camera: camera, cameraID: cameraID, file: file))
        self.onClose = onClose
    }

    init(model: DanceTrialModel, onClose: @escaping () -> Void) {
        _model = State(initialValue: model)
        self.onClose = onClose
    }

    var body: some View {
        // 1920×1080-ra tervezve, kisebb ablakban arányosan kicsinyítve.
        GeometryReader { geometry in
            let scale = min(geometry.size.width / 1920, geometry.size.height / 1080)
            content
                .frame(width: 1920, height: 1080)
                .scaleEffect(scale)
                .frame(width: geometry.size.width, height: geometry.size.height)
        }
        .background(Theme.night.ignoresSafeArea())
        .foregroundStyle(Theme.text)
        .preferredColorScheme(.dark)
        .keepsDisplayAwake()
        // Mintaképnél nem indul kamera.
        .onAppear { if !isSnapshot { model.start() } }
        .onDisappear { model.stop() }
    }

    @ViewBuilder private var content: some View {
        if case .done(let result) = model.phase {
            resultPage(result)
        } else if model.camera.status == .denied || model.camera.status == .missing {
            NoCameraCard(status: model.camera.status, back: close)
        } else {
            HStack(spacing: 40) {
                VStack(spacing: 30) {
                    Text("Kamerapróba").font(Theme.display(52)).foregroundStyle(Theme.gold)
                    Spacer()
                    instruction
                    Spacer()
                    Button("Vissza", action: close).buttonStyle(BigButtonStyle(size: 32)).keyboardShortcut(.cancelAction)
                }
                .frame(width: 620)
                silhouette.frame(width: 1180, height: 885)
            }
            .padding(30)
        }
    }

    private var silhouette: some View {
        let outline = model.outline
        let visible = outline != nil
        return SilhouetteDrawing(
            figures: outline.map { [SilhouetteFigure(outline: $0, colors: [Theme.turquoise], flash: isFound ? 1 : 0)] } ?? [],
            tags: [SilhouetteTag(name: visible ? "" : "Állj be a képbe!", color: Theme.turquoise, isVisible: visible)],
            aspect: model.camera.silhouettes?.aspect ?? 16.0 / 9.0)
            .accessibilityLabel("A játékos sziluettje")
    }

    private var isFound: Bool { if case .trial(let trial) = model.phase { trial.isFound } else { false } }

    @ViewBuilder private var instruction: some View {
        switch model.phase {
        case .standing(let progress):
            title("Állj be, és maradj nyugton!", "Kezek a test mellett.")
            Meter(value: progress, color: Theme.turquoise, label: "Beállás").frame(width: 500)
        case .trial(let trial):
            if trial.unseen > 0.6 {
                title("Gyere vissza a kamera elé!", "")
            } else {
                switch trial.step {
                case .ready(let request): requestCard(request, isNow: false, isFound: false)
                case .request(let request): requestCard(request, isNow: true, isFound: trial.isFound)
                case .free(let free):
                    if free.isSettling {
                        title("Ügyes vagy!", "Most jön egy kis szabad mozgás.")
                    } else {
                        title("Sétálj!", "Lazán mozogj, de ne mutogass.")
                        Text("\(Int(free.remaining.rounded(.up)))").font(Theme.display(140)).monospacedDigit()
                            .foregroundStyle(Theme.gold)
                    }
                case .done: EmptyView()
                }
            }
        case .done: EmptyView()
        }
    }

    private func title(_ text: String, _ detail: String) -> some View {
        VStack(spacing: 16) {
            Text(text).font(Theme.display(56)).foregroundStyle(.white).multilineTextAlignment(.center)
            Text(detail).font(Theme.body(34, .bold)).multilineTextAlignment(.center)
        }
    }

    private func requestCard(_ request: DanceTrial.Request, isNow: Bool, isFound: Bool) -> some View {
        VStack(spacing: 20) {
            Text("\(request.index + 1)/\(DanceTrial.moves.count)").font(Theme.body(34, .bold)).monospacedDigit()
            MovePictogram(move: request.move, color: isNow ? Theme.gold : Theme.text).frame(height: 300)
            Text(request.move.title).font(Theme.display(60)).foregroundStyle(.white).multilineTextAlignment(.center)
                .minimumScaleFactor(0.6).lineLimit(2)
            Text(isFound ? "Megvan!" : isNow ? "Most!" : "Készülj…").font(Theme.display(isNow ? 90 : 60))
                .foregroundStyle(isFound ? Theme.turquoise : isNow ? Theme.gold : Theme.soft)
        }
    }

    private func resultPage(_ result: DanceTrialResult) -> some View {
        VStack(spacing: 24) {
            Text(result.isGood ? "Mehet a tánc!" : "Ezen még igazítani kell").font(Theme.display(60))
                .foregroundStyle(result.isGood ? Theme.turquoise : Theme.sun)
            Text(result.summary).font(Theme.body(32)).multilineTextAlignment(.center).lineSpacing(8)
            Grid(alignment: .trailing, horizontalSpacing: 60, verticalSpacing: 4) {
                GridRow {
                    Text("Mozdulat").gridColumnAlignment(.leading)
                    Text("most")
                    Text("régen")
                }
                .foregroundStyle(Theme.soft)
                ForEach(result.requests.indices, id: \.self) { i in
                    GridRow {
                        Text(result.requests[i].move.title)
                        mark(result.requests[i].newDelay)
                        mark(result.requests[i].oldDelay)
                    }
                }
            }
            .font(Theme.body(26))
            if let error = model.saveError { Text(error).font(Theme.body(26, .bold)).foregroundStyle(Theme.sun) }
            HStack(spacing: 28) {
                Button("Újra", action: model.start).buttonStyle(BigButtonStyle(kind: .primary, size: 32))
                    .keyboardShortcut(.defaultAction)
                Button("Vissza", action: close).buttonStyle(BigButtonStyle(size: 32)).keyboardShortcut(.cancelAction)
            }
        }
        .panel(padding: 36, border: Theme.gold.opacity(0.6))
    }

    private func mark(_ delay: Double?) -> some View {
        Image(systemName: delay == nil ? "xmark" : "checkmark")
            .foregroundStyle(delay == nil ? Theme.sun : Theme.turquoise)
            .accessibilityLabel(delay == nil ? "nem ismerte fel" : "felismerte")
    }

    private func close() {
        model.stop()
        onClose()
    }
}
