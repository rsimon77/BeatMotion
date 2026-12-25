import ImageIO
import MetalKit
import UniformTypeIdentifiers

/// Képernyőn kívüli rajzolás ugyanazzal a kóddal, szemrevételezéshez.
enum SceneSnapshot {
    enum Failure: Error { case noMetal, renderFailed, writeFailed }

    /// A GPU-időt adja vissza másodpercben.
    @discardableResult
    @MainActor static func png(of scene: SceneState, width: Int, height: Int, at url: URL) throws -> Double {
        let (image, seconds) = try image(of: scene, width: width, height: height)
        guard let destination = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)
        else { throw Failure.writeFailed }
        CGImageDestinationAddImage(destination, image, nil)
        guard CGImageDestinationFinalize(destination) else { throw Failure.writeFailed }
        return seconds
    }

    @MainActor static func image(of scene: SceneState, width: Int, height: Int) throws -> (CGImage, gpu: Double) {
        guard let pipeline = NeonPipeline.shared, let renderer = NeonRenderer(pipeline: pipeline) else {
            throw Failure.noMetal
        }
        let descriptor = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: NeonPipeline.pixelFormat, width: width, height: height, mipmapped: false)
        descriptor.usage = .renderTarget
        descriptor.storageMode = .shared
        guard let texture = pipeline.device.makeTexture(descriptor: descriptor) else { throw Failure.renderFailed }
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = texture
        pass.colorAttachments[0].loadAction = .dontCare
        pass.colorAttachments[0].storeAction = .store
        guard let command = renderer.encode(scene, into: pass, width: width, height: height, delta: 0) else {
            throw Failure.renderFailed
        }
        command.commit()
        command.waitUntilCompleted()
        guard command.status == .completed else { throw Failure.renderFailed }

        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        texture.getBytes(&pixels, bytesPerRow: width * 4, from: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0)
        let info = CGBitmapInfo.byteOrder32Little.union(CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipFirst.rawValue))
        guard let provider = CGDataProvider(data: Data(pixels) as CFData),
              let space = CGColorSpace(name: CGColorSpace.sRGB),
              let image = CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32,
                                  bytesPerRow: width * 4, space: space, bitmapInfo: info, provider: provider,
                                  decode: nil, shouldInterpolate: false, intent: .defaultIntent)
        else { throw Failure.writeFailed }
        return (image, command.gpuEndTime - command.gpuStartTime)
    }
}
