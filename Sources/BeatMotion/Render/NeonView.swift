import SwiftUI

/// A 3D pálya nézete. A `scene` minden képkockánál lefut a fő szálon.
struct NeonView: View {
    var scene: @MainActor () -> SceneState
    var body: some View { Color.black }
}
