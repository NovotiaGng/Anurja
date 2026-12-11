import Charts
import SwiftUI

struct MealsView: View {
    @EnvironmentObject private var state: AppState

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                ScreenHeader(
                    title: "Meals",
                    subtitle: "Tell us what you eat and how it sits with you. No right answers, nothing to fix."
                )
                addMealButton
                if state.profile.takesInsulin {
                    insulinPrompt
                }
                carbsToday
                mealsLanded
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .padding(.bottom, 12)
        }
    }

    private var addMealButton: some View {
        Button {
            state.showAddMeal = true
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "plus")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(Color.terracotta)
                    .frame(width: 40, height: 40)
                    .background(Color.white, in: Circle())
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Add meal")
                        .scaledFont(size: 18, weight: .bold)
                    Text("Camera or food library")
                        .scaledFont(size: 13)
                        .opacity(0.85)
                }
                Spacer(minLength: 8)
                Image(systemName: "camera")
                    .font(.system(size: 18, weight: .semibold))
                    .accessibilityHidden(true)
            }
            .foregroundStyle(Color.white)
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity, minHeight: 72)
            .background(Color.terracotta, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("Add meal"))
    }

    /// The pop-up entry point sits right below Add meal.
    private var insulinPrompt: some View {
        Button {
            state.showInsulin = true
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "syringe")
                    .font(.system(size: 18))
                    .foregroundStyle(Color.maroon)
                    .frame(width: 44, height: 44)
                    .background(Color.blush.opacity(0.6), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Took insulin?")
                        .scaledFont(size: 16, weight: .bold)
                        .foregroundStyle(Color.ink)
                    Text(lastInsulinText)
                        .scaledFont(size: 13)
                        .foregroundStyle(Color.muted)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 8)
                Text("Log units")
                    .scaledFont(size: 14, weight: .semibold)
                    .foregroundStyle(Color.white)
                    .padding(.horizontal, 14)
                    .frame(minHeight: 40)
                    .background(Color.terracotta, in: Capsule())
            }
            .anurjaCard(padding: 12)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("Log insulin"))
    }

    private var lastInsulinText: String {
        guard let last = state.insulinLogs.first else {
            return String(localized: "Log the time, units and whether it was before or after a meal.")
        }
        let units = last.units.formatted(.number.precision(.fractionLength(0...1)))
        return String(localized: "Last: \(units) units at \(last.date.formatted(date: .omitted, time: .shortened)) · \(last.relation.title)")
    }

    private var carbsToday: some View {
        let target = max(1, state.profile.carbTarget)
        let eaten = state.carbsToday
        return VStack(alignment: .leading, spacing: 8) {
            Text("Carbs today")
                .scaledFont(size: 17, weight: .bold)
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text("\(eaten) g")
                    .scaledFont(size: 28, weight: .bold)
                    .foregroundStyle(Color.ink)
                Text("of \(target) g target")
                    .scaledFont(size: 14)
                    .foregroundStyle(Color.muted)
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.sand)
                    Capsule()
                        .fill(eaten > target ? Color.terracotta : Color.forest)
                        .frame(width: geo.size.width * min(1, CGFloat(eaten) / CGFloat(target)))
                }
            }
            .frame(height: 8)
            .accessibilityLabel(Text("\(eaten) of \(target) grams"))
        }
        .anurjaCard()
    }

    private var mealsLanded: some View {
        let recent = Array(state.meals.prefix(5))
        return VStack(alignment: .leading, spacing: 10) {
            Text("How your meals landed")
                .scaledFont(size: 17, weight: .bold)
            ForEach(recent) { meal in
                HStack(spacing: 12) {
                    Image(systemName: "fork.knife")
                        .foregroundStyle(Color.maroon)
                        .frame(width: 44, height: 44)
                        .background(Color.blush.opacity(0.5), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(meal.displayName)
                            .scaledFont(size: 15, weight: .semibold)
                            .foregroundStyle(Color.ink)
                        Text(meal.date, format: .dateTime.weekday(.abbreviated).hour().minute())
                            .scaledFont(size: 12)
                            .foregroundStyle(Color.muted)
                    }
                    Spacer(minLength: 8)
                    Text("↑ \(meal.rise) mg/dL rise")
                        .scaledFont(size: 14, weight: .semibold)
                        .foregroundStyle(meal.rise >= 55 ? Color.terracotta : Color.forest)
                }
            }
            if state.meals.isEmpty {
                Text("No meals logged yet.")
                    .scaledFont(size: 12)
                    .foregroundStyle(Color.muted)
            }
        }
        .anurjaCard()
    }
}

#Preview("Meals") {
    MainTabView().environmentObject(PreviewData.state(tab: .meals))
}
