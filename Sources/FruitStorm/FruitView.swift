import BeatCore
import FruitCore
import MotionKit
import SwiftUI

package struct FruitView: View {
    let model: FruitModel
    let leave: () -> Void

    /// - Parameter leave: vissza a játékválasztóhoz.
    package init(model: FruitModel, leave: @escaping () -> Void) {
        self.model = model
        self.leave = leave
    }

    package var body: some View {
        FruitLayout(model: model, phase: model.phase, cameraStatus: model.camera.status, needsStepBack: model.needsStepBack,
                    isAway: model.isAway, scene: { model.scene() }, leave: leave)
            .preferredColorScheme(.dark)
            .keepsDisplayAwake()
            .onAppear { model.enter() }
    }
}

/// 1920×1080-ra tervezett tartalom, kisebb ablakban arányosan kicsinyítve.
private struct Fitted<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        GeometryReader { geometry in
            let scale = min(geometry.size.width / 1920, geometry.size.height / 1080)
            content
                .frame(width: geometry.size.width / scale, height: geometry.size.height / scale)
                .scaleEffect(scale)
                .frame(width: geometry.size.width, height: geometry.size.height)
        }
    }
}

struct FruitLayout: View {
    static let colors = [Theme.violet, Theme.turquoise]
    private static let ink = Color(red: 0.07, green: 0.03, blue: 0.14)

    let model: FruitModel
    let phase: FruitModel.Phase
    var cameraStatus = CameraController.Status.running
    var needsStepBack = false
    var isAway = false
    let scene: @MainActor () -> FruitScene
    var leave: () -> Void = {}

    @Environment(\.isSnapshot) private var isSnapshot

    private var isPlaying: Bool { if case .playing = phase { true } else { false } }
    private var isTrying: Bool { if case .trial = phase { true } else { false } }
    /// Mozog-e a színpad a kamera képeivel.
    private var isLive: Bool { isPlaying || isTrying }
    private var isCameraNeeded: Bool {
        if case .standing = phase { true } else { isLive }
    }

    var body: some View {
        ZStack {
            stage
            if isCameraNeeded, cameraStatus == .denied || cameraStatus == .missing {
                NoCameraCard(status: cameraStatus, back: model.backToStart)
            } else {
                switch phase {
                case .start: Fitted { startScreen }
                case .standing(let progress):
                    Fitted {
                        StandingCard(camera: model.camera, outlines: model.outlines, progress: progress, needsStepBack: needsStepBack,
                                     colors: Self.colors, border: Theme.gold.opacity(0.6), name: model.name, back: model.backToStart)
                    }
                case .playing(let game): Fitted { playing(game) }
                case .result(let game): Fitted { result(game) }
                case .trial(let trial): Fitted { trying(trial) }
                case .trialDone(let result):
                    Fitted { TrialCard(result: result, again: { model.start(isTrial: true) }, back: model.backToStart) }
                }
            }
        }
        .foregroundStyle(Theme.text)
        .tint(Theme.gold)
    }

    @ViewBuilder private var stage: some View {
        if isLive, !isSnapshot {
            // A gyümölcsök a kameraképkockák között is haladnak.
            TimelineView(.animation) { _ in FruitStage(scene: scene(), players: model.seats) }.ignoresSafeArea()
        } else {
            FruitStage(scene: isLive ? scene() : FruitScene(place: model.place), players: model.seats, isSnapshot: isSnapshot)
            // A menük mögött sötétebb, hogy a szöveg kiváljon.
            if !isLive { Self.ink.opacity(0.3).ignoresSafeArea() }
        }
    }

    static func title(stars: Int, isFlawless: Bool) -> String {
        stars >= 3 ? isFlawless ? "Hibátlan vihar!" : "Fergeteges vihar!" : stars == 2 ? "Nagyszerű szüret!" : "Jó kezdés!"
    }

    // MARK: Kezdőképernyő

    @ViewBuilder private var startScreen: some View {
        if let error = model.deletionError {
            MessageCard(title: "Hiba történt", message: error) {
                Button("Rendben") { model.deletionError = nil }.buttonStyle(.primary).keyboardShortcut(.defaultAction)
            }
        } else if model.isAskingDeletion {
            MessageCard(title: "Törlöd a profilokat?",
                        message: "A játék elfelejti, amit a játékosokról tanult. Ezt nem lehet visszavonni.") {
                Button("Mégse") { model.isAskingDeletion = false }.buttonStyle(.primary).keyboardShortcut(.cancelAction)
                Button("Igen, törlöm", action: model.deleteProfiles).buttonStyle(.big)
            }
        } else {
            menu
        }
    }

    private var menu: some View {
        VStack(spacing: 16) {
            Text("Gyümölcsvihar").font(Theme.display(92)).foregroundStyle(.white).neon(Theme.sun, radius: 16)
                .accessibilityAddTraits(.isHeader)
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 40) {
                    rule("hand.raised.fill", "Kézzel szeld át a gyümölcsöt!")
                    rule("shoe.fill", "A dinnyét és a kókuszt rúgd el!")
                    rule("nosign", "A kaktuszhoz ne érj!")
                }
                choice("Játékosok") {
                    ForEach(1...2, id: \.self) { count in
                        option(count == 1 ? "Egy játékos" : "Két játékos", isOn: model.playerCount == count) { model.playerCount = count }
                    }
                }
                if model.playerCount == 1, model.names.count == 2 {
                    choice("Ki játszik?") {
                        ForEach(model.names, id: \.self) { name in
                            option(name, isOn: model.soloName == name) { model.pickedName = name }
                        }
                    }
                }
                choice("Fokozat") {
                    ForEach(FruitDifficulty.allCases, id: \.self) { level in
                        option(level.title, isOn: model.difficulty == level) { model.difficulty = level }
                    }
                }
                choice("Helyszín") {
                    ForEach(FruitPlace.allCases, id: \.self) { place in placeCard(.fixed(place), place.title) }
                    placeCard(.surprise, "Meglepetés")
                }
                HStack(spacing: 14) {
                    Text("Egyéni igazítás").font(Theme.body(28, .bold)).lineLimit(1).fixedSize().frame(width: 250, alignment: .leading)
                    option("Be", isOn: model.adapts) { model.adapts = true }.frame(width: 130)
                    option("Ki", isOn: !model.adapts) { model.adapts = false }.frame(width: 130)
                    Text("A játék megjegyzi, ki meddig ér el.").font(Theme.body(24)).foregroundStyle(Theme.soft)
                    Spacer()
                    Button("Profilok törlése") { model.isAskingDeletion = true }.buttonStyle(BigButtonStyle(size: 30))
                }
            }
            .panel(padding: 30, border: Theme.gold.opacity(0.5))
            .frame(width: 1720)
            Button("Indulás!") { model.start() }
                .buttonStyle(BigButtonStyle(kind: .primary, size: 48)).keyboardShortcut(.defaultAction)
            HStack(spacing: 24) {
                Button("Játékválasztó", action: leave)
                Button("Kamerapróba") { model.start(isTrial: true) }
            }
            .buttonStyle(.big)
        }
    }

    private func rule(_ icon: String, _ text: String) -> some View {
        HStack(spacing: 14) {
            Image(systemName: icon).font(.system(size: 36, weight: .bold)).foregroundStyle(Theme.gold)
            Text(text).font(Theme.body(28)).lineLimit(1).minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity)
    }

    private func choice(_ title: String, @ViewBuilder _ options: () -> some View) -> some View {
        HStack(spacing: 14) {
            Text(title).font(Theme.body(28, .bold)).frame(width: 250, alignment: .leading)
            options()
        }
    }

    private func option(_ title: String, isOn: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) { Text(title).frame(maxWidth: .infinity) }
            .buttonStyle(ChoiceStyle(color: Theme.gold, isOn: isOn, size: 28))
            .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    private func placeCard(_ choice: FruitPlaceChoice, _ title: String) -> some View {
        let isOn = model.choice == choice
        return Button { model.choice = choice } label: {
            VStack(spacing: 8) {
                thumbnail(choice).frame(height: 100).clipShape(RoundedRectangle(cornerRadius: 12))
                Text(title).font(Theme.body(26, .bold)).lineLimit(1).minimumScaleFactor(0.85)
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(CardStyle(isOn: isOn))
        .accessibilityLabel(title)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    @ViewBuilder private func thumbnail(_ choice: FruitPlaceChoice) -> some View {
        switch choice {
        case .fixed(let place):
            Canvas { context, size in
                place.draw(context, size, floor: size.height * 0.89, clock: 0, mood: 0, still: true)
            }
            .accessibilityHidden(true)
        case .surprise:
            ZStack {
                LinearGradient(colors: [Theme.violet, Theme.sun, Theme.gold], startPoint: .topLeading, endPoint: .bottomTrailing)
                Text("?").font(Theme.display(64)).foregroundStyle(.white).shadow(radius: 4)
            }
        }
    }

    // MARK: Játék

    private func playing(_ game: FruitGame) -> some View {
        let players = game.stage.homes.count
        // A bal oldali tábla a bal oldali játékosé.
        let order = players == 2 && game.stage.homes[1] < game.stage.homes[0] ? [1, 0] : Array(0..<players)
        return ZStack {
            VStack {
                // A táblák a kép tetején maradnak: oda sem gyümölcs, sem láb nem kerül.
                HStack(alignment: .top) {
                    playerPlate(game, order[0]).frame(width: 340, alignment: .leading)
                    Spacer(minLength: 0)
                    middle(game)
                    Spacer(minLength: 0)
                    Group { if players == 2 { playerPlate(game, order[1]) } }.frame(width: 340, alignment: .trailing)
                }
                .padding(.horizontal, 30).padding(.top, 24)
                Spacer()
                HStack {
                    Button("Vissza", action: model.backToStart).buttonStyle(BigButtonStyle(size: 30)).keyboardShortcut(.cancelAction)
                    Spacer()
                }
                .padding(.horizontal, 24).padding(.bottom, 8)
            }
            if isAway {
                Text(players == 1 ? "Gyere vissza a kamera elé!" : "Gyertek vissza a kamera elé!").font(Theme.display(58))
                    .foregroundStyle(.white).panel(padding: 44, border: Theme.gold)
            }
        }
    }

    private func playerPlate(_ game: FruitGame, _ player: Int) -> some View {
        let color = Self.colors[player]
        return VStack(spacing: 2) {
            Text(model.name(player) ?? "\(player + 1). játékos").font(Theme.display(34)).foregroundStyle(color)
                .lineLimit(1).minimumScaleFactor(0.6)
            HStack(spacing: 22) {
                count("hand.raised.fill", game.slices[player], "szelés")
                count("shoe.fill", game.kicks[player], "rúgás")
            }
        }
        .frame(minWidth: 260)
        .plate(Self.ink, border: color)
        .accessibilityElement(children: .combine)
    }

    private func count(_ icon: String, _ value: Int, _ label: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: icon).font(.system(size: 28, weight: .bold))
            Text("\(value)").font(Theme.display(38)).monospacedDigit().foregroundStyle(.white)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(value) \(label)")
    }

    /// Játék közben két tábla, középen réssel: ott lebeg az óriásdinnye koronája.
    @ViewBuilder private func middle(_ game: FruitGame) -> some View {
        if game.isWaveRunning {
            HStack(spacing: 300) {
                HStack(spacing: 28) {
                    stat("\(game.wave + 1)/\(FruitGame.waveCount)", "hullám")
                    stat(number(game.score), "pont", size: 62)
                }
                .fixedSize()
                .plate(Self.ink, border: Theme.gold)
                .frame(width: 430, alignment: .trailing)
                HStack(spacing: 28) {
                    stat("\(Int(game.remaining.rounded(.up)))", "másodperc")
                    stat("×\(game.combo)", "sorozat").foregroundStyle(Theme.gold).opacity(game.combo >= 2 ? 1 : 0.35)
                }
                .fixedSize()
                .plate(Self.ink, border: Theme.gold)
                .frame(width: 430, alignment: .leading)
            }
        } else {
            HStack(spacing: 36) {
                if game.remaining > 0 {
                    VStack(spacing: 0) {
                        Text("Jön a \(game.wave + 1). hullám!").font(Theme.display(48)).foregroundStyle(.white)
                        Text("\(number(game.score)) pont").font(Theme.body(30, .bold)).foregroundStyle(Theme.gold)
                    }
                    stat("\(Int(game.remaining.rounded(.up)))", "másodperc")
                } else {
                    Text("Az utolsó gyümölcsök!").font(Theme.display(48)).foregroundStyle(.white)
                }
            }
            .fixedSize()
            .plate(Self.ink, border: Theme.gold)
        }
    }

    private func stat(_ value: String, _ label: String, size: CGFloat = 50) -> some View {
        VStack(spacing: 0) {
            Text(value).font(Theme.display(size)).monospacedDigit()
            Text(label).font(Theme.body(24))
        }
        .frame(minWidth: 130)
        .accessibilityElement(children: .combine)
    }

    private func number(_ value: Int) -> String { value.formatted(.number.locale(Locale(identifier: "hu_HU"))) }

    // MARK: Kamerapróba

    private func trying(_ trial: FruitTrial) -> some View {
        ZStack {
            VStack {
                HStack {
                    Spacer()
                    trialProgress(trial).plate(Self.ink, border: Theme.gold)
                    Spacer()
                }
                .padding(.top, 24)
                Spacer()
                HStack {
                    Button("Vissza", action: model.backToStart).buttonStyle(BigButtonStyle(size: 30)).keyboardShortcut(.cancelAction)
                    Spacer()
                }
                .padding(.horizontal, 24).padding(.bottom, 8)
            }
            if trial.unseen > 0.6 {
                Text("Gyere vissza a kamera elé!").font(Theme.display(58)).foregroundStyle(.white).panel(padding: 44, border: Theme.gold)
            } else {
                switch trial.step {
                case .ready(let request): requestCard(request.limb, isReady: true)
                case .request(let request): requestCard(request.limb, isReady: false)
                case .walk(let walk): walkCard(walk)
                case .done: EmptyView()
                }
            }
        }
    }

    @ViewBuilder private func trialProgress(_ trial: FruitTrial) -> some View {
        switch trial.step {
        case .ready(let request), .request(let request):
            stat("\(request.index + 1)/\(FruitTrial.requestCount)", "kamerapróba")
        case .walk(let walk) where !walk.isSettling:
            stat("\(Int(walk.remaining.rounded(.up)))", "másodperc")
        default:
            Text("Kamerapróba").font(Theme.display(40))
        }
    }

    /// Nagy tábla a kért végtag oldalán, hogy a célt és a játékost ne takarja.
    private func requestCard(_ limb: Limb, isReady: Bool) -> some View {
        let isLeft = limb == .leftHand || limb == .leftFoot
        let color = limb.isFoot ? Theme.turquoise : Theme.gold
        return VStack(spacing: 18) {
            if isReady { Text("Készülj!").font(Theme.display(48)).foregroundStyle(.white) }
            HStack(spacing: 26) {
                if isLeft { Image(systemName: "arrow.left").font(.system(size: 90, weight: .black)) }
                Image(systemName: limb.isFoot ? "shoe.fill" : "hand.raised.fill").font(.system(size: 160, weight: .bold))
                    // Tükörkép: a bal kéz hüvelyke belül (jobbra) van, a cipő orra kifelé néz.
                    .scaleEffect(x: isLeft == limb.isFoot ? -1 : 1)
                if !isLeft { Image(systemName: "arrow.right").font(.system(size: 90, weight: .black)) }
            }
            .foregroundStyle(color)
            .frame(height: 190)
            .accessibilityHidden(true)
            Text("\(isLeft ? "BAL" : "JOBB") \(limb.isFoot ? "LÁB" : "KÉZ")").font(Theme.display(90)).foregroundStyle(.white)
            Text(limb.isFoot ? "Rúgd el a dinnyét!" : "Szeld át az almát!").font(Theme.body(40, .bold))
        }
        .frame(width: 480)
        .padding(.vertical, 20)
        .plate(Self.ink, border: color)
        .frame(maxWidth: .infinity, alignment: isLeft ? .leading : .trailing)
        .padding(.horizontal, 40)
    }

    private func walkCard(_ walk: FruitTrial.Walk) -> some View {
        // Az utolsó négy másodpercben már állni kell.
        let isStanding = !walk.isSettling && walk.remaining <= 4
        let title = walk.isSettling ? "Ügyes vagy!" : isStanding ? "Most állj!" : "Sétálj!"
        let text = walk.isSettling ? "Most jön egy kis séta." : isStanding ? "Maradj nyugodtan." : "Lassan jobbra-balra,\nmaradj a képen."
        return VStack(spacing: 14) {
            Image(systemName: isStanding ? "pause.circle.fill" : "shoeprints.fill").font(.system(size: 140, weight: .bold))
                .foregroundStyle(Theme.gold).frame(height: 170).accessibilityHidden(true)
            Text(title).font(Theme.display(72)).foregroundStyle(.white)
            Text(text).font(Theme.body(34, .bold)).multilineTextAlignment(.center)
        }
        .frame(width: 480)
        .padding(.vertical, 20)
        .plate(Self.ink, border: Theme.gold)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 40)
    }

    // MARK: Eredmény

    private func result(_ game: FruitGame) -> some View {
        VStack(spacing: 26) {
            Text(Self.title(stars: game.stars, isFlawless: game.isFlawless)).font(Theme.display(72)).foregroundStyle(.white)
            HStack(spacing: 34) {
                ForEach(1...3, id: \.self) { i in
                    Image(systemName: i <= game.stars ? "star.fill" : "star").font(.system(size: 120, weight: .bold))
                        .foregroundStyle(i <= game.stars ? Theme.gold : Theme.text.opacity(0.35))
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(game.stars) csillag a háromból")
            Text("\(number(game.score)) pont").font(Theme.display(76)).foregroundStyle(Theme.gold)
            VStack(spacing: 10) {
                ForEach(game.stage.homes.indices, id: \.self) { i in
                    Text("\(model.name(i) ?? "\(i + 1). játékos"): \(game.slices[i]) szelés, \(game.kicks[i]) rúgás")
                        .font(Theme.body(36, .bold)).foregroundStyle(Self.colors[i])
                }
            }
            HStack(spacing: 28) {
                Button("Újra!") { model.start() }.buttonStyle(BigButtonStyle(kind: .primary, size: 40)).keyboardShortcut(.defaultAction)
                Button("Vissza", action: model.backToStart).buttonStyle(BigButtonStyle(size: 32)).keyboardShortcut(.cancelAction)
            }
        }
        .padding(.horizontal, 60)
        .panel(padding: 50, border: Theme.gold.opacity(0.6))
    }
}

/// A kamerapróba eredménye a felnőttnek.
struct TrialCard: View {
    let result: FruitTrialResult
    let again: () -> Void
    let back: () -> Void

    /// Legfeljebb két tanács; minden elbukott részről szól legalább az egyik.
    static func advice(_ result: FruitTrialResult) -> [String] {
        var advice: [String] = []
        if !result.areSlicesGood { advice.append("Szelj lendületesen, nagy mozdulattal!") }
        if !result.areKicksGood { advice.append("Állj messzebb a kamerától, hogy a lábfejed végig látsszon.") }
        if !result.areFalseHitsGood {
            // Három baj nem fér két sorba: a szelés és a rúgás tanácsa egybe kerül.
            if advice.count == 2 { advice = ["Állj messzebb, hogy a lábfejed is látsszon. Szelj és rúgj lendületesen!"] }
            advice.append("Ne álljon más a kamera elé, és legyen nyugodt mögötted a háttér.")
        }
        // Ha csak a mozdulatok egyik fajtája gyenge, a fény is gyakori ok.
        if advice.count == 1, result.areFalseHitsGood { advice.append("Gyújts több fényt: sötétben a gyors mozdulat elmosódik.") }
        return advice
    }

    var body: some View {
        VStack(spacing: 26) {
            Text(result.isGood ? "Mehet a játék!" : "Ezen még igazítani kell")
                .font(Theme.display(60)).foregroundStyle(result.isGood ? Theme.turquoise : Theme.sun)
            Grid(alignment: .leading, horizontalSpacing: 40, verticalSpacing: 14) {
                total(result.areSlicesGood, "Felismert szelés", score(result.hands), "legalább 85%")
                total(result.areKicksGood, "Felismert rúgás", score(result.feet), "legalább 85%")
                total(result.areFalseHitsGood, "Téves ütés séta közben", "\(result.falseHits)", "legfeljebb \(FruitTrialResult.allowedFalseHits)")
            }
            Grid(alignment: .trailing, horizontalSpacing: 56, verticalSpacing: 8) {
                GridRow {
                    Text("")
                    Text("felismert")
                    Text("leggyorsabb")
                    Text("leghosszabb eltűnés")
                }
                .foregroundStyle(Theme.soft)
                ForEach(Limb.allCases, id: \.self) { limb in
                    let score = result[limb]
                    GridRow {
                        Text(Self.name(limb)).gridColumnAlignment(.leading)
                        Text("\(score.found)/\(score.asked)")
                        Text("\(number(score.maxSpeed)) m/s")
                        Text("\(number(score.longestGap)) mp")
                    }
                }
            }
            .font(Theme.body(28)).monospacedDigit()
            ForEach(Self.advice(result), id: \.self) { text in
                Label(text, systemImage: "lightbulb.fill").font(Theme.body(30, .bold)).foregroundStyle(Theme.gold)
            }
            HStack(spacing: 28) {
                Button("Újra", action: again).buttonStyle(BigButtonStyle(kind: .primary, size: 32)).keyboardShortcut(.defaultAction)
                Button("Vissza", action: back).buttonStyle(BigButtonStyle(size: 32)).keyboardShortcut(.cancelAction)
            }
        }
        .panel(padding: 44, border: Theme.gold.opacity(0.6))
    }

    private static func name(_ limb: Limb) -> String {
        switch limb {
        case .leftHand: "Bal kéz"
        case .rightHand: "Jobb kéz"
        case .leftFoot: "Bal láb"
        case .rightFoot: "Jobb láb"
        }
    }

    private func total(_ isGood: Bool, _ name: String, _ value: String, _ limit: String) -> some View {
        GridRow {
            Image(systemName: isGood ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                .foregroundStyle(isGood ? Theme.turquoise : Theme.sun)
                .accessibilityLabel(isGood ? "rendben" : "gyenge")
            Text(name)
            Text(value).font(Theme.body(34, .black)).monospacedDigit()
            Text(limit).foregroundStyle(Theme.soft).font(Theme.body(24))
        }
        .font(Theme.body(32))
    }

    private func score(_ score: FruitTrialResult.Score) -> String {
        "\(Int((score.share * 100).rounded()))% (\(score.found)/\(score.asked))"
    }

    private func number(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(1)).locale(Locale(identifier: "hu_HU")))
    }
}

/// A helyszín kártyája: a kiválasztott vastag arany keretet kap.
private struct CardStyle: ButtonStyle {
    let isOn: Bool

    func makeBody(configuration: Configuration) -> some View { Face(configuration: configuration, isOn: isOn) }

    private struct Face: View {
        let configuration: Configuration
        let isOn: Bool
        @Environment(\.isFocused) private var isFocused

        var body: some View {
            let shape = RoundedRectangle(cornerRadius: 18)
            configuration.label
                .padding(8)
                .foregroundStyle(isOn ? Theme.night : Theme.text)
                .background(isOn ? Theme.gold : Theme.night, in: shape)
                .overlay(shape.strokeBorder(Theme.gold.opacity(0.6), lineWidth: 2))
                .overlay { if isFocused { shape.strokeBorder(.white, lineWidth: 4).padding(-4) } }
                .opacity(configuration.isPressed ? 0.7 : 1)
                .contentShape(shape)
        }
    }
}

extension View {
    /// Sötét alátét színes kerettel, hogy minden helyszín előtt olvasható legyen.
    fileprivate func plate(_ ink: Color, border: Color) -> some View {
        padding(.horizontal, 26).padding(.vertical, 12)
            .background(ink.opacity(0.82), in: RoundedRectangle(cornerRadius: 26))
            .overlay(RoundedRectangle(cornerRadius: 26).strokeBorder(border, lineWidth: 4))
    }
}

extension FruitDifficulty {
    var title: String {
        switch self {
        case .easy: "Könnyű"
        case .normal: "Közepes"
        case .hard: "Nehéz"
        }
    }
}

/// A játékválasztó plakátja: tengerparti vihar repülő gyümölcsökkel.
package struct FruitPoster: View {
    @Environment(\.isSnapshot) private var isSnapshot

    package init() {}

    package var body: some View {
        GeometryReader { geometry in
            Canvas { context, size in
                Beach.draw(context, size, floor: size.height * 0.9, clock: 0, mood: 0, still: true)
                let r = size.width * 0.11
                let fruits: [(FruitKind, Double, Double, Double)] = [
                    (.pineapple, 0.22, 0.27, -0.3), (.orange, 0.74, 0.22, 0.4), (.melon, 0.5, 0.39, 0.2),
                    (.apple, 0.18, 0.49, 0.2), (.kiwi, 0.8, 0.45, 1.1),
                ]
                for (kind, x, y, angle) in fruits {
                    var body = context
                    body.translateBy(x: size.width * x, y: size.height * y)
                    FruitArt.whole(body, kind, radius: kind == .melon ? r * 1.3 : r, angle: angle)
                }
            }
            .frame(width: geometry.size.width, height: geometry.size.height)
        }
        .accessibilityHidden(true)
    }
}
