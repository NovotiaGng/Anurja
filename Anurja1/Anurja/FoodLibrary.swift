import Foundation

/// One entry of the food library. The list itself lives in
/// FoodLibraryData.swift. Keep the property order: that file uses the
/// memberwise initialiser.
struct FoodItem: Identifiable, Hashable, Codable {
    let id: String
    let name: String
    let category: String
    let serving: String
    let carbs: Double
    let fiber: Double
    let protein: Double
    let fat: Double
    let kcal: Double
    let gi: Double
    let group: String
    let allergens: [String]
    let keywords: [String]

    var mealFood: MealFood { MealFood(rawValue: group) ?? .somethingElse }

    func carbs(servings: Double) -> Int {
        Int((carbs * servings).rounded())
    }

    func isSafe(for profile: UserProfile) -> Bool {
        let other = profile.otherAllergy.lowercased().trimmingCharacters(in: .whitespaces)
        if !other.isEmpty, name.lowercased().contains(other) || keywords.contains(where: { $0.contains(other) }) {
            return false
        }
        return profile.allergenTags.isDisjoint(with: allergens)
    }
}

enum FoodLibrary {
    static var categories: [String] {
        var seen: [String] = []
        for item in all where !seen.contains(item.category) {
            seen.append(item.category)
        }
        return seen
    }

    static func item(id: String?) -> FoodItem? {
        guard let id else { return nil }
        return all.first { $0.id == id }
    }

    static func defaultItem(for food: MealFood) -> FoodItem {
        let id: String
        switch food {
        case .riceDal: id = "rice_dal"
        case .idliDosa: id = "idli"
        case .roti: id = "roti_sabzi"
        case .biryani: id = "veg_biryani"
        case .salad: id = "salad_curd"
        case .somethingElse: id = "khichdi"
        }
        return item(id: id) ?? all[0]
    }

    static func search(_ text: String, category: String?) -> [FoodItem] {
        let query = text.lowercased().trimmingCharacters(in: .whitespaces)
        return all.filter { item in
            if let category, item.category != category { return false }
            guard !query.isEmpty else { return true }
            return item.name.lowercased().contains(query) || item.keywords.contains { $0.contains(query) }
        }
    }
}
