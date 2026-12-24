import BeatCore
import CoreVideo
import Vision

/// Egy képkocka embereinek körvonalai; csak memóriában él.
package struct SilhouetteFrame: Sendable {
    package var time: Double
    /// A kép szélessége képmagasságban mérve.
    package var aspect: Double
    package var outlines: [Outline]

    package init(time: Double, aspect: Double, outlines: [Outline]) {
        self.time = time
        self.aspect = aspect
        self.outlines = outlines
    }
}

/// Személyenkénti maszkból (legfeljebb 4 ember) tükrözött, simított körvonalak.
enum PersonOutliner {
    static func outlines(in image: CVPixelBuffer) -> [Outline] {
        let request = VNGeneratePersonInstanceMaskRequest()
        let handler = VNImageRequestHandler(cvPixelBuffer: image)
        guard (try? handler.perform([request])) != nil, let found = request.results?.first else { return [] }
        let aspect = Double(CVPixelBufferGetWidth(image)) / Double(CVPixelBufferGetHeight(image))
        return found.allInstances.compactMap { instance in
            // A kis felbontású, lágy maszk elég, és szinte ingyen van.
            guard let mask = try? found.generateMask(forInstances: [instance]) else { return nil }
            return outline(of: mask, aspect: aspect)
        }
    }

    private static func outline(of mask: CVPixelBuffer, aspect: Double) -> Outline? {
        guard CVPixelBufferGetPixelFormatType(mask) == kCVPixelFormatType_OneComponent32Float,
              CVPixelBufferLockBaseAddress(mask, .readOnly) == kCVReturnSuccess else { return nil }
        defer { CVPixelBufferUnlockBaseAddress(mask, .readOnly) }
        guard let base = CVPixelBufferGetBaseAddress(mask) else { return nil }
        let row = CVPixelBufferGetBytesPerRow(mask)
        let width = CVPixelBufferGetWidth(mask), height = CVPixelBufferGetHeight(mask)
        var grid: [Float] = []
        grid.reserveCapacity(width * height)
        for y in 0..<height {
            let line = base.advanced(by: y * row).assumingMemoryBound(to: Float.self)
            grid.append(contentsOf: UnsafeBufferPointer(start: line, count: width))
        }
        // Alacsony küszöb: 0,5-nél a világos ruha és a haj kilyukad.
        let loops = Contour.trace(grid, width: width, height: height, level: 0.25).map { loop in
            // Tükrözés és y felfelé, mint a testhelyzeteknél.
            loop.map { SIMD2((1 - $0.x / Double(width)) * aspect, 1 - $0.y / Double(height)) }
        }
        .map { (loop: $0, area: abs(Contour.area($0))) }
        .sorted { $0.area > $1.area }
        // Az apró zajfoltok és lyukak kiesnek; a leszakadt darab csak akkor marad, ha számottevő.
        guard let largest = loops.first, largest.area > 0.004 else { return nil }
        let body = Outline(loops: [largest.loop])
        return Outline(loops: loops.filter {
            $0.area > max(0.0008, largest.area * (body.contains($0.loop[0]) ? 0.03 : 0.1))
        }.map {
            Contour.smooth(Contour.simplify($0.loop, tolerance: 0.0022), passes: 2)
        })
    }
}
