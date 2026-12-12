import AnurjaKit
import SwiftUI

/// Nutrition and hydration (spec 11). Targets are general guidance.
struct NutritionView: View {
    @Environment(AppModel.self) private var model
    @State private var day = Calendar.current.startOfDay(for: Date())
    @State private var adding: MealSlot?
    @State private var editingDetails = false

    private var isToday: Bool { Calendar.current.isDateInToday(day) }

    var body: some View {
        let meals = model.meals(on: day)
        List {
            Section {
                TabHeader(title: "Nutrition") {
                    dayPicker
                } trailing: {
                    Button("Add Food") { adding = .now }
                }
            }
            .listRowInsets(EdgeInsets())
            .listRowBackground(Color.clear)
            Section {
                VStack(spacing: 16) {
                    HStack(alignment: .top) {
                        target(
                            value: meals.reduce(0) { $0 + $1.kcal }, range: model.targets?.kcal, unit: "kcal",
                            name: String(localized: "kcal"))
                        target(
                            value: meals.reduce(0) { $0 + $1.protein }, range: model.targets?.proteinGrams, unit: "g",
                            name: String(localized: "g protein"))
                    }
                    if model.targets?.kcal == nil {
                        OutlineButton(title: "Add Your Details for Daily Targets", minHeight: 50) {
                            editingDetails = true
                        }
                    }
                }
                .padding(.vertical, 8)
            } footer: {
                Text(
                    """
                    General guidance based on your body and goal, not a medical prescription. A dietitian can \
                    tailor it to you.
                    """
                )
            }
            Section {
                WaterRow(day: day)
            }
            Section {
                ForEach(slots(for: meals)) { slot in
                    HStack {
                        Text(verbatim: slot.label).foregroundStyle(Color.ink)
                        Spacer()
                        Button("Add") { adding = slot }
                            .buttonStyle(.borderless)
                            .accessibilityLabel(Text("Add food to \(slot.label)"))
                    }
                    let entries = meals.filter { $0.slot == slot }
                    ForEach(entries) { meal in
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(verbatim: meal.name).font(.subheadline)
                                Text("\(meal.servings.formatted()) × serving").font(.caption).foregroundStyle(
                                    Color.muted)
                            }
                            Spacer()
                            Text("\(Int(meal.kcal)) kcal · \(Int(meal.protein)) g protein").font(.caption)
                                .foregroundStyle(Color.muted).monospacedDigit()
                        }
                        .padding(.leading, 16)
                    }
                    .onDelete { offsets in
                        for index in offsets { model.deleteMeal(entries[index]) }
                    }
                }
            } footer: {
                Text("Swipe left on a food to delete it.")
            }
        }
        .listStyle(.insetGrouped)
        .listSectionSpacing(16)
        .navigationTitle("Nutrition")
        .toolbar(.hidden, for: .navigationBar)
        .sheet(item: $adding) { slot in
            NavigationStack { FoodSearchView(slot: slot, date: isToday ? Date() : day.addingTimeInterval(12 * 3600)) }
        }
        .sheet(isPresented: $editingDetails) {
            if let profile = model.profile {
                NavigationStack {
                    ProfileEditView(profile: profile)
                        .toolbar {
                            ToolbarItem(placement: .confirmationAction) { Button("Done") { editingDetails = false } }
                        }
                }
            }
        }
    }

    /// The four main meals, plus before and after a workout when used.
    private func slots(for meals: [MealEntry]) -> [MealSlot] {
        MealSlot.allCases.filter { slot in
            [.breakfast, .lunch, .snack, .dinner].contains(slot) || meals.contains { $0.slot == slot }
        }
    }

    /// "‹ Today ›": steps back through earlier days, and forward to today.
    private var dayPicker: some View {
        HStack(spacing: 6) {
            Button {
                move(-1)
            } label: {
                Image(systemName: "chevron.left")
            }
            .accessibilityLabel(Text("Previous day"))
            Text(dayName)
            Button {
                move(1)
            } label: {
                Image(systemName: "chevron.right")
            }
            .disabled(isToday)
            .accessibilityLabel(Text("Next day"))
        }
        .buttonStyle(.borderless)
        .tint(Color.muted)
    }

    private var dayName: String {
        if isToday { return String(localized: "Today") }
        if Calendar.current.isDateInYesterday(day) { return String(localized: "Yesterday") }
        return day.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated))
    }

    private func move(_ days: Int) {
        guard let moved = Calendar.current.date(byAdding: .day, value: days, to: day), moved <= Date() else { return }
        day = moved
    }

    private func target(value: Double, range: ClosedRange<Int>?, unit: String, name: String) -> some View {
        RingStat(
            value: value, total: Double(range?.lowerBound ?? 0),
            label: "\(Int(value)) \(name)",
            detail: range.map { String(localized: "of \($0.lowerBound)–\($0.upperBound) \(unit)") }
                ?? String(localized: "of – \(unit)"),
            tint: range.map { $0.contains(Int(value)) ? Color.forest : Color.terracotta } ?? Color.terracotta)
    }
}

/// Water drunk on a day against the target, with quick-add buttons.
struct WaterRow: View {
    @Environment(AppModel.self) private var model
    var day: Date

    var body: some View {
        let drunk = model.waterMillilitres(on: day)
        let target = model.targets?.waterMillilitres ?? 2000
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Water").font(.headline)
                Text("\(drunk.formatted()) of \(target.formatted()) ml").font(.subheadline).foregroundStyle(Color.muted)
                    .monospacedDigit()
            }
            .accessibilityElement(children: .combine)
            Spacer(minLength: 8)
            ForEach([250, 500], id: \.self) { amount in
                OutlineButton(title: "+\(amount)", minHeight: 44) {
                    model.logWater(
                        amount, at: Calendar.current.isDateInToday(day) ? Date() : day.addingTimeInterval(12 * 3600))
                }
                .fixedSize()
                .accessibilityLabel(Text("Add \(amount) millilitres"))
            }
        }
        .padding(.vertical, 6)
        .sensoryFeedback(.increase, trigger: drunk)
    }
}

struct FoodSearchView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    var slot: MealSlot
    /// When the food was eaten; now, unless logging an earlier day.
    var date = Date()
    @State private var search = ""
    @State private var category: String?
    @State private var chosen: FoodItem?
    @State private var servings = 1.0
    @State private var favourite = false

    var body: some View {
        List {
            if !model.savedMeals.isEmpty, search.isEmpty {
                Section("Saved meals") {
                    ForEach(model.savedMeals) { meal in
                        Button(meal.name) {
                            var copy = meal
                            copy.id = UUID()
                            copy.date = date
                            copy.slot = slot
                            model.add(copy)
                            dismiss()
                        }
                    }
                }
            }
            Picker("Category", selection: $category) {
                Text("All foods").tag(String?.none)
                ForEach(FoodDatabase.categories, id: \.self) { Text($0).tag(String?.some($0)) }
            }
            ForEach(FoodDatabase.search(search, category: category)) { food in
                Button {
                    chosen = food
                } label: {
                    VStack(alignment: .leading) {
                        Text(food.name).foregroundStyle(Color.ink)
                        Text("\(food.serving) · \(Int(food.kcal)) kcal · \(food.protein.formatted()) g protein").font(
                            .caption
                        ).foregroundStyle(Color.muted)
                        if !food.allergens.isEmpty {
                            Text("Contains \(food.allergens.formatted(.list(type: .and)))").font(.caption2)
                                .foregroundStyle(Color.maroon)
                        }
                    }
                }
            }
        }
        .searchable(text: $search, prompt: "Search foods, like dal or idli")
        .navigationTitle(slot.label)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
        }
        .sheet(item: $chosen) { food in
            NavigationStack {
                Form {
                    Section(food.name) {
                        Stepper(value: $servings, in: 0.5...10, step: 0.5) {
                            Text("\(servings.formatted()) × \(food.serving)")
                        }
                        LabeledContent("Energy", value: "\(Int(food.kcal * servings)) kcal")
                        LabeledContent(
                            "Protein",
                            value: "\((food.protein * servings).formatted(.number.precision(.fractionLength(0...1)))) g"
                        )
                        LabeledContent(
                            "Carbohydrate",
                            value: "\((food.carbs * servings).formatted(.number.precision(.fractionLength(0...1)))) g")
                        LabeledContent(
                            "Fat",
                            value: "\((food.fat * servings).formatted(.number.precision(.fractionLength(0...1)))) g")
                        Toggle("Save as a favourite", isOn: $favourite)
                    }
                }
                .navigationTitle("Add food")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Add") {
                            model.add(
                                MealEntry(food: food, servings: servings, slot: slot, date: date),
                                saveAsFavourite: favourite)
                            chosen = nil
                            dismiss()
                        }
                    }
                }
            }
            .presentationDetents([.medium])
        }
    }
}

#if DEBUG
#Preview("Nutrition (sample data)") {
    NavigationStack { NutritionView() }.environment(AppModel.preview())
}

#Preview("Food search") {
    NavigationStack { FoodSearchView(slot: .lunch) }.environment(AppModel.preview())
}
#endif
