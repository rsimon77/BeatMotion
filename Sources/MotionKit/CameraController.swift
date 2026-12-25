import AVFoundation
import BeatCore
import Observation
import Synchronization
import Vision

/// Kamerakép → testhelyzetek. A képek csak memóriában léteznek, feldolgozás után eldobjuk őket.
@MainActor @Observable
package final class CameraController {
    package enum Status: Equatable { case off, running, denied, missing }

    package private(set) var status = Status.off
    /// A legutóbbi képen látott összes alak.
    package private(set) var poses: [BodyPose] = []
    /// A legutóbbi körvonalak; csak bekapcsolt `silhouettesEnabled` mellett frissül.
    package private(set) var silhouettes: SilhouetteFrame?
    /// Kérhető sziluett-felismerés, alapból kikapcsolva.
    package var silhouettesEnabled = false {
        didSet {
            worker.wantsSilhouettes.withLock { $0 = silhouettesEnabled }
            if !silhouettesEnabled { silhouettes = nil }
        }
    }
    @ObservationIgnored package var onPoses: (([BodyPose], Double) -> Void)?
    @ObservationIgnored package let session = AVCaptureSession()
    @ObservationIgnored private let worker = PoseWorker()
    @ObservationIgnored private let queue = DispatchQueue(label: "beatmotion.camera", qos: .userInteractive)

    /// Teszthez: a valódi kamera helyett ez fut le.
    @ObservationIgnored private let opening: ((String?) -> Void)?

    package init(opening: ((String?) -> Void)? = nil) { self.opening = opening }

    package static func devices() -> [AVCaptureDevice] {
        AVCaptureDevice.DiscoverySession(deviceTypes: [.builtInWideAngleCamera, .external, .continuityCamera],
                                         mediaType: .video, position: .unspecified).devices
    }

    /// Az engedélykérés alatt érkező `stop()` után a kamera nem indulhat el.
    @ObservationIgnored private var generation = 0

    package func start(deviceID: String?) async {
        if let opening { return opening(deviceID) }
        let requested = generation
        let granted = await AVCaptureDevice.requestAccess(for: .video)
        guard requested == generation else { return }
        guard granted else { status = .denied; return }
        let devices = Self.devices()
        guard let device = devices.first(where: { $0.uniqueID == deviceID })
                ?? devices.first(where: { $0.deviceType == .builtInWideAngleCamera }) ?? devices.first,
              let input = try? AVCaptureDeviceInput(device: device) else { status = .missing; return }

        worker.deliver = { [weak self] poses, time in
            Task { @MainActor in
                guard let self, self.status == .running else { return }
                self.poses = poses
                self.onPoses?(poses, time)
            }
        }
        worker.deliverSilhouettes = { [weak self] frame in
            Task { @MainActor in
                guard let self, self.status == .running, self.silhouettesEnabled else { return }
                self.silhouettes = frame
            }
        }
        session.beginConfiguration()
        session.inputs.forEach(session.removeInput)
        session.outputs.forEach(session.removeOutput)
        session.sessionPreset = session.canSetSessionPreset(.hd1280x720) ? .hd1280x720 : .high
        guard session.canAddInput(input) else { session.commitConfiguration(); status = .missing; return }
        session.addInput(input)
        let output = AVCaptureVideoDataOutput()
        output.alwaysDiscardsLateVideoFrames = true
        output.setSampleBufferDelegate(worker, queue: queue)
        session.addOutput(output)
        session.commitConfiguration()
        status = .running
        let session = UncheckedBox(session)
        queue.async { session.value.startRunning() }
    }

    package func stop() {
        generation += 1
        status = .off
        poses = []
        silhouettes = nil
        let session = UncheckedBox(session)
        queue.async { session.value.stopRunning() }
    }
}

struct UncheckedBox<T>: @unchecked Sendable {
    let value: T
    init(_ value: T) { self.value = value }
}

/// A felismerés a kamera saját sorában fut, így a rajzolást nem akasztja meg.
private final class PoseWorker: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate, @unchecked Sendable {
    var deliver: (@Sendable ([BodyPose], Double) -> Void)?
    private let request = VNDetectHumanBodyPoseRequest()

    var deliverSilhouettes: (@Sendable (SilhouetteFrame) -> Void)?
    let wantsSilhouettes = Mutex(false)
    /// A maszk saját, alacsonyabb rangú sorban fut, hogy a testhelyzet ne késsen.
    private let maskQueue = DispatchQueue(label: "beatmotion.mask", qos: .userInitiated)
    private let maskBusy = Mutex(false)
    /// Csak a kamera sorából írjuk-olvassuk.
    private var lastMask = 0.0

    private static let joints: [(BeatCore.Joint, VNHumanBodyPoseObservation.JointName)] = [
        (.nose, .nose), (.neck, .neck), (.root, .root),
        (.leftShoulder, .leftShoulder), (.rightShoulder, .rightShoulder),
        (.leftElbow, .leftElbow), (.rightElbow, .rightElbow), (.leftWrist, .leftWrist), (.rightWrist, .rightWrist),
        (.leftHip, .leftHip), (.rightHip, .rightHip), (.leftKnee, .leftKnee), (.rightKnee, .rightKnee),
        (.leftAnkle, .leftAnkle), (.rightAnkle, .rightAnkle),
    ]

    func captureOutput(_ output: AVCaptureOutput, didOutput sample: CMSampleBuffer, from connection: AVCaptureConnection) {
        guard let image = sample.imageBuffer else { return }
        let time = sample.presentationTimeStamp.seconds
        let aspect = Double(CVPixelBufferGetWidth(image)) / Double(CVPixelBufferGetHeight(image))
        try? VNImageRequestHandler(cvPixelBuffer: image).perform([request])
        let poses = (request.results ?? []).compactMap { body -> BodyPose? in
            guard let found = try? body.recognizedPoints(.all) else { return nil }
            var points: [BeatCore.Joint: SIMD2<Double>] = [:], faint: [BeatCore.Joint: SIMD2<Double>] = [:]
            for (joint, name) in Self.joints {
                guard let p = found[name] else { continue }
                // Tükrözés: a játékos bal keze a kép bal oldalára kerül.
                let place: SIMD2<Double> = [(1 - Double(p.location.x)) * aspect, Double(p.location.y)]
                if p.confidence > 0.25 {
                    points[joint] = place
                } else if p.confidence >= 0.15, joint == .leftWrist || joint == .rightWrist {
                    // Az elmosódott csukló: csak a várt helyén fogadjuk el.
                    faint[joint] = place
                }
            }
            return points.count >= 5 ? BodyPose(time: time, points: points, faint: faint) : nil
        }
        deliver?(poses, time)
        outline(image, time: time, aspect: aspect)
    }

    /// Körülbelül 12 kép/mp (melegedéskor 6); amíg az előző tart, a képet eldobjuk.
    private func outline(_ image: CVPixelBuffer, time: Double, aspect: Double) {
        guard wantsSilhouettes.withLock({ $0 }) else { return }
        let hot = ProcessInfo.processInfo.thermalState.rawValue >= ProcessInfo.ThermalState.serious.rawValue
        // Kis ráhagyás, hogy a kamera ütemének ingadozása ne felezze a gyakoriságot.
        guard time - lastMask >= (hot ? 1.0 / 6 : 1.0 / 12) - 0.012 else { return }
        let free = maskBusy.withLock { busy in
            defer { busy = true }
            return !busy
        }
        guard free else { return }
        lastMask = time
        let box = UncheckedBox(image)
        maskQueue.async { [self] in
            // A pufferre csak a feldolgozás idejéig hivatkozunk.
            let outlines = autoreleasepool { PersonOutliner.outlines(in: box.value) }
            maskBusy.withLock { $0 = false }
            deliverSilhouettes?(SilhouetteFrame(time: time, aspect: aspect, outlines: outlines))
        }
    }
}
