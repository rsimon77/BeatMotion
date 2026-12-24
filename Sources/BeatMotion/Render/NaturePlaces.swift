import BeatCore

/// Helyszínek: kristálybarlang, neonerdő, víz alatt, kanyon, űrállomás.
extension World {
    // skyTop, skyLow, glow, sunTop, sunBottom, grid, silhouette
    static let naturePalettes: [Place: Palette] = [
        .crystalCave: Palette("kristálybarlang", [0x03101C, 0x0B3B55, 0x4DE8FF, 0xE8FFFF, 0xB46BFF, 0x3CC7E8, 0x061420]),
        .neonForest: Palette("neonerdő", [0x12042B, 0x4A1470, 0xFF5FB8, 0xFFC1E0, 0xFF3F9C, 0x57FF9A, 0x0A0820]),
        .underwater: Palette("víz alatt", [0x012A4A, 0x0B7FA0, 0x7DF9FF, 0xE6FFF5, 0xFF8F70, 0x3EE0C8, 0x02304A]),
        .canyon: Palette("kanyon", [0x2B1B5A, 0xFF9A5A, 0xFFD08A, 0xFFF0B8, 0xFF6A3D, 0xFFB066, 0x5A2430]),
        .spaceStation: Palette("űrállomás", [0x010208, 0x0A1030, 0x6FA8FF, 0xFFFFFF, 0x3F7BFF, 0x8FB8FF, 0x10162C]),
    ]
}

extension NeonComposer {
    /// Egy ütésnyi hely út menti díszlete.
    mutating func natureStop(_ s: Stop, place: World.Place, palette: World.Palette) {
        for side: Float in [-1, 1] {
            let x = side * (s.edge + 1.8)
            line([x, 0, s.z], [x, 2, s.z], 0.07, palette.glow, alpha: s.fade, glow: 0.4)
        }
    }
}

/// A helyszínek ege és talaja. `q`: x középről, y a horizonttól fölfelé, a képmagasság felében mérve.
let naturePlacesShader = """
static float3 natureSky(int place, float2 q, float2 frag, constant Uniforms& u) {
    return mix(u.skyLow.rgb, u.skyTop.rgb, smoothstep(0.0, 0.6, q.y));
}

/// `s` 24 méterenként ismétlődik, ezért a hosszanti minták periódusa a 24 osztója. A .w a neonrács ereje.
static float4 natureGround(int place, float x, float s, float px, float pz, float detail, constant Uniforms& u) {
    return float4(u.silhouette.rgb, 1.0);
}
"""
