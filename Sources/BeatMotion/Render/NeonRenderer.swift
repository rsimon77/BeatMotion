import BeatCore
import MetalKit
import os

private struct Uniforms {
    var res, cam, misc, lane, color0, color1: SIMD4<Float>
    var skyTop, skyLow, glow, sunTop, sunBottom, grid, silhouette: SIMD4<Float>
    var style, sound, extra, season: SIMD4<Float>
}

/// Egyszer fordított, közös Metal-erőforrások. `nil`, ha a gépen nem megy a Metal.
struct NeonPipeline {
    let device: any MTLDevice
    let queue: any MTLCommandQueue
    let background: any MTLRenderPipelineState
    let capsules: any MTLRenderPipelineState
    let walls: any MTLRenderPipelineState
    let holds: any MTLRenderPipelineState
    let sprites: any MTLRenderPipelineState
    /// A szembe jövő alakzatok képei.
    let atlas: any MTLTexture

    static let pixelFormat = MTLPixelFormat.bgra8Unorm

    @MainActor static let shared = NeonPipeline()

    private init?() {
        guard let device = MTLCreateSystemDefaultDevice(), let queue = device.makeCommandQueue() else { return nil }
        do {
            let library = try device.makeLibrary(source: neonShaderSource, options: nil)
            func state(_ vertex: String, _ fragment: String, blend: Bool) throws -> any MTLRenderPipelineState {
                let d = MTLRenderPipelineDescriptor()
                d.vertexFunction = library.makeFunction(name: vertex)
                d.fragmentFunction = library.makeFunction(name: fragment)
                let color = d.colorAttachments[0]!
                color.pixelFormat = Self.pixelFormat
                if blend {
                    color.isBlendingEnabled = true
                    color.sourceRGBBlendFactor = .one
                    color.destinationRGBBlendFactor = .oneMinusSourceAlpha
                    color.sourceAlphaBlendFactor = .one
                    color.destinationAlphaBlendFactor = .oneMinusSourceAlpha
                }
                return try device.makeRenderPipelineState(descriptor: d)
            }
            background = try state("backVertex", "backFragment", blend: false)
            capsules = try state("capsuleVertex", "capsuleFragment", blend: true)
            walls = try state("wallVertex", "wallFragment", blend: true)
            sprites = try state("spriteVertex", "spriteFragment", blend: true)
            holds = try state("holdVertex", "holdFragment", blend: true)
        } catch {
            NSLog("BeatMotion: a Metal árnyalók nem fordultak le: \(error)")
            return nil
        }
        guard let atlas = SpriteAtlas.texture(device: device, queue: queue) else {
            NSLog("BeatMotion: az alakzatok képe nem készült el")
            return nil
        }
        self.atlas = atlas
        self.device = device
        self.queue = queue
    }
}

/// Egy nézet (vagy pillanatkép) rajzolója, három körbeforgó példánypufferrel.
@MainActor
final class NeonRenderer {
    static let capacity = 8192
    private let pipeline: NeonPipeline
    private let buffers: [any MTLBuffer]
    private let inFlight = DispatchSemaphore(value: 3)
    private var index = 0
    private var composer = NeonComposer()
    private var world = World(seed: 1, sound: .neutral)
    private var worldSeed: UInt64?
    private var worldLook: SongLook?
    private var picker = WorldPicker()
    /// Az utoljára elkészült képkocka GPU-ideje (mp).
    let gpuTime = OSAllocatedUnfairLock(initialState: 0.0)

    init?(pipeline: NeonPipeline) {
        let length = Self.capacity * MemoryLayout<NeonCapsule>.stride
        let buffers = (0..<3).compactMap { _ in pipeline.device.makeBuffer(length: length, options: .storageModeShared) }
        guard buffers.count == 3 else { return nil }
        self.pipeline = pipeline
        self.buffers = buffers
    }

    /// Parancspuffert ad vissza a rajzolással; a hívó mutatja meg és küldi el.
    func encode(_ scene: SceneState, into pass: MTLRenderPassDescriptor, width: Int, height: Int,
                delta: Double) -> (any MTLCommandBuffer)? {
        inFlight.wait()
        guard let command = pipeline.queue.makeCommandBuffer(),
              let encoder = command.makeRenderCommandEncoder(descriptor: pass) else {
            inFlight.signal()
            return nil
        }
        let leg = scene.isTouring ? WorldTour.leg(atBeat: scene.beat, levels: scene.levelBeats) : (index: 0, veil: 0)
        let seed = scene.seed &+ UInt64(leg.index) &* 7_919
        if seed != worldSeed || scene.sound != world.sound || scene.isWinter != world.isWinter || scene.look != worldLook
            || (scene.place.map { $0 != world.place } ?? false) {
            worldSeed = seed
            worldLook = scene.look
            world = picker.world(for: scene, leg: leg.index)
        }
        index = (index + 1) % buffers.count
        let buffer = buffers[index]
        let veil = max(leg.veil, scene.intro)
        let list = composer.compose(scene, world: world, delta: delta, veil: veil)
        let count = min(list.count, Self.capacity)
        // túlcsordulásnál a lista eleje (a díszlet) marad ki, a kapuk és a játékosok nem
        list.withUnsafeBytes { bytes in
            guard let base = bytes.baseAddress, count > 0 else { return }
            let stride = MemoryLayout<NeonCapsule>.stride
            buffer.contents().copyMemory(from: base + (list.count - count) * stride, byteCount: count * stride)
        }

        var uniforms = Self.uniforms(scene, world: world, width: width, height: height, veil: veil)
        let size = MemoryLayout<Uniforms>.stride
        encoder.setRenderPipelineState(pipeline.background)
        encoder.setFragmentBytes(&uniforms, length: size, index: 0)
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        // a falak és alakzatok a mögöttük lévő szakaszok után, az előttük lévők előtt következnek
        let skipped = list.count - count
        var drawn = 0
        func drawCapsules(upTo end: Int) {
            let end = min(count, max(0, end))
            guard end > drawn else { return }
            encoder.setRenderPipelineState(pipeline.capsules)
            encoder.setVertexBytes(&uniforms, length: size, index: 0)
            encoder.setVertexBuffer(buffer, offset: 0, index: 1)
            encoder.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4,
                                   instanceCount: end - drawn, baseInstance: drawn)
            drawn = end
        }
        for layer in composer.layers {
            drawCapsules(upTo: layer.after - skipped)
            encoder.setVertexBytes(&uniforms, length: size, index: 0)
            encoder.setFragmentBytes(&uniforms, length: size, index: 0)
            switch layer.content {
            case .wall(let data):
                let length = data.count * MemoryLayout<SIMD4<Float>>.stride
                encoder.setRenderPipelineState(pipeline.walls)
                encoder.setVertexBytes(data, length: length, index: 1)
                encoder.setFragmentBytes(data, length: length, index: 1)
                encoder.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4)
            case .quads(let quads):
                // 4 KB fölött a setVertexBytes nem használható, ezért adagokban
                encoder.setRenderPipelineState(pipeline.holds)
                for start in stride(from: 0, to: quads.count, by: 32) {
                    let part = Array(quads[start..<min(start + 32, quads.count)])
                    encoder.setVertexBytes(part, length: part.count * MemoryLayout<HoldQuad>.stride, index: 1)
                    encoder.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4, instanceCount: part.count)
                }
            case .sprites(let sprites):
                encoder.setRenderPipelineState(pipeline.sprites)
                encoder.setVertexBytes(sprites, length: sprites.count * MemoryLayout<NeonSprite>.stride, index: 1)
                encoder.setFragmentTexture(pipeline.atlas, index: 0)
                encoder.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4, instanceCount: sprites.count)
            }
        }
        drawCapsules(upTo: count)
        encoder.endEncoding()

        let semaphore = inFlight, time = gpuTime
        command.addCompletedHandler { @Sendable done in
            let seconds = done.gpuEndTime - done.gpuStartTime
            time.withLock { $0 = seconds }
            semaphore.signal()
        }
        return command
    }

    private static func uniforms(_ scene: SceneState, world: World, width: Int, height: Int, veil: Double) -> Uniforms {
        let aspect = Float(width) / Float(max(1, height))
        // keskeny ablakban szűkül a látószög, hogy mindkét sáv beleférjen
        let fx = min(2.1 / aspect, 1.65), fy = fx * aspect
        let players = min(2, scene.players.count)
        let centres = Highway.laneCentres(players)
        let colors = scene.players.prefix(2).map { SIMD4(NeonPalette.player($0.id), 1) }
        let sound = world.sound, palette = world.palette
        let phase = scene.beat - scene.beat.rounded(.down)
        // lágy pulzus, villanás nélkül; ütős zenénél hegyesebb, de folytonos
        let loudness = scene.loudness ?? 0.7
        let pulse = pow(0.5 + 0.5 * cos(phase * 2 * .pi), 1 + 3 * sound.punch) * (0.3 + 0.7 * loudness)
        let swell = 0.5 + 0.5 * cos(scene.beat / 4 * 2 * .pi)
        // 24 méterenként ismétlődik; minden negyedik keresztvonal erősebb
        let bar = 4 * Road.spacing
        let travelled = scene.road.travel(at: scene.songTime) - Double(Highway.hitZ)
        let scroll = travelled - (travelled / bar).rounded(.down) * bar
        func v(_ c: SIMD3<Float>) -> SIMD4<Float> { SIMD4(c, 1) }
        return Uniforms(
            res: [Float(width), Float(height), fx, fy],
            cam: [Highway.horizon, Highway.cameraHeight, Highway.hitZ, Float(scroll)],
            misc: [Float(scene.songTime.truncatingRemainder(dividingBy: 600)), Float(pulse), Float(players), Float(swell)],
            lane: [centres[0], centres.count > 1 ? centres[1] : 0, Highway.laneHalfWidth(players),
                   world.bend(songTime: scene.songTime)],
            color0: colors.first ?? [1, 1, 1, 1],
            color1: colors.count > 1 ? colors[1] : [1, 1, 1, 1],
            skyTop: v(palette.skyTop), skyLow: v(palette.skyLow), glow: v(palette.glow),
            sunTop: v(palette.sunTop), sunBottom: v(palette.sunBottom), grid: v(palette.grid),
            silhouette: v(palette.silhouette),
            style: [Float(world.celestial.rawValue), Float(world.horizon.rawValue),
                    Float(world.road.rawValue), Float(world.skyExtra.rawValue)],
            sound: [Float(sound.energy), Float(sound.bass), Float(sound.brightness), Float(sound.punch)],
            extra: [world.variation, world.sunOffset, Float(veil), Float(loudness)],
            season: [world.isWinter ? 1 : 0, Float(world.place.rawValue), scene.section == .intense ? 1 : scene.section == .calm ? -1 : 0, 0])
    }
}
