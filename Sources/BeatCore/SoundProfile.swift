import Foundation

/// A zene hangzása 0…1 értékekben. A látványvilág ebből és a zene seedjéből épül fel.
/// Nem műfajfelismerés, és nem függ a hangerőtől.
public struct SoundProfile: Codable, Equatable, Sendable {
    /// Lassú, lágy (0) – gyors, pörgős (1).
    public var energy: Double
    /// Mély hangok súlya.
    public var bass: Double
    /// Magas, csillogó hangok súlya.
    public var brightness: Double
    /// Kitartott, sima (0) – ütős, szaggatott (1).
    public var punch: Double

    public init(energy: Double, bass: Double, brightness: Double, punch: Double) {
        self.energy = energy
        self.bass = bass
        self.brightness = brightness
        self.punch = punch
    }

    public static let neutral = SoundProfile(energy: 0.5, bass: 0.5, brightness: 0.5, punch: 0.5)

    public static func analyze(samples: [Float], sampleRate: Double, bpm: Double) -> SoundProfile {
        let x = BeatAnalyzer.resample(samples, from: sampleRate)
        let tempo = unit((bpm - 60) / 120)
        guard x.count > 4096 else { return SoundProfile(energy: tempo, bass: 0.5, brightness: 0.5, punch: 0.5) }

        // Egypólusú szűrők: 150 Hz alatt mély, 3 kHz felett magas.
        let lowK = coefficient(150), highK = coefficient(3000)
        var low = 0.0, mid = 0.0, lowEnergy = 0.0, highEnergy = 0.0, total = 0.0
        let block = 512
        var levels: [Double] = [], level = 0.0
        for (i, sample) in x.enumerated() {
            let s = Double(sample)
            low += lowK * (s - low)
            mid += highK * (s - mid)
            lowEnergy += low * low
            highEnergy += (s - mid) * (s - mid)
            total += s * s
            level += s * s
            if i % block == block - 1 { levels.append((level / Double(block)).squareRoot()); level = 0 }
        }
        guard total / Double(x.count) > 1e-10 else { return SoundProfile(energy: tempo, bass: 0.5, brightness: 0.5, punch: 0) }

        let mean = levels.reduce(0, +) / Double(levels.count)
        let spread = (levels.reduce(0) { $0 + ($1 - mean) * ($1 - mean) } / Double(levels.count)).squareRoot() / mean
        let punch = unit(spread / 0.9)
        // A zenében a magas hangok energiája természetesen kicsi, ezért gyökösen skálázunk.
        return SoundProfile(energy: unit(0.65 * tempo + 0.35 * punch), bass: unit((lowEnergy / total) / 0.7),
                            brightness: unit((highEnergy / total).squareRoot() / 0.7), punch: punch)
    }

    private static func coefficient(_ hz: Double) -> Double { 1 - exp(-2 * .pi * hz / BeatAnalyzer.workingRate) }
    private static func unit(_ x: Double) -> Double { min(1, max(0, x)) }
}
