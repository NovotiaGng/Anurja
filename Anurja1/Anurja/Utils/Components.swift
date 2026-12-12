import SwiftUI

/// A progress ring with the value and its target underneath.
struct RingStat: View {
    var value: Double
    var total: Double
    var label: String
    var detail: String
    var tint: Color = .terracotta

    var body: some View {
        VStack(spacing: 6) {
            ZStack {
                Circle().inset(by: 5).stroke(Color(uiColor: .systemGray5), lineWidth: 10)
                Circle().inset(by: 5)
                    .trim(from: 0, to: total > 0 ? min(value / total, 1) : 0)
                    .stroke(tint, style: StrokeStyle(lineWidth: 10, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                // A dot at the top so an empty ring still shows where it starts.
                Circle().fill(tint).frame(width: 10, height: 10).offset(y: -35)
            }
            .frame(width: 80, height: 80)
            .padding(.bottom, 6)
            Text(verbatim: label).font(.headline).foregroundStyle(Color.ink).multilineTextAlignment(.center)
            Text(verbatim: detail).font(.subheadline).foregroundStyle(Color.muted).multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "\(label), \(detail)"))
    }
}

/// A round initial for the person, used as the profile button.
struct InitialAvatar: View {
    var name: String
    var size: CGFloat = 44

    var body: some View {
        Text(verbatim: name.first.map { String($0).uppercased() } ?? "")
            .font(.system(size: size * 0.42, weight: .semibold))
            .foregroundStyle(Color.terracottaText)
            .frame(width: size, height: size)
            .background(Color.blush, in: Circle())
            .overlay {
                if name.isEmpty {
                    Image(systemName: "person.fill").font(.system(size: size * 0.42)).foregroundStyle(
                        Color.terracottaText)
                }
            }
    }
}

struct Chip: View {
    var title: String
    var selected: Bool
    var forest: Bool = false
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .scaledFont(size: 15, weight: selected ? .semibold : .regular)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
                .padding(.horizontal, 14)
                .frame(minHeight: 44)
                .foregroundStyle(selected ? Color.white : Color.ink)
                .background(fill, in: Capsule())
                .overlay(Capsule().stroke(border, lineWidth: 1.5))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private var fill: Color {
        guard selected else { return .clear }
        return forest ? .forest : .terracotta
    }

    private var border: Color {
        guard selected else { return .sand }
        return forest ? .forest : .terracotta
    }
}

struct FilledChip: View {
    var title: String

    var body: some View {
        Text(title)
            .scaledFont(size: 15, weight: .semibold)
            .foregroundStyle(Color.white)
            .padding(.horizontal, 14)
            .frame(minHeight: 44)
            .background(Color.terracotta, in: Capsule())
    }
}

struct WarmBackground: View {
    var body: some View {
        ZStack {
            LinearGradient(colors: [Color.terracotta, Color.warmMid, Color.sage], startPoint: .top, endPoint: .bottom)
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

/// The Anurja logo (Assets: AnurjaMark), shown inside the pale disc.
struct SunburstMark: View {
    var body: some View {
        Image("AnurjaMark")
            .resizable()
            .interpolation(.high)
            .scaledToFit()
            .clipShape(Circle())
            .accessibilityLabel(Text("Anurja"))
    }
}

/// The supportive-not-medical line. `full` adds when to stop and see a doctor.
struct DisclaimerText: View {
    var full = false

    var body: some View {
        Group {
            if full {
                Text(
                    """
                    Anurja gives general fitness guidance, not medical advice. Check with a doctor before you start \
                    if you have a health condition, and stop if you feel pain, dizziness or chest discomfort.
                    """
                )
            } else {
                Text("General fitness guidance, not medical advice.")
            }
        }
        .font(.footnote)
        .foregroundStyle(Color.muted)
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .fixedSize(horizontal: false, vertical: true)
    }
}

func sleepLabel(_ hours: Double) -> String {
    let totalMinutes = Int((hours * 60).rounded())
    let whole = totalMinutes / 60
    let minutes = totalMinutes % 60
    return String(localized: "\(whole) h \(minutes) m")
}
