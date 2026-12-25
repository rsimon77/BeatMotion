/// Testhelyzet → közös színpad. A test helye a valódi helyéből jön, a végtagok a saját testméretével.
/// Ezért ha a két játékos helyet cserél, vagy a követés felcseréli őket, mindenki ott marad, ahol tényleg áll.
public struct StageMap: Sendable {
    /// A játékosok alaphelye a színpadon, 0 a közép.
    public let homes: [Double]
    private let spaces: [BodySpace]
    private let middle: Double, stretch: Double

    /// Ennél közelebb nem rajzoljuk őket, hogy a lékeik ne érjenek össze, és messzebb se, hogy kiférjenek.
    private static let spread = 1.25...1.6

    public init(spaces: [BodySpace]) {
        self.spaces = spaces
        guard spaces.count == 2 else {
            homes = [0]
            middle = spaces.first?.homeX ?? 0
            stretch = spaces.first?.scale ?? 1
            return
        }
        let a = spaces[0].homeX, b = spaces[1].homeX, apart = max(0.05, abs(b - a))
        let half = apart / 2 * (spaces[0].scale + spaces[1].scale) / 2
        let home = min(Self.spread.upperBound, max(Self.spread.lowerBound, half))
        homes = a <= b ? [-home, home] : [home, -home]
        middle = (a + b) / 2
        stretch = home / (apart / 2)
    }

    /// A `pose` testhelyzetű játékos körvonala a színpadon, méterben.
    public func outline(_ outline: Outline, of pose: BodyPose, player: Int) -> Outline {
        guard let shift = shift(pose, player) else { return Outline(loops: []) }
        return Outline(loops: outline.loops.map { $0.map { spaces[player].figure($0) + [shift, 0] } })
    }

    public func limbs(of pose: BodyPose, player: Int) -> [Limb: SIMD2<Double>] {
        guard let shift = shift(pose, player) else { return [:] }
        return spaces[player].limbs(of: pose).mapValues { $0 + [shift, 0] }
    }

    /// A csípő közepe a színpadon; `nil`, ha a testhelyzetből nem látszik.
    public func root(of pose: BodyPose, player: Int) -> SIMD2<Double>? {
        guard let shift = shift(pose, player), let center = pose.center else { return nil }
        return spaces[player].figure(center) + [shift, 0]
    }

    private func shift(_ pose: BodyPose, _ player: Int) -> Double? {
        guard spaces.indices.contains(player), let center = pose.center else { return nil }
        return (center.x - middle) * stretch - spaces[player].figure(center).x
    }
}
