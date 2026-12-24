import MotionKit
import SwiftUI

/// Hányan játszanak, és hogy hívják őket. Az első indításkor magától jön, később a főképernyőről nyitható.
struct NamesView: View {
    let isFirstTime: Bool
    var cancel: () -> Void = {}
    var save: ([String]) -> Void = { _ in }
    @State private var count: Int
    @State private var names: [String]
    @FocusState private var focus: Int?
    @Environment(\.isSnapshot) private var isSnapshot

    init(settings: Settings, isFirstTime: Bool, addsPlayer: Bool = false,
         cancel: @escaping () -> Void = {}, save: @escaping ([String]) -> Void = { _ in }) {
        self.isFirstTime = isFirstTime
        self.cancel = cancel
        self.save = save
        let named = settings.namedPlayers
        _names = State(initialValue: PlayerID.allCases.map { named.contains($0) ? settings.name(of: $0) : "" })
        _count = State(initialValue: isFirstTime || addsPlayer ? 2 : max(1, named.count))
    }

    private var entered: [String] { Array(names.prefix(count)) }
    private var isValid: Bool { Settings.areValid(names: entered) }
    private var areSame: Bool { !isValid && !entered.contains { $0.trimmingCharacters(in: .whitespaces).isEmpty } }

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            VStack(alignment: .leading, spacing: 8) {
                Text(isFirstTime ? "Kik fognak táncolni?" : "Nevek módosítása")
                    .font(Theme.display(40)).accessibilityAddTraits(.isHeader)
                Text(isFirstTime ? "Írjátok be a neveteket. Később bármikor megváltoztathatjátok."
                     : "A pontok a színhez tartoznak, új névvel is megmaradnak.")
                    .font(Theme.body(24)).foregroundStyle(Theme.soft)
            }
            HStack(spacing: 12) {
                countButton("Egy játékos", "person.fill", 1)
                countButton("Két játékos", "person.2.fill", 2)
            }
            ForEach(Array(PlayerID.allCases.prefix(count).enumerated()), id: \.element) { index, player in
                field(index, player)
            }
            // A helye mindig megvan, hogy gépelés közben ne ugráljon az ablak.
            Text("Két különböző név kell, hogy meg tudjalak különböztetni titeket.")
                .font(Theme.body(22, .bold)).foregroundStyle(Theme.sun)
                .opacity(areSame ? 1 : 0).accessibilityHidden(!areSame)
            HStack(spacing: 16) {
                Spacer()
                if !isFirstTime {
                    Button("Mégse", action: cancel).buttonStyle(.big).keyboardShortcut(.cancelAction)
                }
                Button(isFirstTime ? "Kezdjük!" : "Mentés", action: submit)
                    .buttonStyle(.primary).keyboardShortcut(.defaultAction).disabled(!isValid)
            }
        }
        .padding(36)
        .frame(width: 760)
        .background(Theme.dusk)
        .foregroundStyle(Theme.text)
        .interactiveDismissDisabled(isFirstTime)
        .onAppear { focus = entered.firstIndex(of: "") ?? 0 }
    }

    private func countButton(_ title: String, _ image: String, _ value: Int) -> some View {
        Button {
            count = value
            focus = entered.firstIndex(of: "") ?? 0
        } label: { Label(title, systemImage: image).frame(maxWidth: .infinity) }
            .buttonStyle(ChoiceStyle(color: Theme.gold, isOn: count == value, size: 26))
            .accessibilityAddTraits(count == value ? .isSelected : [])
    }

    private func field(_ index: Int, _ player: PlayerID) -> some View {
        let prompt = count == 1 ? "A neved" : "\(index + 1). játékos neve"
        return HStack(spacing: 18) {
            Image(systemName: "figure.dance").font(.system(size: 38)).foregroundStyle(player.color)
                .neon(player.color).accessibilityHidden(true)
            if isSnapshot {
                Text(names[index].isEmpty ? prompt : names[index])
                    .foregroundStyle(names[index].isEmpty ? Theme.text.opacity(0.5) : Theme.text)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                TextField(prompt, text: $names[index])
                    .textFieldStyle(.plain)
                    .focused($focus, equals: index)
                    .onSubmit { focusEmpty() }
                    .onChange(of: names[index]) { _, name in
                        let short = Settings.limited(name)
                        if short != name { names[index] = short }
                    }
                    .accessibilityLabel(prompt)
            }
        }
        .font(Theme.display(30))
        .padding(.horizontal, 24)
        .frame(height: 84)
        .background(Theme.night, in: RoundedRectangle(cornerRadius: 24))
        .overlay(RoundedRectangle(cornerRadius: 24)
            .strokeBorder(player.color.opacity(focus == index ? 1 : 0.6), lineWidth: focus == index ? 4 : 2))
    }

    /// Enter: a még üres mezőre ugrik; ha minden megvan, a főgomb ment.
    private func focusEmpty() {
        if let empty = entered.firstIndex(where: { $0.trimmingCharacters(in: .whitespaces).isEmpty }) { focus = empty }
    }

    private func submit() {
        if isValid { save(entered) }
    }
}
