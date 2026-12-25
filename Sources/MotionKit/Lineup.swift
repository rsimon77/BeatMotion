import BeatCore
import SwiftUI

/// A játék előtti beállás és a játékosok követése; a kamerás játékok közös része.
package struct Lineup {
    /// Ennyi ideig várunk a lábakra; utána nélkülük is indul, a hiányuk a mérésben látszik.
    private static let patience = 8.0

    /// Játékosonként a legutóbbi testhelyzet és a hozzá tartozó átszámítás.
    package private(set) var poses: [BodyPose?]
    package private(set) var spaces: [BodySpace?]
    package private(set) var hasLegs: [Bool]
    /// A beállásnál látszik-e mindenki lába.
    package private(set) var needsStepBack = false
    private var silhouettes = PlayerOutlines()
    private var tracker: PlayerTracker
    private var collectors: [CalibrationCollector]
    private var standingSince: Double?

    /// - Parameter players: 0, amíg nincs beállás.
    package init(players: Int = 0) {
        tracker = PlayerTracker(playerCount: max(1, players))
        collectors = Array(repeating: CalibrationCollector(), count: players)
        poses = Array(repeating: nil, count: players)
        spaces = Array(repeating: nil, count: players)
        hasLegs = Array(repeating: false, count: players)
    }

    /// Játékosonként a sziluett a kamera koordinátáiban.
    package var outlines: [Outline?] { silhouettes.current }
    /// Játékosonként 0…1, mennyire állt már be.
    package var progress: [Double] { collectors.map(\.progress) }

    /// Egy új képkocka alakjai.
    package mutating func see(_ found: [BodyPose], silhouettes frame: SilhouetteFrame?, time: Double) {
        poses = tracker.assign(found, time: time)
        silhouettes.update(poses, found: found, frame: frame, time: time)
    }

    /// Beállás közben hívandó; a játékosok terei, amint indulhat a játék.
    package mutating func stand(time: Double) -> [BodySpace]? {
        var waitsForLegs = false
        for i in poses.indices {
            guard let pose = poses[i], let calibration = collectors[i].add(pose), let center = pose.center else { continue }
            hasLegs[i] = calibration.ankleHeight != nil
            if !hasLegs[i] { waitsForLegs = true }
            spaces[i] = BodySpace(calibration, homeX: center.x)
        }
        let ready = spaces.compactMap { $0 }
        guard ready.count == spaces.count else { return nil }
        if standingSince == nil { standingSince = time }
        needsStepBack = waitsForLegs
        guard !waitsForLegs || time - standingSince! > Self.patience else { return nil }
        return ready
    }
}

extension CameraController {
    /// Elindítja a kamerát sziluettel; a képkockák a `frame`-be jönnek.
    package func watchPlayers(deviceID: String?, _ frame: @escaping ([BodyPose], Double) -> Void) {
        silhouettesEnabled = true
        onPoses = frame
        // Ha közben már kiléptek, nem indítjuk el.
        if status != .running { Task { if onPoses != nil { await start(deviceID: deviceID) } } }
    }

    package func stopWatching() {
        onPoses = nil
        silhouettesEnabled = false
        stop()
    }
}

/// „Állj be” kártya a kameraképpel és a játékosok jelzőivel.
package struct StandingCard: View {
    private let camera: CameraController
    private let outlines: [Outline?]
    private let progress: [Double]
    private let needsStepBack: Bool
    private let colors: [Color]
    private let border: Color
    private let name: (Int) -> String?
    private let back: () -> Void

    package init(camera: CameraController, outlines: [Outline?], progress: [Double], needsStepBack: Bool, colors: [Color],
                 border: Color, name: @escaping (Int) -> String?, back: @escaping () -> Void) {
        self.camera = camera
        self.outlines = outlines
        self.progress = progress
        self.needsStepBack = needsStepBack
        self.colors = colors
        self.border = border
        self.name = name
        self.back = back
    }

    package var body: some View {
        VStack(spacing: 24) {
            Text(needsStepBack ? "Lépj hátrébb!" : "Állj be, és maradj nyugton!").font(Theme.display(54))
            Text(needsStepBack ? "A lábad nem látszik a képen." : "Kezek a test mellett.").font(Theme.body(30))
            CameraPanel(camera: camera, colors: Array(colors.prefix(progress.count)), outlines: outlines)
                .frame(maxWidth: 1000, maxHeight: 580)
            HStack(spacing: 40) {
                ForEach(progress.indices, id: \.self) { i in
                    Meter(value: progress[i], color: colors[i], label: "\(name(i) ?? "\(i + 1). játékos") beállása").frame(width: 380)
                }
            }
            Button("Vissza", action: back).buttonStyle(.big)
        }
        .panel(padding: 34, border: border)
        .padding(30)
    }
}

/// Letiltott vagy hiányzó kamera.
package struct NoCameraCard: View {
    private let status: CameraController.Status
    private let back: () -> Void

    package init(status: CameraController.Status, back: @escaping () -> Void) {
        self.status = status
        self.back = back
    }

    package var body: some View {
        MessageCard(title: status == .denied ? "A kamera le van tiltva" : "Nem találok kamerát",
                    message: status == .denied
                        ? "Engedélyezd a BeatMotionnak: Rendszerbeállítások → Adatvédelem és biztonság → Kamera."
                        : "Csatlakoztass egy kamerát, és próbáld újra.") {
            Button("Vissza", action: back).buttonStyle(.big)
        }
    }
}
