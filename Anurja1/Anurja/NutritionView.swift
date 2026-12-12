import AnurjaKit
import SwiftUI

/// Nutrition and hydration (spec 11). Targets are general guidance.
struct NutritionView: View {
    @Environment(AppModel.self) private var model
    @State private var adding: MealSlot?

    var body: some View {
        let today = model.meals(on: Date())
        List {
            Section {
                TargetsSummary(meals: today, targets: model.targets)
            } footer: {
                Text("General guidance based on your body and goal, not a medical prescription. A dietitian can tailor it to you.")
            }
            Section("Water") {
                HydrationCard().listRowInsets(EdgeInsets()).listRowBackground(Color.clear)
            }
            ForEach(MealSlot.allCases) { slot in
                let entries = today.filter { $0.slot == slot }
                Section(slot.label) {
                    ForEach(entries) { meal in
                        HStack {
                            VStack(alignment: .leading) {
                                Text(meal.name)
                                Text("\(meal.servings.formatted()) × serving").font(.caption).foregroundStyle(Color.muted)
                            }
                            Spacer()
                            Text("\(Int(meal.kcal)) kcal · \(Int(meal.protein)) g protein").font(.caption).monospacedDigit()
                        }
                    }
                    .onDelete { offsets in
                        for index in offsets { model.deleteMeal(entries[index]) }
                    }
                    Button { adding = slot } label: { Label("Add food", systemImage: "plus") }
                }
            }
        }
        .navigationTitle("Nutrition")
        .sheet(item: $adding) { slot in
            NavigationStack { FoodSearchView(slot: slot) }
        }
    }
}

struct TargetsSummary: View {
    var meals: [MealEntry]
    var targets: NutritionTargets?

    var body: some View {
        let kcal = Int(meals.reduce(0) { $0 + $1.kcal })
        let protein = Int(meals.reduce(0) { $0 + $1.protein })
        VStack(alignment: .leading, spacing: 10) {
            row(title: "Energy", value: kcal, range: targets?.kcal, unit: "kcal")
            row(title: "Protein", value: protein, range: targets?.proteinGrams, unit: "g")
            if targets?.kcal == nil {
                Text("Add your height, weight and year of birth in More, then Profile, to see energy and protein ranges.")
                    .font(.footnote).foregroundStyle(Color.muted)
            }
        }
    }

    private func row(title: LocalizedStringKey, value: Int, range: ClosedRange<Int>?, unit: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(title).font(.headline)
                Spacer()
                if let range {
                    Text("\(value) of \(range.lowerBound)–\(range.upperBound) \(unit)").font(.subheadline).monospacedDigit()
                } else {
                    Text("\(value) \(unit)").font(.subheadline).monospacedDigit()
                }
            }
            if let range {
                ProgressView(value: Double(min(value, range.upperBound)), total: Double(range.upperBound))
                    .tint(range.contains(value) ? Color.forest : Color.terracotta)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

struct FoodSearchView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    var slot: MealSlot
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
                            copy.date = Date()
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
                Button { chosen = food } label: {
                    VStack(alignment: .leading) {
                        Text(food.name).foregroundStyle(Color.ink)
                        Text("\(food.serving) · \(Int(food.kcal)) kcal · \(food.protein.formatted()) g protein").font(.caption).foregroundStyle(Color.muted)
                        if !food.allergens.isEmpty {
                            Text("Contains \(food.allergens.formatted(.list(type: .and)))").font(.caption2).foregroundStyle(Color.maroon)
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
                        Stepper(value: $servings, in: 0.5...10, step: 0.5) { Text("\(servings.formatted()) × \(food.serving)") }
                        LabeledContent("Energy", value: "\(Int(food.kcal * servings)) kcal")
                        LabeledContent("Protein", value: "\((food.protein * servings).formatted(.number.precision(.fractionLength(0...1)))) g")
                        LabeledContent("Carbohydrate", value: "\((food.carbs * servings).formatted(.number.precision(.fractionLength(0...1)))) g")
                        LabeledContent("Fat", value: "\((food.fat * servings).formatted(.number.precision(.fractionLength(0...1)))) g")
                        Toggle("Save as a favourite", isOn: $favourite)
                    }
                }
                .navigationTitle("Add food")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Add") {
                            model.add(MealEntry(food: food, servings: servings, slot: slot, date: Date()), saveAsFavourite: favourite)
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
