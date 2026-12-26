import FoamCore
import MetalKit
import MetalPerformanceShaders
import os
import simd
import SolidKit

/// Egyezik az árnyaló `Frame` elrendezésével.
private struct Frame {
    struct Light { var place = V4.zero, color = V4.zero }

    var viewProj, sunProj, lampProj: simd_float4x4
    var eye, bounds, size, sunDir, sunColor, sky, horizon, lampPlace, lampColor, wall, ground, fog, extra: V4
    var panes: (V4, V4)
    var dirty: V4
    var lights: (Light, Light, Light, Light)
}

/// Egyszer elkészített, közös erőforrások. `nil`, ha a gépen nem megy a Metal.
@MainActor
final class GlassPipeline {
    static let shared = GlassPipeline()
    static let output = MTLPixelFormat.bgra8Unorm, light = MTLPixelFormat.rgba16Float, samples = 4

    let device: any MTLDevice, queue: any MTLCommandQueue
    fileprivate let body, fur, shadow, glass, facade, drop, corner, merge, final: any MTLRenderPipelineState
    fileprivate let solid, look, none: any MTLDepthStencilState
    private var rooms: [RoomKind: [SolidBuffer?]] = [:]

    private init?() {
        guard let device = MTLCreateSystemDefaultDevice(), let queue = device.makeCommandQueue() else { return nil }
        self.device = device
        self.queue = queue
        do {
            let library = try device.makeLibrary(source: glassShaderSource, options: nil)
            func state(_ vertex: String, _ fragment: String?, _ format: MTLPixelFormat?, scene: Bool = false, blends: Bool = false) throws -> any MTLRenderPipelineState {
                let d = MTLRenderPipelineDescriptor()
                d.vertexFunction = library.makeFunction(name: vertex)
                d.fragmentFunction = fragment.flatMap(library.makeFunction)
                if scene { d.rasterSampleCount = Self.samples }
                if scene || format == nil { d.depthAttachmentPixelFormat = .depth32Float }
                if let format { d.colorAttachments[0].pixelFormat = format }
                if blends, let color = d.colorAttachments[0] {
                    color.isBlendingEnabled = true
                    color.sourceRGBBlendFactor = .one
                    color.destinationRGBBlendFactor = .oneMinusSourceAlpha
                    color.sourceAlphaBlendFactor = .zero
                    color.destinationAlphaBlendFactor = .one
                }
                return try device.makeRenderPipelineState(descriptor: d)
            }
            body = try state("bodyVertex", "roomFragment", Self.light, scene: true)
            fur = try state("furVertex", "roomFragment", Self.light, scene: true)
            shadow = try state("shadowVertex", nil, nil)
            glass = try state("glassVertex", "glassFragment", Self.light, scene: true)
            facade = try state("bodyVertex", "facadeFragment", Self.light, scene: true)
            drop = try state("dropVertex", "dropFragment", Self.light, scene: true, blends: true)
            corner = try state("fullVertex", "cornerFragment", .r8Unorm)
            merge = try state("fullVertex", "mergeFragment", Self.light)
            final = try state("fullVertex", "finalFragment", Self.output)
        } catch {
            NSLog("Habparádé: a Metal árnyalók nem fordultak le: \(error)")
            return nil
        }
        func depth(_ compare: MTLCompareFunction, writes: Bool) -> (any MTLDepthStencilState)? {
            let d = MTLDepthStencilDescriptor()
            d.depthCompareFunction = compare
            d.isDepthWriteEnabled = writes
            return device.makeDepthStencilState(descriptor: d)
        }
        guard let solid = depth(.less, writes: true), let look = depth(.less, writes: false), let none = depth(.always, writes: false) else { return nil }
        (self.solid, self.look, self.none) = (solid, look, none)
    }

    /// A szoba hálói; az első kérésnél készülnek el, vagy előre a `prepare`-rel.
    func meshes(of room: RoomKind) -> [SolidBuffer?] {
        if let made = rooms[room] { return made }
        let made = upload(room.room.parts())
        rooms[room] = made
        return made
    }

    private func upload(_ parts: [SolidPart]) -> [SolidBuffer?] { parts.map { SolidBuffer($0, device: device) } }

    /// A többi szoba hálói a háttérben készülnek, hogy a váltás ne akadjon meg.
    func prepare(_ room: RoomKind) async {
        guard rooms[room] == nil else { return }
        let parts = await Task.detached(priority: .userInitiated) { room.room.parts() }.value
        if rooms[room] == nil { rooms[room] = upload(parts) }
    }
}

@MainActor
final class GlassRenderer {
    private static let capacity = 1536, drops = 120, shells = 14, near: Float = 1, far: Float = 16
    /// A néző távolsága az üvegtől és szemmagassága (m).
    private static let distance: Float = 5, eyeLevel: Float = 1.45

    private struct Targets {
        var color, depth, front, frontDepth, room, solid, plain, corner, image, small, soft: any MTLTexture
    }

    private struct Slot {
        let instances: any MTLBuffer, drops: any MTLBuffer
        var grids: [(any MTLTexture)?] = [nil, nil]
    }

    private let pipeline: GlassPipeline
    private var slots: [Slot]
    private let inFlight = DispatchSemaphore(value: 3)
    private var index = 0
    private var targets: Targets?
    private let sunMap: any MTLTexture, lampMap: any MTLTexture
    private var facade: (key: [Float], mesh: SolidBuffer?)?
    private let residents: [SolidBuffer?]
    private let shrink: MPSImageBilinearScale, blur: MPSImageGaussianBlur

    init?(pipeline: GlassPipeline) {
        self.pipeline = pipeline
        let device = pipeline.device
        slots = (0..<3).compactMap { _ in
            guard let a = device.makeBuffer(length: Self.capacity * MemoryLayout<InstanceData>.stride),
                  let b = device.makeBuffer(length: Self.drops * MemoryLayout<V4>.stride) else { return nil }
            return Slot(instances: a, drops: b)
        }
        func map(_ side: Int) -> (any MTLTexture)? {
            let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .depth32Float, width: side, height: side, mipmapped: false)
            d.usage = [.renderTarget, .shaderRead]
            d.storageMode = .private
            return device.makeTexture(descriptor: d)
        }
        guard slots.count == 3, let sunMap = map(2048), let lampMap = map(2048) else { return nil }
        self.sunMap = sunMap
        self.lampMap = lampMap
        residents = Facade.parts().map { SolidBuffer($0, device: device) }
        shrink = MPSImageBilinearScale(device: device)
        blur = MPSImageGaussianBlur(device: device, sigma: 7)
        blur.edgeMode = .clamp
    }

    private func makeTargets(_ width: Int, _ height: Int) -> Targets? {
        if let targets, targets.image.width == width, targets.image.height == height { return targets }
        func texture(_ format: MTLPixelFormat, _ w: Int, _ h: Int, _ usage: MTLTextureUsage, many: Bool = false, mips: Bool = false) -> (any MTLTexture)? {
            let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: format, width: max(1, w), height: max(1, h), mipmapped: mips)
            d.usage = usage
            d.storageMode = many ? .memoryless : .private
            if many {
                d.textureType = .type2DMultisample
                d.sampleCount = GlassPipeline.samples
            }
            return pipeline.device.makeTexture(descriptor: d)
        }
        let read: MTLTextureUsage = [.renderTarget, .shaderRead], light = GlassPipeline.light
        guard let color = texture(light, width, height, .renderTarget, many: true), let depth = texture(.depth32Float, width, height, .renderTarget, many: true),
              let front = texture(light, width, height, .renderTarget, many: true), let frontDepth = texture(.depth32Float, width, height, .renderTarget, many: true),
              let plain = texture(light, width, height, read), let solid = texture(.depth32Float, width, height, read),
              let corner = texture(.r8Unorm, width / 2, height / 2, read), let room = texture(light, width, height, read, mips: true),
              let image = texture(light, width, height, read), let small = texture(light, width / 4, height / 4, [.shaderRead, .shaderWrite]),
              let soft = texture(light, width / 4, height / 4, [.shaderRead, .shaderWrite]) else { return nil }
        targets = Targets(color: color, depth: depth, front: front, frontDepth: frontDepth, room: room, solid: solid, plain: plain, corner: corner,
                          image: image, small: small, soft: soft)
        return targets
    }

    // MARK: Nézőpont és fények

    private static func sun(_ direction: V3) -> simd_float4x4 {
        let center: V3 = [0, 1.5, -2.4], eye = center + direction * 8
        return simd_float4x4(rows: [[1 / 5.2, 0, 0, 0], [0, 1 / 4.2, 0, 0], [0, 0, 1 / 16, 0], [0, 0, 0, 1]]) * SolidCamera.view(from: eye, to: center, up: [0, 1, 0])
    }

    private static func lamp(_ place: V3) -> simd_float4x4 {
        let near: Float = 0.12, far: Float = 7, k = far / (far - near), s: Float = 1 / 1.75
        return simd_float4x4(rows: [[s, 0, 0, 0], [0, s, 0, 0], [0, 0, k, -k * near], [0, 0, 1, 0]])
            * SolidCamera.view(from: place, to: place - [0, 1, 0], up: [0, 0, -1])
    }

    private static func frame(_ scene: GlassScene, _ moment: RoomMoment, width: Int, height: Int) -> Frame {
        let size = CGSize(width: width, height: height), port = FoamViewport(size, tall: scene.tall, wide: scene.wide)
        let wide = Float(Double(width) / port.scale), tall = Float(Double(height) / port.scale)
        let bounds: V4 = [-wide / 2, -Float(FoamViewport.below), wide, tall]
        let eye: V3 = [moment.isCalm ? 0 : Float(scene.viewpoint) * 0.6, eyeLevel, distance]
        let day = Daylight.at(scene.daylight), look = scene.room.room.look
        func pane(_ i: Int) -> V4 {
            guard scene.panes.indices.contains(i) else { return .zero }
            let p = scene.panes[i]
            return [Float(p.origin.x), Float(p.origin.y), Float(p.size.x), Float(p.size.y)]
        }
        func light(_ i: Int) -> Frame.Light {
            guard look.lights.indices.contains(i) else { return .init() }
            return .init(place: V4(look.lights[i].place, look.lights[i].reach), color: V4(look.lights[i].color, 0))
        }
        func dirty(_ i: Int) -> Float { scene.panes.indices.contains(i) && scene.panes[i].glass != nil ? 1 : 0 }
        return Frame(viewProj: SolidCamera.window(eye: eye, bounds: bounds, near: near, far: far), sunProj: sun(day.direction), lampProj: lamp(look.lamp),
                     eye: V4(eye, Float(moment.time.truncatingRemainder(dividingBy: 3600))), bounds: bounds,
                     size: [Float(width), Float(height), Float(scene.panes.count), moment.isCalm ? 1 : 0], sunDir: V4(day.direction, day.strength),
                     sunColor: V4(day.sun, 0), sky: V4(day.sky, Float(scene.daylight)), horizon: V4(day.horizon, 0), lampPlace: V4(look.lamp, day.lamp),
                     lampColor: V4(look.lampColor, 0), wall: V4(look.wall, 0), ground: V4(look.floor, 0), fog: V4(look.fog, look.fogDensity),
                     extra: [look.caustics, Float(scene.curtain), moment.party, Float(scene.wipe)], panes: (pane(0), pane(1)),
                     dirty: [dirty(0), dirty(1), 0, 0], lights: (light(0), light(1), light(2), light(3)))
    }

    // MARK: Feltöltés

    /// A rács 8 bites textúrába; a köbös simítás eltünteti a lépcsőit.
    private func upload(_ glass: FoamCore.Glass, slot: Int, pane: Int) {
        if slots[slot].grids[pane]?.width != glass.columns || slots[slot].grids[pane]?.height != glass.rows {
            let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba8Unorm, width: glass.columns, height: glass.rows, mipmapped: false)
            d.storageMode = .shared
            slots[slot].grids[pane] = pipeline.device.makeTexture(descriptor: d)
        }
        let bytes = glass.cells.map { SIMD4<UInt8>(($0 * 255).clamped(lowerBound: .zero, upperBound: V4(repeating: 255))) }
        bytes.withUnsafeBytes {
            slots[slot].grids[pane]?.replace(region: MTLRegionMake2D(0, 0, glass.columns, glass.rows), mipmapLevel: 0, withBytes: $0.baseAddress!,
                                             bytesPerRow: glass.columns * 4)
        }
    }

    private func wall(_ scene: GlassScene, _ bounds: V4) -> SolidBuffer? {
        let key = scene.panes.flatMap { [Float($0.origin.x), Float($0.origin.y), Float($0.size.x), Float($0.size.y)] } + [bounds.z, bounds.w]
        if let facade, facade.key == key { return facade.mesh }
        let mesh = SolidBuffer(SolidPart(mesh: Facade.mesh(panes: scene.panes, reach: bounds.z / 2, top: bounds.y + bounds.w)), device: pipeline.device)
        facade = (key, mesh)
        return mesh
    }

    /// Az ablakokat befoglaló téglalap képpontban, a homályosításhoz kis ráhagyással.
    private static func window(_ scene: GlassScene, _ bounds: V4, width: Int, height: Int) -> MTLScissorRect {
        let panes = scene.panes
        let low = panes.map { scene.inward($0.origin) }.reduce(SIMD2(repeating: .infinity)) { simd_min($0, $1) } - 0.12
        let high = panes.map { scene.inward($0.origin + $0.size) }.reduce(SIMD2(repeating: -.infinity)) { simd_max($0, $1) } + 0.12
        func x(_ v: Double) -> Int { min(width, max(0, Int((v - Double(bounds.x)) / Double(bounds.z) * Double(width)))) }
        func y(_ v: Double) -> Int { min(height, max(0, height - Int((v - Double(bounds.y)) / Double(bounds.w) * Double(height)))) }
        guard !panes.isEmpty, x(high.x) > x(low.x) + 2, y(low.y) > y(high.y) + 2 else { return MTLScissorRect(x: 0, y: 0, width: width, height: height) }
        return MTLScissorRect(x: x(low.x), y: y(high.y), width: x(high.x) - x(low.x), height: y(low.y) - y(high.y))
    }

    // MARK: Rajzolás

    func encode(_ scene: GlassScene, _ moment: RoomMoment, into output: any MTLTexture) -> (any MTLCommandBuffer)? {
        guard let targets = makeTargets(output.width, output.height), let command = pipeline.queue.makeCommandBuffer() else { return nil }
        inFlight.wait()
        let semaphore = inFlight
        command.addCompletedHandler { @Sendable _ in semaphore.signal() }
        index = (index + 1) % slots.count
        for (i, pane) in scene.panes.prefix(2).enumerated() { if let glass = pane.glass { upload(glass, slot: index, pane: i) } }
        let slot = slots[index], meshes = pipeline.meshes(of: scene.room)

        // A darabok csoportosítva, egy pufferben; a nulladik a homlokzaté.
        var instances = [InstanceData()]
        var groups: [(mesh: SolidBuffer, start: Int, count: Int)] = []
        let posed = Dictionary(grouping: scene.room.room.pose(moment), by: \.part)
        for (part, list) in posed.sorted(by: { $0.key < $1.key }) {
            guard meshes.indices.contains(part), let mesh = meshes[part] else { continue }
            let room = list.prefix(Self.capacity - instances.count)
            groups.append((mesh, instances.count, room.count))
            instances += room.map { InstanceData($0, fur: mesh.fur, sway: mesh.sway) }
        }
        var outside: [(mesh: SolidBuffer, start: Int, count: Int)] = []
        for item in Facade.pose(moment, panes: scene.panes, daylight: scene.daylight) where instances.count < Self.capacity {
            guard let mesh = residents[item.part] else { continue }
            outside.append((mesh, instances.count, 1))
            instances.append(InstanceData(item))
        }
        instances.withUnsafeBytes { slot.instances.contents().copyMemory(from: $0.baseAddress!, byteCount: $0.count) }
        let drops = scene.panes.flatMap { $0.glass?.drips ?? [] }.prefix(Self.drops).map { V4(Float($0.position.x), Float($0.position.y), Float($0.size), 0) }
        drops.withUnsafeBytes { if let from = $0.baseAddress { slot.drops.contents().copyMemory(from: from, byteCount: $0.count) } }

        var frame = Self.frame(scene, moment, width: output.width, height: output.height)
        let size = MemoryLayout<Frame>.stride, stride = MemoryLayout<InstanceData>.stride

        func draw(_ encoder: any MTLRenderCommandEncoder, _ mesh: SolidBuffer, _ start: Int, _ count: Int) {
            encoder.setVertexBuffer(mesh.vertices, offset: 0, index: 0)
            encoder.setVertexBuffer(slot.instances, offset: start * stride, index: 1)
            encoder.drawIndexedPrimitives(type: .triangle, indexCount: mesh.count, indexType: .uint32, indexBuffer: mesh.indices, indexBufferOffset: 0,
                                          instanceCount: count)
        }

        for (map, proj, isOn) in [(sunMap, frame.sunProj, true), (lampMap, frame.lampProj, true)] where isOn {
            let pass = MTLRenderPassDescriptor()
            pass.depthAttachment.texture = map
            pass.depthAttachment.loadAction = .clear
            pass.depthAttachment.clearDepth = 1
            pass.depthAttachment.storeAction = .store
            guard let encoder = command.makeRenderCommandEncoder(descriptor: pass) else { continue }
            var proj = proj
            encoder.setRenderPipelineState(pipeline.shadow)
            encoder.setDepthStencilState(pipeline.solid)
            encoder.setVertexBytes(&proj, length: MemoryLayout<simd_float4x4>.stride, index: 2)
            for group in groups { draw(encoder, group.mesh, group.start, group.count) }
            encoder.endEncoding()
        }

        func scenePass(_ color: any MTLTexture, _ depth: any MTLTexture, into image: any MTLTexture, _ solid: (any MTLTexture)?) -> (any MTLRenderCommandEncoder)? {
            let pass = MTLRenderPassDescriptor()
            pass.colorAttachments[0].texture = color
            pass.colorAttachments[0].resolveTexture = image
            pass.colorAttachments[0].loadAction = .clear
            pass.colorAttachments[0].storeAction = .multisampleResolve
            pass.depthAttachment.texture = depth
            pass.depthAttachment.loadAction = .clear
            pass.depthAttachment.clearDepth = 1
            pass.depthAttachment.storeAction = solid == nil ? .dontCare : .multisampleResolve
            pass.depthAttachment.resolveTexture = solid
            let encoder = command.makeRenderCommandEncoder(descriptor: pass)
            encoder?.setVertexBytes(&frame, length: size, index: 2)
            encoder?.setFragmentBytes(&frame, length: size, index: 0)
            encoder?.setDepthStencilState(pipeline.solid)
            return encoder
        }

        // A szobából csak az látszik, ami az ablakok mögött van; a többit kár rajzolni.
        let window = Self.window(scene, frame.bounds, width: output.width, height: output.height)
        if let encoder = scenePass(targets.color, targets.depth, into: targets.plain, targets.solid) {
            encoder.setScissorRect(window)
            encoder.setFragmentTexture(sunMap, index: 0)
            encoder.setFragmentTexture(lampMap, index: 1)
            encoder.setRenderPipelineState(pipeline.body)
            for group in groups { draw(encoder, group.mesh, group.start, group.count) }
            encoder.setRenderPipelineState(pipeline.fur)
            for group in groups where group.mesh.fur > 0 { draw(encoder, group.mesh, group.start, group.count * Self.shells) }
            encoder.endEncoding()
        }
        paint(targets.corner, pipeline.corner, command, &frame, [targets.solid], only: MTLScissorRect(x: window.x / 2, y: window.y / 2, width: window.width / 2, height: window.height / 2))
        paint(targets.room, pipeline.merge, command, &frame, [targets.plain, targets.corner], only: window)
        if let blit = command.makeBlitCommandEncoder() {
            blit.generateMipmaps(for: targets.room)
            blit.endEncoding()
        }

        if let encoder = scenePass(targets.front, targets.frontDepth, into: targets.image, nil) {
            encoder.setFragmentTexture(targets.room, index: 0)
            encoder.setFragmentTexture(slot.grids[0], index: 1)
            encoder.setFragmentTexture(slot.grids[1], index: 2)
            encoder.setRenderPipelineState(pipeline.glass)
            encoder.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4, instanceCount: min(2, scene.panes.count))
            if !drops.isEmpty {
                encoder.setDepthStencilState(pipeline.look)
                encoder.setRenderPipelineState(pipeline.drop)
                encoder.setVertexBuffer(slot.drops, offset: 0, index: 0)
                encoder.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4, instanceCount: drops.count)
                encoder.setDepthStencilState(pipeline.solid)
            }
            encoder.setRenderPipelineState(pipeline.facade)
            encoder.setFragmentTexture(sunMap, index: 0)
            if let mesh = wall(scene, frame.bounds) { draw(encoder, mesh, 0, 1) }
            for group in outside { draw(encoder, group.mesh, group.start, group.count) }
            encoder.endEncoding()
        }
        shrink.encode(commandBuffer: command, sourceTexture: targets.image, destinationTexture: targets.small)
        blur.encode(commandBuffer: command, sourceTexture: targets.small, destinationTexture: targets.soft)
        paint(output, pipeline.final, command, &frame, [targets.image, targets.soft])
        return command
    }

    private func paint(_ texture: any MTLTexture, _ state: any MTLRenderPipelineState, _ command: any MTLCommandBuffer, _ frame: inout Frame,
                       _ sources: [any MTLTexture], only: MTLScissorRect? = nil) {
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = texture
        pass.colorAttachments[0].loadAction = only == nil ? .dontCare : .clear
        pass.colorAttachments[0].storeAction = .store
        guard let encoder = command.makeRenderCommandEncoder(descriptor: pass) else { return }
        encoder.setRenderPipelineState(state)
        if let only { encoder.setScissorRect(only) }
        encoder.setFragmentBytes(&frame, length: MemoryLayout<Frame>.stride, index: 0)
        for (i, source) in sources.enumerated() { encoder.setFragmentTexture(source, index: i) }
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        encoder.endEncoding()
    }

    /// Képernyőn kívüli kép, a GPU-idővel együtt.
    static func image(_ scene: GlassScene, _ moment: RoomMoment, width: Int, height: Int) -> (image: CGImage, gpu: Double)? {
        guard let pipeline = GlassPipeline.shared, let renderer = GlassRenderer(pipeline: pipeline) else { return nil }
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: GlassPipeline.output, width: width, height: height, mipmapped: false)
        d.usage = .renderTarget
        d.storageMode = .shared
        guard let texture = pipeline.device.makeTexture(descriptor: d), let command = renderer.encode(scene, moment, into: texture) else { return nil }
        command.commit()
        command.waitUntilCompleted()
        guard command.status == .completed, let image = SolidCamera.image(of: texture) else { return nil }
        return (image, command.gpuEndTime - command.gpuStartTime)
    }
}
