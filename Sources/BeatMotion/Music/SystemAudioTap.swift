import AVFoundation
import BeatCore
import CoreAudio
import os

/// A Mac által éppen lejátszott hangot figyeli (Core Audio process tap, macOS 14.2+).
/// Semmit nem ír lemezre; a memóriában is csak az utolsó `capacity` (a játékban 40) másodperc marad meg.
final class SystemAudioTap: @unchecked Sendable {
    enum TapError: Error { case failed(String, OSStatus) }

    private var tapID = AudioObjectID(kAudioObjectUnknown)
    private var deviceID = AudioObjectID(kAudioObjectUnknown)
    private var procID: AudioDeviceIOProcID?
    private let queue = DispatchQueue(label: "beatmotion.tap", qos: .userInitiated)
    private let state: OSAllocatedUnfairLock<State>

    private struct State {
        var buffer: ListeningBuffer
        var heardSound = false
        var loudness = LoudnessMeter()
        /// A zenerész-követőnek még át nem adott hang; legfeljebb pár másodperc.
        var fresh: [Chunk] = []
        var freshSeconds = 0.0
    }

    struct Chunk { var host: Double; var samples: [Float] }
    private static let freshLimit = 5.0

    private let capacity: Double
    private let bridge: Double

    /// - Parameter bridge: legfeljebb ekkora hangkimaradást (mp) csenddel tölt ki, a hosszú hallgatáshoz.
    init(capacity: Double = 40, bridge: Double = 0) throws {
        self.capacity = capacity
        self.bridge = bridge
        state = OSAllocatedUnfairLock(initialState: State(buffer: ListeningBuffer(sampleRate: 48000, capacity: capacity, bridge: bridge)))
        do { try start() } catch { stop(); throw error }
    }

    deinit { stop() }

    /// Engedély nélkül a rendszer néma csomagokat ad, ezért külön számít, hallottunk-e bármit.
    var heardSound: Bool { state.withLock { $0.heardSound } }
    /// A most szóló zene ereje, 0…1.
    var loudness: Double? { state.withLock { $0.heardSound ? $0.loudness.level : nil } }
    func reset() { state.withLock { $0.buffer.reset() } }
    var duration: Double { state.withLock { $0.buffer.duration } }
    /// Az utolsó hallott minta gépideje.
    var end: Double? { state.withLock { s in s.buffer.startHost.map { $0 + s.buffer.duration } } }
    var sampleRate: Double { state.withLock { $0.buffer.sampleRate } }
    /// Az előző hívás óta hallott hang.
    func drain() -> [Chunk] {
        state.withLock { s in
            defer { s.fresh = []; s.freshSeconds = 0 }
            return s.fresh
        }
    }
    func snapshot() -> ListeningBuffer { state.withLock { $0.buffer } }

    private func start() throws {
        let description = CATapDescription(monoGlobalTapButExcludeProcesses: [])
        description.uuid = UUID()
        description.isPrivate = true
        description.muteBehavior = .unmuted
        try check("tap", AudioHardwareCreateProcessTap(description, &tapID))

        var format = AudioStreamBasicDescription()
        try read(tapID, kAudioTapPropertyFormat, into: &format)
        let rate = format.mSampleRate
        guard rate > 0 else { throw TapError.failed("format", 0) }
        state.withLock { $0.buffer = ListeningBuffer(sampleRate: rate, capacity: capacity, bridge: bridge) }

        let aggregate: [String: Any] = [
            kAudioAggregateDeviceNameKey: "BeatMotion ritmusfigyelő",
            kAudioAggregateDeviceUIDKey: UUID().uuidString,
            kAudioAggregateDeviceIsPrivateKey: true,
            kAudioAggregateDeviceIsStackedKey: false,
            kAudioAggregateDeviceTapAutoStartKey: true,
            kAudioAggregateDeviceTapListKey: [[
                kAudioSubTapUIDKey: description.uuid.uuidString,
                kAudioSubTapDriftCompensationKey: true,
            ]],
        ]
        try check("aggregate", AudioHardwareCreateAggregateDevice(aggregate as CFDictionary, &deviceID))

        let state = state
        try check("ioproc", AudioDeviceCreateIOProcIDWithBlock(&procID, deviceID, queue) { _, input, time, _, _ in
            let buffers = UnsafeMutableAudioBufferListPointer(UnsafeMutablePointer(mutating: input))
            guard let first = buffers.first, let data = first.mData, first.mNumberChannels > 0 else { return }
            let channels = Int(first.mNumberChannels)
            let frames = Int(first.mDataByteSize) / MemoryLayout<Float>.size / channels
            let source = data.assumingMemoryBound(to: Float.self)
            let mono = (0..<frames).map { source[$0 * channels] }
            let host = AVAudioTime.seconds(forHostTime: time.pointee.mHostTime)
            let audible = mono.contains { abs($0) > 1e-4 }
            let rms = frames > 0 ? (mono.reduce(0) { $0 + $1 * $1 } / Float(frames)).squareRoot() : 0
            state.withLock {
                $0.loudness.add(rms: rms, seconds: Double(frames) / rate)
                $0.buffer.append(mono, hostTime: host)
                if $0.freshSeconds > Self.freshLimit { $0.fresh = []; $0.freshSeconds = 0 }
                $0.fresh.append(Chunk(host: host, samples: mono))
                $0.freshSeconds += Double(frames) / rate
                if audible { $0.heardSound = true }
            }
        })
        try check("start", AudioDeviceStart(deviceID, procID))
    }

    func stop() {
        if deviceID != kAudioObjectUnknown {
            if let procID {
                AudioDeviceStop(deviceID, procID)
                AudioDeviceDestroyIOProcID(deviceID, procID)
            }
            AudioHardwareDestroyAggregateDevice(deviceID)
        }
        if tapID != kAudioObjectUnknown { AudioHardwareDestroyProcessTap(tapID) }
        procID = nil
        deviceID = AudioObjectID(kAudioObjectUnknown)
        tapID = AudioObjectID(kAudioObjectUnknown)
    }

    private func read<T: BitwiseCopyable>(_ object: AudioObjectID, _ selector: AudioObjectPropertySelector, into value: inout T) throws {
        var address = AudioObjectPropertyAddress(mSelector: selector, mScope: kAudioObjectPropertyScopeGlobal,
                                                 mElement: kAudioObjectPropertyElementMain)
        var size = UInt32(MemoryLayout<T>.size)
        try check("property", AudioObjectGetPropertyData(object, &address, 0, nil, &size, &value))
    }

    private func check(_ step: String, _ status: OSStatus) throws {
        guard status == noErr else { throw TapError.failed(step, status) }
    }
}
