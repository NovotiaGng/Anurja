import AnurjaKit
import AuthenticationServices
import SwiftUI

// MARK: - Welcome

struct WelcomeScreen: View {
    var begin: () -> Void

    var body: some View {
        VStack(spacing: 20) {
            Spacer()
            SunburstMark()
                .frame(width: 150, height: 150)
                .padding(18)
                .background(Color(hex: 0xFAF3EB), in: Circle())
            Text("Anurja")
                .font(.system(.largeTitle, design: .serif).weight(.bold))
                .scaleEffect(1.5)
                .padding(.vertical, 8)
                .foregroundStyle(.white)
                .accessibilityAddTraits(.isHeader)
            Text("Train, track and recover, for every sport and every body.")
                .font(.title3)
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)
            Spacer()
            Button(action: begin) {
                Text("Get Started")
                    .font(.headline)
                    .foregroundStyle(Color(hex: 0x5A2418))
                    .frame(maxWidth: .infinity, minHeight: 54)
                    .background(.white, in: Capsule())
                    .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .frame(maxWidth: 520)
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 16)
        .background(WarmBackground())
    }
}

// MARK: - Step 1: mode

struct ModeStep: View {
    @Binding var mode: AppMode
    var chose: () -> Void
    @State private var picked: AppMode?

    var body: some View {
        ModeCard(
            symbol: "heart", title: AppMode.everyday.label, subtitle: "Get fitter, stronger or healthier.",
            points: ["A plan built around your goal", "Simple daily tracking", "Gentle, safe progression"],
            selected: picked == .everyday
        ) { choose(.everyday) }
        ModeCard(
            symbol: "trophy", title: AppMode.athlete.label, subtitle: "Train for your sport and competitions.",
            points: ["Sport events and metrics", "Workload and recovery rules", "Coach sharing"],
            selected: picked == .athlete
        ) { choose(.athlete) }
    }

    private func choose(_ choice: AppMode) {
        picked = choice
        mode = choice
        chose()
    }
}

struct ModeCard: View {
    var symbol: String
    var title: String
    var subtitle: LocalizedStringKey
    var points: [LocalizedStringKey]
    var selected: Bool
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 8) {
                Image(systemName: symbol)
                    .font(.title2)
                    .foregroundStyle(Color.terracottaText)
                    .frame(width: 56, height: 56)
                    .background(Color.blush, in: Circle())
                    .padding(.bottom, 6)
                    .accessibilityHidden(true)
                Text(verbatim: title).font(.title2.bold()).foregroundStyle(Color.ink)
                Text(subtitle).font(.body).foregroundStyle(Color.muted)
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(points.indices, id: \.self) { index in
                        Label {
                            Text(points[index])
                        } icon: {
                            Text(verbatim: "•")
                        }
                        .font(.subheadline)
                        .foregroundStyle(Color.muted)
                    }
                }
            }
            .padding(24)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.card, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(
                    selected ? Color.terracotta : .clear, lineWidth: 2)
            )
            .contentShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
    }
}

// MARK: - Step 2: goal or sport

struct GoalStep: View {
    @Binding var goal: FitnessGoal
    var chosen: Bool
    var chose: () -> Void

    var body: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
            ForEach(FitnessGoal.allCases) { option in
                let selected = chosen && goal == option
                Button {
                    goal = option
                    chose()
                } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        Image(systemName: option.symbol)
                            .font(.title2)
                            .foregroundStyle(Color.terracottaText)
                            .accessibilityHidden(true)
                        Spacer(minLength: 12)
                        Text(verbatim: option.label).font(.title3.bold()).foregroundStyle(Color.ink)
                        Text(verbatim: option.detail).font(.subheadline).foregroundStyle(Color.muted)
                    }
                    .multilineTextAlignment(.leading)
                    .padding(18)
                    .frame(maxWidth: .infinity, minHeight: 150, alignment: .topLeading)
                    .background(Color.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(
                            selected ? Color.terracotta : .clear, lineWidth: 2)
                    )
                    .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                }
                .buttonStyle(.plain)
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
            }
        }
    }
}

struct SportPicker: View {
    @Binding var primary: String?
    @Binding var secondary: [String]

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 12)], spacing: 12) {
            ForEach(SportLibrary.all) { sport in
                let isPrimary = primary == sport.id
                let isSecondary = secondary.contains(sport.id)
                Button {
                    toggle(sport.id)
                } label: {
                    VStack(spacing: 6) {
                        Image(systemName: sport.symbol)
                            .font(.title2)
                            .foregroundStyle(Color.terracottaText)
                            .accessibilityHidden(true)
                        Text(verbatim: sport.name).font(.headline).foregroundStyle(Color.ink).multilineTextAlignment(
                            .center)
                        if isPrimary {
                            Text("Main sport").font(.caption.weight(.semibold)).foregroundStyle(Color.terracottaText)
                        } else if isSecondary {
                            Text("Extra sport").font(.caption).foregroundStyle(Color.muted)
                        }
                    }
                    .frame(maxWidth: .infinity, minHeight: 100)
                    .padding(8)
                    .background(Color.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .stroke(
                                isPrimary ? Color.terracotta : (isSecondary ? Color.terracotta.opacity(0.5) : .clear),
                                lineWidth: 2)
                    )
                    .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                }
                .buttonStyle(.plain)
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(isPrimary || isSecondary ? [.isButton, .isSelected] : .isButton)
            }
        }
    }

    private func toggle(_ id: String) {
        if primary == id {
            primary = secondary.first
            secondary.removeAll { $0 == primary }
        } else if primary == nil {
            primary = id
        } else if secondary.contains(id) {
            secondary.removeAll { $0 == id }
        } else {
            secondary.append(id)
        }
    }
}

// MARK: - Step 3: about you

struct AboutYouStep: View {
    @Environment(AppModel.self) private var model
    @Binding var profile: UserProfile
    @State private var filling = false
    @State private var healthHadNothing = false

    var body: some View {
        if model.services.health.isAvailable {
            VStack(spacing: 6) {
                OutlineButton(title: "Fill from Apple Health", minHeight: 50) {
                    Task { await fillFromHealth() }
                }
                .disabled(filling)
                if healthHadNothing {
                    Text("Apple Health had nothing to fill in. Enter your details below.")
                        .font(.footnote).foregroundStyle(Color.muted).multilineTextAlignment(.center)
                }
            }
        }
        BodyDetailsRows(profile: $profile)
    }

    private func fillFromHealth() async {
        filling = true
        defer { filling = false }
        if let details = await model.services.health.bodyDetails() {
            details.apply(to: &profile)
            healthHadNothing = false
        } else {
            healthHadNothing = true
        }
    }
}

/// Name, year of birth, sex, height and weight as tappable rows. Used in
/// onboarding and in the profile.
struct BodyDetailsRows: View {
    @Binding var profile: UserProfile
    private let currentYear = Calendar.current.component(.year, from: Date())

    var body: some View {
        CardRows {
            CardRow {
                Text("Name").foregroundStyle(Color.ink)
                TextField("Name", text: $profile.name, prompt: Text("Optional"))
                    .accessibilityLabel(Text("Name"))
                    .textContentType(.givenName)
                    .multilineTextAlignment(.trailing)
                    .submitLabel(.done)
            }
            RowDivider()
            ValueMenuRow(
                title: "Year of Birth", value: $profile.birthYear,
                options: Array((currentYear - 90...currentYear - 8).reversed())
            ) { String($0) }
            RowDivider()
            CardRow {
                Text("Sex").foregroundStyle(Color.ink)
                Spacer()
                Menu {
                    Picker("Sex", selection: $profile.sex) {
                        ForEach(Sex.allCases) { Text(verbatim: $0.label).tag($0) }
                    }
                } label: {
                    MenuValue(text: profile.sex.label, placeholder: false)
                }
            }
            RowDivider()
            ValueMenuRow(
                title: "Height",
                value: Binding(
                    get: { profile.heightCm.map { Int($0.rounded()) } }, set: { profile.heightCm = $0.map(Double.init) }
                ),
                options: Array(100...230)
            ) { String(localized: "\($0) cm") }
            RowDivider()
            ValueMenuRow(
                title: "Weight",
                value: Binding(
                    get: { profile.weightKg.map { Int($0.rounded()) } }, set: { profile.weightKg = $0.map(Double.init) }
                ),
                options: Array(25...250)
            ) { String(localized: "\($0) kg") }
        }
    }
}

/// A row whose value is picked from a menu, showing "Select" until set.
struct ValueMenuRow: View {
    var title: LocalizedStringKey
    @Binding var value: Int?
    var options: [Int]
    var format: (Int) -> String

    var body: some View {
        CardRow {
            Text(title).foregroundStyle(Color.ink)
            Spacer()
            Menu {
                Picker(selection: $value) {
                    Text("Not set").tag(Int?.none)
                    ForEach(options, id: \.self) { Text(verbatim: format($0)).tag(Int?.some($0)) }
                } label: {
                    Text(title)
                }
            } label: {
                MenuValue(text: value.map(format) ?? String(localized: "Select"), placeholder: value == nil)
            }
            .accessibilityLabel(Text(title))
            .accessibilityValue(Text(verbatim: value.map(format) ?? String(localized: "Not set")))
        }
    }
}

struct MenuValue: View {
    var text: String
    var placeholder: Bool

    var body: some View {
        HStack(spacing: 4) {
            Text(verbatim: text)
            Image(systemName: "chevron.up.chevron.down").font(.footnote)
        }
        .foregroundStyle(placeholder ? Color.muted : Color.terracottaText)
    }
}
