import MetalKit
import MetalPerformanceShaders
import simd
import SolidKit

/// Egyezik az árnyaló `Frame` elrendezésével.
private struct Frame {
    struct Light { var place = V4.zero, color = V4.zero }

    var viewProj, sunProj: simd_float4x4
    var eye, bounds, size, sunDir, sunColor, zenith, horizon, cloud, fog, extra: V4
    var lights: (Light, Light, Light, Light)
}

/// Egyszer elkészített, közös erőforrások. `nil`, ha a gépen nem megy a Metal.
@MainActor
final class LandPipeline {
    static let shared = LandPipeline()
    static let output = MTLPixelFormat.bgra8Unorm, light = MTLPixelFormat.rgba16Float, samples = 4

    let device: any MTLDevice, queue: any MTLCommandQueue
    fileprivate let sky, body, fur, shadow, corner, merge, final: any MTLRenderPipelineState
    fileprivate let solid, none: any MTLDepthStencilState
    private var lands: [FruitPlace: [SolidBuffer?]] = [:]

    private init?() {
        guard let device = MTLCreateSystemDefaultDevice(), let queue = device.makeCommandQueue() else { return nil }
        self.device = device
        self.queue = queue
        do {
            let library = try device.makeLibrary(source: landShaderSource, options: nil)
            func state(_ vertex: String, _ fragment: String?, _ format: MTLPixelFormat?, scene: Bool = false) throws -> any MTLRenderPipelineState {
                let d = MTLRenderPipelineDescriptor()
                d.vertexFunction = library.makeFunction(name: vertex)
                d.fragmentFunction = fragment.flatMap(library.makeFunction)
                if scene { d.rasterSampleCount = Self.samples }
                if scene || format == nil { d.depthAttachmentPixelFormat = .depth32Float }
                if let format { d.colorAttachments[0].pixelFormat = format }
                return try device.makeRenderPipelineState(descriptor: d)
            }
            sky = try state("skyVertex", "skyFragment", Self.light, scene: true)
            body = try state("bodyVertex", "landFragment", Self.light, scene: true)
            fur = try state("furVertex", "landFragment", Self.light, scene: true)
            shadow = try state("shadowVertex", nil, nil)
            corner = try state("fullVertex", "cornerFragment", .r8Unorm)
            merge = try state("fullVertex", "mergeFragment", Self.light)
            final = try state("fullVertex", "finalFragment", Self.output)
        } catch {
            NSLog("Gyümölcsvihar: a Metal árnyalók nem fordultak le: \(error)")
            return nil
        }
        func depth(_ compare: MTLCompareFunction, writes: Bool) -> (any MTLDepthStencilState)? {
            let d = MTLDepthStencilDescriptor()
            d.depthCompareFunction = compare
            d.isDepthWriteEnabled = writes
            return device.makeDepthStencilState(descriptor: d)
        }
        guard let solid = depth(.less, writes: true), let none = depth(.lessEqual, writes: false) else { return nil }
        (self.solid, self.none) = (solid, none)
    }

    func buffers(of place: FruitPlace) -> [SolidBuffer?] {
        if let made = lands[place] { return made }
        let made = place.land.parts().map { SolidBuffer($0, device: device) }
        lands[place] = made
        return made
    }

    /// A hálók a háttérben készülnek, hogy a helyszínváltás ne akadjon meg.
    func prepare(_ place: FruitPlace) async {
        guard lands[place] == nil else { return }
        let parts = await Task.detached(priority: .userInitiated) { place.land.parts() }.value
        if lands[place] == nil { lands[place] = parts.map { SolidBuffer($0, device: device) } }
    }
}

@MainActor
final class LandRenderer {
    private static let capacity = 2048, shells = 14, near: Float = 1, far: Float = 400
    static let eye: V3 = [0, 1.5, 6]

    private struct Targets { var color, depth, plain, solid, corner, room, small, soft: any MTLTexture }

    private let pipeline: LandPipeline
    private let buffers: [any MTLBuffer]
    private let inFlight = DispatchSemaphore(value: 3)
    private var index = 0
    private var targets: Targets?
    private let sunMap: any MTLTexture
    private let shrink: MPSImageBilinearScale, blur: MPSImageGaussianBlur

    init?(pipeline: LandPipeline) {
        self.pipeline = pipeline
        let device = pipeline.device
        buffers = (0..<3).compactMap { _ in device.makeBuffer(length: Self.capacity * MemoryLayout<InstanceData>.stride) }
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .depth32Float, width: 3072, height: 3072, mipmapped: false)
        d.usage = [.renderTarget, .shaderRead]
        d.storageMode = .private
        guard buffers.count == 3, let sunMap = device.makeTexture(descriptor: d) else { return nil }
        self.sunMap = sunMap
        shrink = MPSImageBilinearScale(device: device)
        blur = MPSImageGaussianBlur(device: device, sigma: 7)
        blur.edgeMode = .clamp
    }

    private func makeTargets(_ width: Int, _ height: Int) -> Targets? {
        if let targets, targets.plain.width == width, targets.plain.height == height { return targets }
        func texture(_ format: MTLPixelFormat, _ w: Int, _ h: Int, _ usage: MTLTextureUsage, many: Bool = false, mips: Bool = false) -> (any MTLTexture)? {
            let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: format, width: max(1, w), height: max(1, h), mipmapped: mips)
            d.usage = usage
            d.storageMode = many ? .memoryless : .private
            if many {
                d.textureType = .type2DMultisample
                d.sampleCount = LandPipeline.samples
            }
            return pipeline.device.makeTexture(descriptor: d)
        }
        let read: MTLTextureUsage = [.renderTarget, .shaderRead], light = LandPipeline.light
        guard let color = texture(light, width, height, .renderTarget, many: true), let depth = texture(.depth32Float, width, height, .renderTarget, many: true),
              let plain = texture(light, width, height, read), let solid = texture(.depth32Float, width, height, read),
              let corner = texture(.r8Unorm, width / 2, height / 2, read), let room = texture(light, width, height, read, mips: true),
              let small = texture(light, width / 4, height / 4, [.shaderRead, .shaderWrite]),
              let soft = texture(light, width / 4, height / 4, [.shaderRead, .shaderWrite]) else { return nil }
        targets = Targets(color: color, depth: depth, plain: plain, solid: solid, corner: corner, room: room, small: small, soft: soft)
        return targets
    }

    private static func frame(_ look: LandLook, _ moment: LandMoment, _ port: FruitViewport) -> Frame {
        let wide = Float(port.size.width / port.scale), tall = Float(port.size.height / port.scale), below = Float((port.size.height - port.floor) / port.scale)
        let bounds: V4 = [-wide / 2, -below, wide, tall], sun = normalize(look.sun)
        // Az árnyéktérkép a szereplők környékét fedi.
        let center: V3 = [0, 1.5, -5], from = center + sun * 30
        let shadow = simd_float4x4(rows: [[1 / 9.5, 0, 0, 0], [0, 1 / 9.5, 0, 0], [0, 0, 1 / 60, 0], [0, 0, 0, 1]])
            * SolidCamera.view(from: from, to: center, up: abs(sun.y) > 0.95 ? [0, 0, -1] : [0, 1, 0])
        func light(_ i: Int) -> Frame.Light {
            guard look.lights.indices.contains(i) else { return .init() }
            return .init(place: V4(look.lights[i].place, look.lights[i].reach), color: V4(look.lights[i].color, 0))
        }
        return Frame(viewProj: SolidCamera.window(eye: eye, bounds: bounds, near: near, far: far), sunProj: shadow,
                     eye: V4(eye, Float(moment.time.truncatingRemainder(dividingBy: 7200))), bounds: bounds,
                     size: [Float(port.size.width), Float(port.size.height), 0, moment.isCalm ? 1 : 0], sunDir: V4(sun, look.strength),
                     sunColor: V4(look.sunColor, look.disc), zenith: V4(look.zenith, look.clouds), horizon: V4(look.horizon, look.stars),
                     cloud: V4(look.cloudColor, look.cloudSpeed), fog: V4(look.fog, look.fogDensity),
                     extra: [look.blur, moment.isCalm ? 0 : look.wind, 0, look.aurora], lights: (light(0), light(1), light(2), light(3)))
    }

    /// - Parameter players: a nagyítás ugyanaz, mint a gyümölcsök rajzánál.
    func encode(_ place: FruitPlace, _ moment: LandMoment, players: Int, into output: any MTLTexture) -> (any MTLCommandBuffer)? {
        guard let targets = makeTargets(output.width, output.height), let command = pipeline.queue.makeCommandBuffer() else { return nil }
        inFlight.wait()
        let semaphore = inFlight
        command.addCompletedHandler { @Sendable _ in semaphore.signal() }
        index = (index + 1) % buffers.count
        let buffer = buffers[index], meshes = pipeline.buffers(of: place), land = place.land

        var instances: [InstanceData] = [], groups: [(mesh: SolidBuffer, start: Int, count: Int)] = []
        for (part, list) in Dictionary(grouping: land.pose(moment), by: \.part).sorted(by: { $0.key < $1.key }) {
            guard meshes.indices.contains(part), let mesh = meshes[part] else { continue }
            let shown = list.prefix(Self.capacity - instances.count)
            groups.append((mesh, instances.count, shown.count))
            instances += shown.map { InstanceData($0, fur: mesh.fur, sway: mesh.sway) }
        }
        instances.withUnsafeBytes { if let from = $0.baseAddress { buffer.contents().copyMemory(from: from, byteCount: $0.count) } }

        let port = FruitViewport(size: CGSize(width: output.width, height: output.height), players: players)
        var frame = Self.frame(land.look(min(1, max(0, moment.mood))), moment, port)
        let size = MemoryLayout<Frame>.stride, stride = MemoryLayout<InstanceData>.stride

        func draw(_ encoder: any MTLRenderCommandEncoder, _ mesh: SolidBuffer, _ start: Int, _ count: Int) {
            encoder.setVertexBuffer(mesh.vertices, offset: 0, index: 0)
            encoder.setVertexBuffer(buffer, offset: start * stride, index: 1)
            encoder.drawIndexedPrimitives(type: .triangle, indexCount: mesh.count, indexType: .uint32, indexBuffer: mesh.indices, indexBufferOffset: 0,
                                          instanceCount: count)
        }

        let shadow = MTLRenderPassDescriptor()
        shadow.depthAttachment.texture = sunMap
        shadow.depthAttachment.loadAction = .clear
        shadow.depthAttachment.clearDepth = 1
        shadow.depthAttachment.storeAction = .store
        if let encoder = command.makeRenderCommandEncoder(descriptor: shadow) {
            encoder.setRenderPipelineState(pipeline.shadow)
            encoder.setDepthStencilState(pipeline.solid)
            encoder.setVertexBytes(&frame, length: size, index: 2)
            for group in groups { draw(encoder, group.mesh, group.start, group.count) }
            encoder.endEncoding()
        }

        let main = MTLRenderPassDescriptor()
        main.colorAttachments[0].texture = targets.color
        main.colorAttachments[0].resolveTexture = targets.plain
        main.colorAttachments[0].loadAction = .dontCare
        main.colorAttachments[0].storeAction = .multisampleResolve
        main.depthAttachment.texture = targets.depth
        main.depthAttachment.resolveTexture = targets.solid
        main.depthAttachment.loadAction = .clear
        main.depthAttachment.clearDepth = 1
        main.depthAttachment.storeAction = .multisampleResolve
        if let encoder = command.makeRenderCommandEncoder(descriptor: main) {
            encoder.setVertexBytes(&frame, length: size, index: 2)
            encoder.setFragmentBytes(&frame, length: size, index: 0)
            encoder.setFragmentTexture(sunMap, index: 0)
            encoder.setDepthStencilState(pipeline.solid)
            encoder.setRenderPipelineState(pipeline.body)
            for group in groups { draw(encoder, group.mesh, group.start, group.count) }
            encoder.setRenderPipelineState(pipeline.fur)
            for group in groups where group.mesh.fur > 0 { draw(encoder, group.mesh, group.start, group.count * Self.shells) }
            // Az ég a végén: csak ott fut le, ahol semmi nem takarja.
            encoder.setDepthStencilState(pipeline.none)
            encoder.setRenderPipelineState(pipeline.sky)
            encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
            encoder.endEncoding()
        }
        paint(targets.corner, pipeline.corner, command, &frame, [targets.solid])
        paint(targets.room, pipeline.merge, command, &frame, [targets.plain, targets.corner])
        if let blit = command.makeBlitCommandEncoder() {
            blit.generateMipmaps(for: targets.room)
            blit.endEncoding()
        }
        shrink.encode(commandBuffer: command, sourceTexture: targets.room, destinationTexture: targets.small)
        blur.encode(commandBuffer: command, sourceTexture: targets.small, destinationTexture: targets.soft)
        paint(output, pipeline.final, command, &frame, [targets.room, targets.soft, targets.solid])
        return command
    }

    private func paint(_ texture: any MTLTexture, _ state: any MTLRenderPipelineState, _ command: any MTLCommandBuffer, _ frame: inout Frame,
                       _ sources: [any MTLTexture]) {
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = texture
        pass.colorAttachments[0].loadAction = .dontCare
        pass.colorAttachments[0].storeAction = .store
        guard let encoder = command.makeRenderCommandEncoder(descriptor: pass) else { return }
        encoder.setRenderPipelineState(state)
        encoder.setFragmentBytes(&frame, length: MemoryLayout<Frame>.stride, index: 0)
        for (i, source) in sources.enumerated() { encoder.setFragmentTexture(source, index: i) }
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        encoder.endEncoding()
    }

    /// Egy rajzoló minden állóképhez: a képernyőn kívüli céltextúrák újra felhasználhatók.
    private static let still = LandPipeline.shared.flatMap { LandRenderer(pipeline: $0) }

    /// Képernyőn kívüli kép, a GPU-idővel együtt.
    static func image(_ place: FruitPlace, _ moment: LandMoment, players: Int, width: Int, height: Int) -> (image: CGImage, gpu: Double)? {
        guard let renderer = still else { return nil }
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: LandPipeline.output, width: width, height: height, mipmapped: false)
        d.usage = .renderTarget
        d.storageMode = .shared
        guard let texture = renderer.pipeline.device.makeTexture(descriptor: d),
              let command = renderer.encode(place, moment, players: players, into: texture) else { return nil }
        command.commit()
        command.waitUntilCompleted()
        guard command.status == .completed, let image = SolidCamera.image(of: texture) else { return nil }
        return (image, command.gpuEndTime - command.gpuStartTime)
    }
}
