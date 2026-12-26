import simd

/// Egy mozgatható darab; a 0. a díszlet álló része. `fur` a szőr hossza méterben.
package struct SolidPart: Sendable {
    package var mesh: SolidMesh
    package var fur: Float
    /// Szélben hajladozás: ennyit mozdul (m) az 1 m magasan lévő pont; a tő áll. Csak a szabadtéri rajzoló használja.
    package var sway: Float

    package init(mesh: SolidMesh, fur: Float = 0, sway: Float = 0) {
        self.mesh = mesh
        self.fur = fur
        self.sway = sway
    }
}

/// Egy darab helye egy pillanatban. `tint`: színszorzó, w: hozzáadott saját fény.
package struct SolidInstance: Sendable {
    package var part: Int
    package var model: simd_float4x4
    package var tint: V4

    package init(part: Int, model: simd_float4x4 = matrix_identity_float4x4, tint: V4 = [1, 1, 1, 0]) {
        self.part = part
        self.model = model
        self.tint = tint
    }
}
