import BeatCore
import ImageIO
import MetalKit
import MetalPerformanceShaders
import MotionKit
import os
import simd

private struct OceanFrame {
    var viewProj: simd_float4x4
    var eye, right, up, forward, size: V4
}

/// Egyszer elkészített, közös erőforrások: árnyalók, hálók, díszlet. `nil`, ha a gépen nem megy a Metal.
@MainActor
final class OceanPipeline {
    struct Mesh {
        let vertices: any MTLBuffer, indices: any MTLBuffer
        let count: Int
    }

    static let shared = OceanPipeline()
    static let output = MTLPixelFormat.bgra8Unorm, light = MTLPixelFormat.rgba16Float, samples = 4

    let device: any MTLDevice, queue: any MTLCommandQueue
    fileprivate let water, body, jelly, shaft, speck, caustic, final: any MTLRenderPipelineState
    fileprivate let solid, look, none: any MTLDepthStencilState
    fileprivate let noise: any MTLTexture
    fileprivate let meshes: [OceanModel: Mesh]
    fileprivate let reef: any MTLBuffer
    fileprivate let reefGroups: [(model: OceanModel, start: Int, count: Int)]

    private init?() {
        guard let device = MTLCreateSystemDefaultDevice(), let queue = device.makeCommandQueue() else { return nil }
        self.device = device
        self.queue = queue
        do {
            let library = try device.makeLibrary(source: oceanShaderSource, options: nil)
            enum Blend { case none, over, add }
            func state(_ vertex: String, _ fragment: String, _ format: MTLPixelFormat, _ blend: Blend = .none, scene: Bool = true) throws -> any MTLRenderPipelineState {
                let d = MTLRenderPipelineDescriptor()
                d.vertexFunction = library.makeFunction(name: vertex)
                d.fragmentFunction = library.makeFunction(name: fragment)
                let color = d.colorAttachments[0]!
                color.pixelFormat = format
                if scene {
                    d.rasterSampleCount = Self.samples
                    d.depthAttachmentPixelFormat = .depth32Float
                }
                if blend != .none {
                    color.isBlendingEnabled = true
                    color.sourceRGBBlendFactor = .one
                    color.destinationRGBBlendFactor = blend == .add ? .one : .oneMinusSourceAlpha
                    color.sourceAlphaBlendFactor = .zero
                    color.destinationAlphaBlendFactor = .one
                }
                return try device.makeRenderPipelineState(descriptor: d)
            }
            water = try state("fullVertex", "waterFragment", Self.light)
            body = try state("bodyVertex", "bodyFragment", Self.light)
            jelly = try state("bodyVertex", "jellyFragment", Self.light, .over)
            shaft = try state("shaftVertex", "shaftFragment", Self.light, .add)
            speck = try state("speckVertex", "speckFragment", Self.light, .over)
            caustic = try state("fullVertex", "causticFragment", .r16Float, scene: false)
            final = try state("fullVertex", "finalFragment", Self.output, scene: false)

            let texture = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba8Unorm, width: 1024, height: 1024, mipmapped: true)
            texture.usage = [.renderTarget, .shaderRead]
            texture.storageMode = .private
            let painter = try state("fullVertex", "noiseFragment", .rgba8Unorm, scene: false)
            guard let noise = device.makeTexture(descriptor: texture), let command = queue.makeCommandBuffer() else { return nil }
            Self.paint(noise, painter, command) { _ in }
            command.commit()
            self.noise = noise
        } catch {
            NSLog("Buborékbúvár: a Metal árnyalók nem fordultak le: \(error)")
            return nil
        }
        func depth(_ compare: MTLCompareFunction, writes: Bool) -> (any MTLDepthStencilState)? {
            let d = MTLDepthStencilDescriptor()
            d.depthCompareFunction = compare
            d.isDepthWriteEnabled = writes
            return device.makeDepthStencilState(descriptor: d)
        }
        guard let solid = depth(.less, writes: true), let look = depth(.less, writes: false), let none = depth(.always, writes: false) else { return nil }
        self.solid = solid
        self.look = look
        self.none = none

        // A hálók egymástól függetlenül, párhuzamosan készülnek.
        let all = OceanModel.allCases
        let made = OSAllocatedUnfairLock(initialState: [OceanModel: OceanMesh]())
        DispatchQueue.concurrentPerform(iterations: all.count) { i in
            let mesh = all[i].mesh
            made.withLock { $0[all[i]] = mesh }
        }
        var meshes: [OceanModel: Mesh] = [:]
        for (model, mesh) in made.withLock({ $0 }) {
            guard let vertices = device.makeBuffer(bytes: mesh.vertices, length: mesh.vertices.count * MemoryLayout<OceanVertex>.stride),
                  let indices = device.makeBuffer(bytes: mesh.indices, length: mesh.indices.count * 4) else { return nil }
            meshes[model] = Mesh(vertices: vertices, indices: indices, count: mesh.indices.count)
        }
        self.meshes = meshes
        let flat = OceanRenderer.flatten(OceanScene.reef)
        guard let reef = device.makeBuffer(bytes: flat.instances, length: flat.instances.count * MemoryLayout<OceanInstance>.stride) else { return nil }
        self.reef = reef
        reefGroups = flat.groups
    }

    fileprivate static func paint(_ texture: any MTLTexture, _ state: any MTLRenderPipelineState, _ command: any MTLCommandBuffer,
                                  _ setup: (any MTLRenderCommandEncoder) -> Void) {
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = texture
        pass.colorAttachments[0].loadAction = .dontCare
        pass.colorAttachments[0].storeAction = .store
        if let encoder = command.makeRenderCommandEncoder(descriptor: pass) {
            encoder.setRenderPipelineState(state)
            setup(encoder)
            encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
            encoder.endEncoding()
        }
        if texture.mipmapLevelCount > 1, let blit = command.makeBlitCommandEncoder() {
            blit.generateMipmaps(for: texture)
            blit.endEncoding()
        }
    }
}

@MainActor
final class OceanRenderer {
    private static let capacity = 1024
    private static let shafts = 11, specks = 420 + 150
    private let pipeline: OceanPipeline
    private let buffers: [any MTLBuffer]
    private let caustics: any MTLTexture
    private let inFlight = DispatchSemaphore(value: 3)
    private var index = 0
    private var targets: (color: any MTLTexture, depth: any MTLTexture, image: any MTLTexture, small: any MTLTexture, soft: any MTLTexture)?
    private let shrink: MPSImageBilinearScale, blur: MPSImageGaussianBlur
    /// Az utoljára elkészült képkocka GPU-ideje (mp).
    let gpuTime = OSAllocatedUnfairLock(initialState: 0.0)

    init?(pipeline: OceanPipeline) {
        self.pipeline = pipeline
        let device = pipeline.device
        buffers = (0..<3).compactMap { _ in device.makeBuffer(length: Self.capacity * MemoryLayout<OceanInstance>.stride) }
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .r16Float, width: 512, height: 512, mipmapped: true)
        d.usage = [.renderTarget, .shaderRead]
        d.storageMode = .private
        guard buffers.count == 3, let caustics = device.makeTexture(descriptor: d) else { return nil }
        self.caustics = caustics
        shrink = MPSImageBilinearScale(device: device)
        blur = MPSImageGaussianBlur(device: device, sigma: 5)
        blur.edgeMode = .clamp
    }

    nonisolated static func flatten(_ groups: [OceanScene.Group]) -> (instances: [OceanInstance], groups: [(model: OceanModel, start: Int, count: Int)]) {
        var instances: [OceanInstance] = [], result: [(model: OceanModel, start: Int, count: Int)] = []
        for group in groups {
            result.append((group.model, instances.count, group.instances.count))
            instances += group.instances
        }
        return (instances, result)
    }

    private func makeTargets(_ width: Int, _ height: Int) -> Bool {
        if let targets, targets.image.width == width, targets.image.height == height { return true }
        func texture(_ format: MTLPixelFormat, _ w: Int, _ h: Int, samples: Int = 1, _ usage: MTLTextureUsage, memoryless: Bool = false) -> (any MTLTexture)? {
            let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: format, width: max(1, w), height: max(1, h), mipmapped: false)
            d.usage = usage
            d.storageMode = memoryless ? .memoryless : .private
            if samples > 1 {
                d.textureType = .type2DMultisample
                d.sampleCount = samples
            }
            return pipeline.device.makeTexture(descriptor: d)
        }
        guard let color = texture(OceanPipeline.light, width, height, samples: OceanPipeline.samples, .renderTarget, memoryless: true),
              let depth = texture(.depth32Float, width, height, samples: OceanPipeline.samples, .renderTarget, memoryless: true),
              let image = texture(OceanPipeline.light, width, height, [.renderTarget, .shaderRead]),
              let small = texture(OceanPipeline.light, width / 4, height / 4, [.shaderRead, .shaderWrite]),
              let soft = texture(OceanPipeline.light, width / 4, height / 4, [.shaderRead, .shaderWrite]) else { return false }
        targets = (color, depth, image, small, soft)
        return true
    }

    private static func frame(time: Double, width: Int, height: Int, light: Float) -> OceanFrame {
        let t = Float(time.truncatingRemainder(dividingBy: 7200))
        let camera = OceanCamera(time: time, aspect: Float(width) / Float(max(1, height)))
        let eye = camera.eye, forward = camera.forward, right = camera.right, up = camera.up
        let tall = camera.tall, wide = camera.wide, near = OceanCamera.near, far: Float = 140
        let view = simd_float4x4(columns: (V4(right.x, up.x, -forward.x, 0), V4(right.y, up.y, -forward.y, 0), V4(right.z, up.z, -forward.z, 0),
                                           V4(-dot(right, eye), -dot(up, eye), dot(forward, eye), 1)))
        let projection = simd_float4x4(columns: ([1 / wide, 0, 0, 0], [0, 1 / tall, 0, 0], [0, 0, far / (near - far), -1], [0, 0, near * far / (near - far), 0]))
        return OceanFrame(viewProj: projection * view, eye: V4(eye, t), right: V4(right, wide), up: V4(up, tall), forward: V4(forward, light),
                          size: [Float(width), Float(height), 0, 0])
    }

    /// - Parameter light: 1 a teljes fényerő; játék közben kicsit sötétebb, hogy a lékek kiemelkedjenek.
    /// - Parameters:
    ///   - visitor: az üvegnek úszó nagy állat.
    ///   - tau: most − a vendég `hitsAt` ideje.
    func encode(time: Double, light: Float, visitor: OceanVisitor? = nil, tau: Double = 0, calm: Bool = false,
                into output: any MTLTexture) -> (any MTLCommandBuffer)? {
        guard makeTargets(output.width, output.height), let targets, let command = pipeline.queue.makeCommandBuffer() else { return nil }
        inFlight.wait()
        let semaphore = inFlight, gpu = gpuTime
        command.addCompletedHandler { @Sendable done in
            let seconds = done.gpuEndTime - done.gpuStartTime
            gpu.withLock { $0 = seconds }
            semaphore.signal()
        }
        index = (index + 1) % buffers.count
        let aspect = Float(output.width) / Float(max(1, output.height))
        let buffer = buffers[index], flat = Self.flatten(OceanScene.creatures(at: time, visitor: visitor, tau: tau, aspect: aspect, calm: calm))
        precondition(flat.instances.count <= Self.capacity)
        flat.instances.withUnsafeBytes { buffer.contents().copyMemory(from: $0.baseAddress!, byteCount: $0.count) }

        var frame = Self.frame(time: time, width: output.width, height: output.height, light: light)
        let size = MemoryLayout<OceanFrame>.stride
        var clock = frame.eye.w
        OceanPipeline.paint(caustics, pipeline.caustic, command) { $0.setFragmentBytes(&clock, length: 4, index: 0) }

        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = targets.color
        pass.colorAttachments[0].resolveTexture = targets.image
        pass.colorAttachments[0].loadAction = .dontCare
        pass.colorAttachments[0].storeAction = .multisampleResolve
        pass.depthAttachment.texture = targets.depth
        pass.depthAttachment.loadAction = .clear
        pass.depthAttachment.clearDepth = 1
        pass.depthAttachment.storeAction = .dontCare
        guard let encoder = command.makeRenderCommandEncoder(descriptor: pass) else { command.commit(); return nil }
        encoder.setFragmentTexture(pipeline.noise, index: 0)
        encoder.setFragmentTexture(caustics, index: 1)
        encoder.setFragmentBytes(&frame, length: size, index: 0)
        encoder.setVertexBytes(&frame, length: size, index: 2)

        encoder.setDepthStencilState(pipeline.none)
        encoder.setRenderPipelineState(pipeline.water)
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)

        func draw(_ groups: [(model: OceanModel, start: Int, count: Int)], from buffer: any MTLBuffer) {
            for group in groups {
                guard let mesh = pipeline.meshes[group.model] else { continue }
                encoder.setVertexBuffer(mesh.vertices, offset: 0, index: 0)
                encoder.setVertexBuffer(buffer, offset: group.start * MemoryLayout<OceanInstance>.stride, index: 1)
                encoder.drawIndexedPrimitives(type: .triangle, indexCount: mesh.count, indexType: .uint32, indexBuffer: mesh.indices,
                                              indexBufferOffset: 0, instanceCount: group.count)
            }
        }
        encoder.setDepthStencilState(pipeline.solid)
        encoder.setRenderPipelineState(pipeline.body)
        draw(flat.groups.filter { $0.model != .jelly }, from: buffer)
        draw(pipeline.reefGroups, from: pipeline.reef)

        encoder.setDepthStencilState(pipeline.look)
        encoder.setRenderPipelineState(pipeline.jelly)
        draw(flat.groups.filter { $0.model == .jelly }, from: buffer)
        encoder.setVertexBytes(&frame, length: size, index: 0)
        encoder.setRenderPipelineState(pipeline.shaft)
        encoder.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4, instanceCount: Self.shafts)
        encoder.setRenderPipelineState(pipeline.speck)
        encoder.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4, instanceCount: Self.specks)
        encoder.endEncoding()

        shrink.encode(commandBuffer: command, sourceTexture: targets.image, destinationTexture: targets.small)
        blur.encode(commandBuffer: command, sourceTexture: targets.small, destinationTexture: targets.soft)
        OceanPipeline.paint(output, pipeline.final, command) {
            $0.setFragmentBytes(&frame, length: size, index: 0)
            $0.setFragmentTexture(targets.image, index: 0)
            $0.setFragmentTexture(targets.soft, index: 1)
        }
        return command
    }

    /// Képernyőn kívüli kép szemrevételezéshez, a GPU-idővel együtt.
    static func image(time: Double, width: Int, height: Int, light: Float,
                      visitor: OceanVisitor? = nil, tau: Double = 0, calm: Bool = false) -> (image: CGImage, gpu: Double)? {
        guard let pipeline = OceanPipeline.shared, let renderer = OceanRenderer(pipeline: pipeline) else { return nil }
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: OceanPipeline.output, width: width, height: height, mipmapped: false)
        d.usage = .renderTarget
        d.storageMode = .shared
        guard let texture = pipeline.device.makeTexture(descriptor: d), let command = renderer.encode(time: time, light: light, visitor: visitor, tau: tau, calm: calm, into: texture) else { return nil }
        command.commit()
        command.waitUntilCompleted()
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        texture.getBytes(&pixels, bytesPerRow: width * 4, from: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0)
        let info = CGBitmapInfo.byteOrder32Little.union(CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipFirst.rawValue))
        guard command.status == .completed, let provider = CGDataProvider(data: Data(pixels) as CFData), let space = CGColorSpace(name: CGColorSpace.sRGB),
              let image = CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: width * 4, space: space,
                                  bitmapInfo: info, provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent) else { return nil }
        return (image, command.gpuEndTime - command.gpuStartTime)
    }
}
