import BeatCore

/// Helyszínek: párizsi utca, holdfényes város, aranytorony, cukorország, fényalagút.
extension World {
    // skyTop, skyLow, glow, sunTop, sunBottom, grid, silhouette
    static let cityPalettes: [Place: Palette] = [
        .parisStreet: Palette("párizsi utca", [0x3FA0E8, 0xCFEBFF, 0xFFE9B0, 0xFFF6D0, 0xFFC76B, 0x7F8FA6, 0x3A4256]),
        .moonCity: Palette("holdfényes város", [0x050828, 0x1B1F6B, 0xFF4FD8, 0xFFFBE0, 0xBFD0FF, 0x27E0FF, 0x080A26]),
        .goldenTower: Palette("aranytorony", [0x1A0B36, 0x5A2A7C, 0xB98CFF, 0xFFE48A, 0xE89A1C, 0xFFC445, 0x241038]),
        .candyLand: Palette("cukorország", [0x7FD8FF, 0xFFD0EC, 0xFF9AD5, 0xFFF7C2, 0xFF7FBF, 0xFFFFFF, 0xC45A9A]),
        .lightTunnel: Palette("fényalagút", [0x07020F, 0x1A0626, 0xFF2C55, 0xFFFFFF, 0x2C6BFF, 0x3A7BFF, 0x0A0414]),
    ]
}

extension NeonComposer {
    /// Egy ütésnyi hely út menti díszlete.
    mutating func cityStop(_ s: Stop, place: World.Place, palette: World.Palette) {
        for side: Float in [-1, 1] {
            let x = side * (s.edge + 1.8)
            line([x, 0, s.z], [x, 2, s.z], 0.07, palette.glow, alpha: s.fade, glow: 0.4)
        }
    }
}

/// A helyszínek ege és talaja. `q`: x középről, y a horizonttól fölfelé, a képmagasság felében mérve.
let cityPlacesShader = """
static float3 citySky(int place, float2 q, float2 frag, constant Uniforms& u) {
    return mix(u.skyLow.rgb, u.skyTop.rgb, smoothstep(0.0, 0.6, q.y));
}

/// `s` 24 méterenként ismétlődik, ezért a hosszanti minták periódusa a 24 osztója. A .w a neonrács ereje.
static float4 cityGround(int place, float x, float s, float px, float pz, float detail, constant Uniforms& u) {
    return float4(u.silhouette.rgb, 1.0);
}
"""
