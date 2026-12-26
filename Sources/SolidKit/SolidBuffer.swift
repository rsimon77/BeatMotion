import CoreGraphics
import Foundation
import Metal
import simd

/// Egy darab hálója a grafikus memóriában.
package struct SolidBuffer {
    package let vertices: any MTLBuffer, indices: any MTLBuffer
    package let count: Int
    package let fur: Float, sway: Float

    package init?(_ part: SolidPart, device: any MTLDevice) {
        let mesh = part.mesh
        guard !mesh.indices.isEmpty,
              let vertices = device.makeBuffer(bytes: mesh.vertices, length: mesh.vertices.count * MemoryLayout<SolidVertex>.stride),
              let indices = device.makeBuffer(bytes: mesh.indices, length: mesh.indices.count * 4) else { return nil }
        self.vertices = vertices
        self.indices = indices
        count = mesh.indices.count
        (fur, sway) = (part.fur, part.sway)
    }
}

/// Egyezik az árnyaló `Instance` elrendezésével; `fur`: x a szőr hossza, y a hajladozás.
package struct InstanceData {
    package var model: simd_float4x4
    package var tint: V4
    package var fur: V4

    package init(_ instance: SolidInstance = SolidInstance(part: 0), fur: Float = 0, sway: Float = 0) {
        model = instance.model
        tint = instance.tint
        self.fur = [fur, sway, 0, 0]
    }
}

package enum SolidCamera {
    /// Ferde vetítés: a z = 0 sík mindig pontosan a megadott helyen van, csak a mögötte lévő tér mozdul a szemmel.
    /// - Parameter bounds: a kép bal alsó sarka és mérete a z = 0 síkban.
    package static func window(eye: V3, bounds: V4, near: Float, far: Float) -> simd_float4x4 {
        let ax = 2 * (eye.x - bounds.x) / bounds.z - 1, ay = 2 * (eye.y - bounds.y) / bounds.w - 1
        let bx = 2 * eye.z / bounds.z, by = 2 * eye.z / bounds.w, k = far / (far - near)
        // w = szemtávolság − z
        return simd_float4x4(rows: [[bx, 0, -ax, ax * eye.z - bx * eye.x], [0, by, -ay, ay * eye.z - by * eye.y],
                                    [0, 0, -k, k * (eye.z - near)], [0, 0, -1, eye.z]])
    }

    package static func view(from eye: V3, to target: V3, up: V3) -> simd_float4x4 {
        let f = normalize(target - eye), r = normalize(cross(f, up)), u = cross(r, f)
        return simd_float4x4(rows: [V4(r, -dot(r, eye)), V4(u, -dot(u, eye)), V4(f, -dot(f, eye)), [0, 0, 0, 1]])
    }

    /// Egy kész, `bgra8Unorm` textúra képe.
    package static func image(of texture: any MTLTexture) -> CGImage? {
        let width = texture.width, height = texture.height
        var pixels = Data(count: width * height * 4)
        pixels.withUnsafeMutableBytes {
            texture.getBytes($0.baseAddress!, bytesPerRow: width * 4, from: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0)
        }
        let info = CGBitmapInfo.byteOrder32Little.union(CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipFirst.rawValue))
        guard let provider = CGDataProvider(data: pixels as CFData), let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        return CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: width * 4, space: space, bitmapInfo: info,
                       provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent)
    }
}
