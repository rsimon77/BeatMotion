import BeatCore
import MotionKit
import SwiftUI

/// Egy kirajzolandó sziluett, sima értékekből.
struct SilhouetteFigure {
    /// Felismerve neon körvonal, különben halvány, szaggatott helykitöltő.
    var isGhost = false
    var outline: Outline
    /// Egy szín, összeérő játékosoknál kettő.
    var colors: [Color]
    /// Hurkonként és pontonként a megosztás; ha üres, minden pont az első színé.
    var shares: [[SilhouetteMatcher.Share]] = []
    var opacity = 1.0
    /// 0…1, felvillanás sikeres mozdulatnál.
    var flash = 0.0
}

/// A panel alján a játékos neve.
struct SilhouetteTag {
    var name: String
    var color: Color
    var isVisible: Bool
    /// Helykitöltőnél a felirat vízszintes helye (képmagasság-egységben).
    var ghostX: Double?
}

/// A sziluett-panel rajza: sötét háttér, neonrács, körvonalak. Kamerakép sosem kerül ide.
struct SilhouetteDrawing: View {
    var figures: [SilhouetteFigure]
    var tags: [SilhouetteTag]
    var aspect = 16.0 / 9.0

    var body: some View {
        Canvas { context, size in
            // 320×240-re tervezve, onnan arányosan skálázódik.
            let s = min(size.width / 320, size.height / 240)
            let frame = Path(roundedRect: CGRect(origin: .zero, size: size).insetBy(dx: s, dy: s),
                             cornerRadius: 18 * s)
            backdrop(context, size: size, s: s, frame: frame)

            var inner = context
            inner.clip(to: frame)
            let top = 8 * s, band = 30 * s, height = size.height - top - band
            func view(_ p: SIMD2<Double>) -> CGPoint {
                CGPoint(x: size.width / 2 + (p.x - aspect / 2) * height, y: top + (1 - p.y) * height)
            }
            for figure in figures where figure.opacity > 0.01 {
                figure.isGhost ? ghost(inner, figure, s: s, view: view) : neon(inner, figure, s: s, view: view)
            }
            captions(inner, size: size, s: s, view: view)
        }
    }

    private func backdrop(_ context: GraphicsContext, size: CGSize, s: CGFloat, frame: Path) {
        context.fill(frame, with: .linearGradient(
            Gradient(colors: [Theme.night.opacity(0.80), Theme.dusk.opacity(0.66)]),
            startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))

        // Retro perspektivikus padlórács.
        var grid = context
        grid.clip(to: frame)
        let horizon = size.height * 0.66, depth = size.height - horizon
        var lines = Path()
        for i in -8...8 {
            lines.move(to: CGPoint(x: size.width / 2 + CGFloat(i) * 14 * s, y: horizon))
            lines.addLine(to: CGPoint(x: size.width / 2 + CGFloat(i) * 62 * s, y: size.height))
        }
        for i in 0...5 {
            let y = horizon + depth * pow(CGFloat(i) / 5, 1.7)
            lines.move(to: CGPoint(x: 0, y: y))
            lines.addLine(to: CGPoint(x: size.width, y: y))
        }
        grid.stroke(lines, with: .linearGradient(
            Gradient(colors: [Theme.sun.opacity(0), Theme.sun.opacity(0.26)]),
            startPoint: CGPoint(x: 0, y: horizon), endPoint: CGPoint(x: 0, y: size.height)), lineWidth: s)

        context.stroke(frame, with: .linearGradient(
            Gradient(colors: [Theme.violet.opacity(0.55), Theme.sun.opacity(0.25), Theme.turquoise.opacity(0.55)]),
            startPoint: .zero, endPoint: CGPoint(x: size.width, y: size.height)), lineWidth: 1.5 * s)
    }

    private func path(_ loops: [[SIMD2<Double>]], view: (SIMD2<Double>) -> CGPoint) -> Path {
        var path = Path()
        for loop in loops where loop.count > 2 {
            path.addLines(loop.map(view))
            path.closeSubpath()
        }
        return path
    }

    private func ghost(_ context: GraphicsContext, _ figure: SilhouetteFigure, s: CGFloat,
                       view: (SIMD2<Double>) -> CGPoint) {
        var context = context
        context.opacity = figure.opacity
        let shape = path(figure.outline.loops, view: view)
        let color = figure.colors[0]
        context.fill(shape, with: .color(color.opacity(0.07)), style: FillStyle(eoFill: true))
        context.stroke(shape, with: .color(color.opacity(0.55)),
                       style: StrokeStyle(lineWidth: 1.6 * s, lineCap: .round, lineJoin: .round, dash: [5 * s, 5 * s]))
    }

    private func neon(_ context: GraphicsContext, _ figure: SilhouetteFigure, s: CGFloat,
                      view: (SIMD2<Double>) -> CGPoint) {
        var context = context
        context.opacity = figure.opacity
        let flash = figure.flash
        let shape = path(figure.outline.loops, view: view)
        let bounds = shape.boundingRect
        let first = figure.colors[0], last = figure.colors.last ?? first

        // Halvány belső fény: egy játékosnál fentről le, kettőnél balról jobbra.
        let fill: GraphicsContext.Shading = figure.colors.count > 1
            ? .linearGradient(Gradient(colors: [first.opacity(0.18 + 0.2 * flash), last.opacity(0.18 + 0.2 * flash)]),
                              startPoint: CGPoint(x: bounds.minX + bounds.width * 0.3, y: 0),
                              endPoint: CGPoint(x: bounds.maxX - bounds.width * 0.3, y: 0))
            : .linearGradient(Gradient(colors: [first.opacity(0.24 + 0.25 * flash), first.opacity(0.07 + 0.2 * flash)]),
                              startPoint: CGPoint(x: 0, y: bounds.minY), endPoint: CGPoint(x: 0, y: bounds.maxY))
        // Az idegenhez tartozó rész kitöltése is kimarad.
        let visible = figure.shares.isEmpty ? shape : path(zip(figure.outline.loops, figure.shares).map { loop, shares in
            zip(loop, shares).filter { $0.1.visibility >= 0.5 }.map(\.0)
        }, view: view)
        context.fill(visible, with: fill, style: FillStyle(eoFill: true))

        // Az élek színárnyalat szerint csoportosítva: így futhat át egyik színből a másikba.
        let steps = 8
        var strokes = [Path](repeating: Path(), count: steps + 1)
        for (l, loop) in figure.outline.loops.enumerated() where loop.count > 2 {
            let shares = l < figure.shares.count && figure.shares[l].count == loop.count ? figure.shares[l] : nil
            var open: Int?
            for i in loop.indices {
                let a = i, b = (i + 1) % loop.count
                if let shares, shares[a].visibility + shares[b].visibility < 1 { open = nil; continue }
                let mix = shares.map { ($0[a].mix + $0[b].mix) / 2 } ?? 0
                let step = Int((mix * Double(steps)).rounded())
                if open != step { strokes[step].move(to: view(loop[a])); open = step }
                strokes[step].addLine(to: view(loop[b]))
            }
        }

        // A fény összeadódik, a mag viszont nem: átfedésnél nem ég ki fehérre.
        func stroke(_ width: CGFloat, blur: CGFloat, whiten: Double, opacity: Double) {
            var layer = context
            if blur > 4 { layer.blendMode = .plusLighter }
            layer.opacity = figure.opacity * opacity
            if blur > 0 { layer.addFilter(.blur(radius: blur * s)) }
            layer.drawLayer { inside in
                for (step, edges) in strokes.enumerated() where !edges.isEmpty {
                    let color = first.mix(with: last, by: Double(step) / Double(steps)).mix(with: .white, by: whiten)
                    inside.stroke(edges, with: .color(color),
                                  style: StrokeStyle(lineWidth: width * s, lineCap: .round, lineJoin: .round))
                }
            }
        }
        stroke(9 + 9 * flash, blur: 8 + 4 * flash, whiten: 0, opacity: 0.75 + 0.25 * flash)
        stroke(5 + 2 * flash, blur: 2.5, whiten: 0, opacity: 0.85)
        stroke(2.4 + flash, blur: 0, whiten: 0.25 + 0.35 * flash, opacity: 1)
        stroke(0.8 + flash, blur: 0, whiten: 0.9, opacity: 0.7 + 0.3 * flash)
    }

    private func captions(_ context: GraphicsContext, size: CGSize, s: CGFloat,
                          view: (SIMD2<Double>) -> CGPoint) {
        for (i, tag) in tags.enumerated() {
            let x = size.width * (CGFloat(i) + 0.5) / CGFloat(tags.count), y = size.height - 16 * s
            let name = context.resolve(Text(tag.name).font(Theme.body(14 * s, .heavy))
                .foregroundStyle(tag.color.opacity(tag.isVisible ? 1 : 0.6)))
            let width = name.measure(in: size).width
            let dot = CGRect(x: x - width / 2 - 8 * s, y: y - 3.5 * s, width: 7 * s, height: 7 * s)
            if tag.isVisible {
                context.fill(Path(ellipseIn: dot), with: .color(tag.color))
            } else {
                context.stroke(Path(ellipseIn: dot), with: .color(tag.color.opacity(0.6)), lineWidth: 1.2 * s)
            }
            context.draw(name, at: CGPoint(x: x + 5 * s, y: y))

            guard let ghostX = tag.ghostX, !tag.isVisible else { continue }
            let hint = context.resolve(Text("Állj be a képbe").font(Theme.body(14 * s, .bold))
                .foregroundStyle(Theme.text))
            let measured = hint.measure(in: size)
            let width2 = measured.width + 16 * s
            let at = CGPoint(x: min(max(view([ghostX, 0.5]).x, width2 / 2 + 6 * s), size.width - width2 / 2 - 6 * s),
                             y: view([ghostX, 0.43]).y)
            let pill = Path(roundedRect: CGRect(x: at.x - width2 / 2, y: at.y - 12 * s, width: width2, height: 24 * s),
                            cornerRadius: 12 * s)
            context.fill(pill, with: .color(Theme.night.opacity(0.88)))
            context.stroke(pill, with: .color(tag.color.opacity(0.7)), lineWidth: 1.2 * s)
            context.draw(hint, at: at)
        }
    }
}
