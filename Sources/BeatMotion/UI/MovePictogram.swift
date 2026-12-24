import BeatCore
import SwiftUI

/// Pálcikafigura, hogy olvasás nélkül is érthető legyen a mozdulat. Tükörkép: a bal kéz bal oldalon van.
struct MovePictogram: View {
    var move: Move
    var color: Color

    var body: some View {
        Canvas { context, size in
            let unit = min(size.width, size.height) / 100
            let origin = CGPoint(x: (size.width - 100 * unit) / 2, y: (size.height - 100 * unit) / 2)
            func p(_ point: (Double, Double)) -> CGPoint {
                CGPoint(x: origin.x + point.0 * unit, y: origin.y + point.1 * unit)
            }
            let figure = Figure(move)
            var path = Path()
            for line in figure.lines {
                path.move(to: p(line[0]))
                for point in line.dropFirst() { path.addLine(to: p(point)) }
            }
            context.stroke(path, with: .color(color),
                           style: StrokeStyle(lineWidth: 8 * unit, lineCap: .round, lineJoin: .round))
            let head = p(figure.head)
            context.fill(Path(ellipseIn: CGRect(x: head.x - 9 * unit, y: head.y - 9 * unit,
                                                width: 18 * unit, height: 18 * unit)), with: .color(color))
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityLabel(move.title)
    }

    private struct Figure {
        var head: (Double, Double) = (50, 20)
        var lines: [[(Double, Double)]]

        init(_ move: Move) {
            var neck = (50.0, 33.0), hip = (50.0, 60.0)
            var left = [(34.0, 45.0), (30.0, 60.0)], right = [(66.0, 45.0), (70.0, 60.0)]
            var legLeft = [(42.0, 77.0), (40.0, 94.0)], legRight = [(58.0, 77.0), (60.0, 94.0)]
            var extra: [[(Double, Double)]] = []
            let upLeft = [(30.0, 28.0), (26.0, 8.0)], upRight = [(70.0, 28.0), (74.0, 8.0)]
            switch move {
            case .leftHandUp: left = upLeft
            case .rightHandUp: right = upRight
            case .bothHandsUp: left = upLeft; right = upRight
            case .wideStance:
                left = [(30, 36), (12, 36)]; right = [(70, 36), (88, 36)]
                legLeft = [(32, 76), (18, 94)]; legRight = [(68, 76), (82, 94)]
            case .squat:
                head = (50, 34); neck = (50, 47); hip = (50, 70)
                left = [(34, 56), (20, 52)]; right = [(66, 56), (80, 52)]
                legLeft = [(27, 70), (34, 94)]; legRight = [(73, 70), (66, 94)]
            case .leanLeft:
                head = (26, 26); neck = (32, 37); left = [(16, 48), (12, 64)]; right = [(52, 38), (62, 52)]
            case .leanRight:
                head = (74, 26); neck = (68, 37); right = [(84, 48), (88, 64)]; left = [(48, 38), (38, 52)]
            case .clap:
                left = [(28, 50), (48, 45)]; right = [(72, 50), (52, 45)]
            case .clapUp:
                left = [(28, 26), (47, 5)]; right = [(72, 26), (53, 5)]
            case .punchLeft:
                left = [(30, 34), (8, 34)]; right = [(68, 48), (58, 38)]
            case .punchRight:
                right = [(70, 34), (92, 34)]; left = [(32, 48), (42, 38)]
            case .stompLeft, .stompRight, .kneeLeft, .kneeRight:
                // felemelt láb, alatta a kocka
                let side = move == .stompLeft || move == .kneeLeft ? -1.0 : 1.0
                func at(_ x: Double, _ y: Double) -> (Double, Double) { (50 + side * x, y) }
                let raised = [at(24, 60), at(22, 78)]
                if side < 0 { legLeft = raised } else { legRight = raised }
                if move == .kneeLeft { right = upRight } else if move == .kneeRight { left = upLeft }
                else { extra = [[at(10, 95), at(38, 95)]]; if side < 0 { legRight = [(56, 77), (57, 94)] } else { legLeft = [(44, 77), (43, 94)] } }
            case .kickLeft:
                legLeft = [(32, 68), (12, 74)]; left = [(36, 44), (24, 50)]
            case .kickRight:
                legRight = [(68, 68), (88, 74)]; right = [(64, 44), (76, 50)]
            case .hop:
                head = (50, 12); neck = (50, 24); hip = (50, 48)
                left = [(34, 32), (22, 42)]; right = [(66, 32), (78, 42)]
                legLeft = [(41, 62), (38, 77)]; legRight = [(59, 62), (62, 77)]
                extra = [[(18, 95), (43, 95)], [(57, 95), (82, 95)]]
            case .armsOut:
                left = [(30, 34), (8, 34)]; right = [(70, 34), (92, 34)]
            case .fistsLeft:
                left = [(28, 38), (10, 26)]; right = [(46, 46), (24, 42)]
            case .fistsRight:
                right = [(72, 38), (90, 26)]; left = [(54, 46), (76, 42)]
            case .star:
                left = upLeft; right = upRight
                legLeft = [(32, 76), (18, 94)]; legRight = [(68, 76), (82, 94)]
            case .widePunchLeft, .widePunchRight:
                legLeft = [(32, 76), (18, 94)]; legRight = [(68, 76), (82, 94)]
                if move == .widePunchLeft { left = [(30, 34), (8, 34)]; right = [(68, 48), (58, 38)] }
                else { right = [(70, 34), (92, 34)]; left = [(32, 48), (42, 38)] }
            case .squatUp:
                head = (50, 34); neck = (50, 47); hip = (50, 70)
                left = [(30, 36), (26, 14)]; right = [(70, 36), (74, 14)]
                legLeft = [(27, 70), (34, 94)]; legRight = [(73, 70), (66, 94)]
            case .jumpUp:
                head = (50, 22); neck = (50, 32); hip = (50, 54)
                left = [(33, 22), (28, 4)]; right = [(67, 22), (72, 4)]
                legLeft = [(34, 64), (40, 78)]; legRight = [(66, 64), (60, 78)]
                extra = [[(32, 95), (68, 95)]]
            case .stepLeft, .stepRight:
                // Oldalra kilépő láb és egy nagy nyíl a lépés irányába.
                let side = move == .stepLeft ? -1.0 : 1.0
                func at(_ x: Double, _ y: Double) -> (Double, Double) { (50 + side * x, y) }
                head = at(-8, 20); neck = at(-10, 33); hip = at(-10, 58)
                let front = [at(4, 46), at(2, 60)], back = [at(-26, 45), at(-32, 58)]
                let lead = [at(8, 74), at(20, 94)], trail = [at(-15, 76), at(-18, 94)]
                left = side < 0 ? front : back; right = side < 0 ? back : front
                legLeft = side < 0 ? lead : trail; legRight = side < 0 ? trail : lead
                extra = [[at(20, 38), at(46, 38)], [at(35, 27), at(46, 38), at(35, 49)]]
            case .jump:
                head = (50, 14); neck = (50, 26); hip = (50, 50)
                left = [(32, 26), (24, 10)]; right = [(68, 26), (76, 10)]
                legLeft = [(34, 62), (40, 76)]; legRight = [(66, 62), (60, 76)]
            }
            lines = [[neck, hip], [neck] + left, [neck] + right, [hip] + legLeft, [hip] + legRight] + extra
        }
    }
}
