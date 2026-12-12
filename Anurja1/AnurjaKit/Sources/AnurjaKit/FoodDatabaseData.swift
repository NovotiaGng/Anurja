// Food database, covering Indian foods first (spec 11.2). Nutrient values
// are approximate per serving (IFCT / USDA FoodData Central).

import Foundation

extension FoodDatabase {
    public static let all: [FoodItem] = [
        FoodItem(
            id: "rice_dal", name: "Rice & dal", category: "Rice dishes", serving: "1 plate", carbs: 70, fiber: 6,
            protein: 13, fat: 6, kcal: 400, allergens: [], keywords: ["rice", "dal", "lentil", "plate"]),
        FoodItem(
            id: "jeera_rice", name: "Jeera rice", category: "Rice dishes", serving: "1 bowl", carbs: 45, fiber: 1,
            protein: 4, fat: 5, kcal: 240, allergens: [], keywords: ["rice", "pilaf"]),
        FoodItem(
            id: "brown_rice_dal", name: "Brown rice & dal", category: "Rice dishes", serving: "1 plate", carbs: 62,
            fiber: 9, protein: 14, fat: 6, kcal: 380, allergens: [], keywords: ["brown rice"]),
        FoodItem(
            id: "curd_rice", name: "Curd rice", category: "Rice dishes", serving: "1 bowl", carbs: 48, fiber: 1,
            protein: 8, fat: 6, kcal: 280, allergens: ["dairy"], keywords: ["curd rice", "yogurt rice"]),
        FoodItem(
            id: "rajma_chawal", name: "Rajma chawal", category: "Rice dishes", serving: "1 plate", carbs: 78, fiber: 11,
            protein: 16, fat: 8, kcal: 450, allergens: [], keywords: ["kidney bean", "rajma"]),
        FoodItem(
            id: "khichdi", name: "Khichdi", category: "Rice dishes", serving: "1 bowl", carbs: 50, fiber: 5,
            protein: 11, fat: 6, kcal: 300, allergens: [], keywords: ["khichdi", "porridge"]),
        FoodItem(
            id: "veg_biryani", name: "Veg biryani", category: "Rice dishes", serving: "1 plate", carbs: 80, fiber: 4,
            protein: 9, fat: 14, kcal: 480, allergens: [], keywords: ["biryani", "pilaf", "fried rice"]),
        FoodItem(
            id: "chicken_biryani", name: "Chicken biryani", category: "Rice dishes", serving: "1 plate", carbs: 75,
            fiber: 3, protein: 28, fat: 18, kcal: 580, allergens: [], keywords: ["biryani", "chicken"]),
        FoodItem(
            id: "idli", name: "Idli with sambar", category: "Breakfast", serving: "3 idli", carbs: 48, fiber: 4,
            protein: 9, fat: 3, kcal: 260, allergens: [], keywords: ["idli", "dumpling"]),
        FoodItem(
            id: "plain_dosa", name: "Plain dosa", category: "Breakfast", serving: "1 dosa", carbs: 38, fiber: 2,
            protein: 5, fat: 7, kcal: 230, allergens: [], keywords: ["dosa", "crepe", "pancake"]),
        FoodItem(
            id: "masala_dosa", name: "Masala dosa", category: "Breakfast", serving: "1 dosa", carbs: 55, fiber: 4,
            protein: 7, fat: 14, kcal: 380, allergens: [], keywords: ["masala dosa", "crepe"]),
        FoodItem(
            id: "upma", name: "Upma", category: "Breakfast", serving: "1 bowl", carbs: 40, fiber: 3, protein: 6, fat: 8,
            kcal: 260, allergens: ["gluten"], keywords: ["upma", "semolina"]),
        FoodItem(
            id: "poha", name: "Poha", category: "Breakfast", serving: "1 bowl", carbs: 45, fiber: 2, protein: 5, fat: 8,
            kcal: 270, allergens: ["peanut"], keywords: ["poha", "flattened rice"]),
        FoodItem(
            id: "oats", name: "Masala oats", category: "Breakfast", serving: "1 bowl", carbs: 32, fiber: 5, protein: 7,
            fat: 5, kcal: 200, allergens: ["gluten"], keywords: ["oatmeal", "oats", "porridge"]),
        FoodItem(
            id: "besan_chilla", name: "Besan chilla", category: "Breakfast", serving: "2 chilla", carbs: 24, fiber: 5,
            protein: 11, fat: 7, kcal: 210, allergens: [], keywords: ["chilla", "pancake", "omelette"]),
        FoodItem(
            id: "moong_chilla", name: "Moong dal chilla", category: "Breakfast", serving: "2 chilla", carbs: 22,
            fiber: 5, protein: 12, fat: 5, kcal: 190, allergens: [], keywords: ["moong", "pancake"]),
        FoodItem(
            id: "aloo_paratha", name: "Aloo paratha", category: "Breakfast", serving: "1 paratha", carbs: 45, fiber: 4,
            protein: 6, fat: 12, kcal: 310, allergens: ["gluten"], keywords: ["paratha", "flatbread"]),
        FoodItem(
            id: "egg_omelette", name: "Egg omelette & toast", category: "Breakfast", serving: "2 eggs, 1 toast",
            carbs: 15, fiber: 1, protein: 15, fat: 14, kcal: 250, allergens: ["egg", "gluten"],
            keywords: ["omelette", "egg", "toast"]),
        FoodItem(
            id: "roti_sabzi", name: "Roti & sabzi", category: "Breads", serving: "2 roti + sabzi", carbs: 50, fiber: 8,
            protein: 10, fat: 8, kcal: 330, allergens: ["gluten"],
            keywords: ["chapati", "roti", "flatbread", "vegetable"]),
        FoodItem(
            id: "multigrain_roti", name: "Multigrain roti & sabzi", category: "Breads", serving: "2 roti + sabzi",
            carbs: 44, fiber: 10, protein: 11, fat: 8, kcal: 310, allergens: ["gluten"],
            keywords: ["multigrain", "chapati"]),
        FoodItem(
            id: "bajra_roti", name: "Bajra roti & sabzi", category: "Breads", serving: "2 roti + sabzi", carbs: 46,
            fiber: 9, protein: 10, fat: 9, kcal: 320, allergens: [], keywords: ["bajra", "millet"]),
        FoodItem(
            id: "roti_dal", name: "Roti & dal", category: "Breads", serving: "2 roti + dal", carbs: 55, fiber: 9,
            protein: 15, fat: 7, kcal: 350, allergens: ["gluten"], keywords: ["roti", "dal"]),
        FoodItem(
            id: "naan_paneer", name: "Naan & paneer curry", category: "Breads", serving: "1 naan + curry", carbs: 60,
            fiber: 3, protein: 20, fat: 24, kcal: 560, allergens: ["gluten", "dairy"],
            keywords: ["naan", "paneer", "curry"]),
        FoodItem(
            id: "chole_bhature", name: "Chole bhature", category: "Breads", serving: "2 bhature", carbs: 85, fiber: 9,
            protein: 16, fat: 30, kcal: 680, allergens: ["gluten"], keywords: ["chole", "chickpea", "fried bread"]),
        FoodItem(
            id: "puri_aloo", name: "Puri aloo", category: "Breads", serving: "3 puri", carbs: 60, fiber: 4, protein: 8,
            fat: 22, kcal: 480, allergens: ["gluten"], keywords: ["puri", "fried bread", "potato"]),
        FoodItem(
            id: "dal_tadka", name: "Dal tadka (bowl)", category: "Dal & curries", serving: "1 bowl", carbs: 25,
            fiber: 7, protein: 11, fat: 6, kcal: 190, allergens: [], keywords: ["dal", "lentil soup", "soup"]),
        FoodItem(
            id: "chana_masala", name: "Chana masala", category: "Dal & curries", serving: "1 bowl", carbs: 35,
            fiber: 10, protein: 12, fat: 8, kcal: 260, allergens: [], keywords: ["chickpea", "chana", "curry"]),
        FoodItem(
            id: "palak_paneer", name: "Palak paneer", category: "Dal & curries", serving: "1 bowl", carbs: 10, fiber: 3,
            protein: 14, fat: 18, kcal: 250, allergens: ["dairy"], keywords: ["spinach", "paneer"]),
        FoodItem(
            id: "chicken_curry", name: "Chicken curry", category: "Dal & curries", serving: "1 bowl", carbs: 8,
            fiber: 2, protein: 26, fat: 16, kcal: 280, allergens: [], keywords: ["chicken", "curry", "meat"]),
        FoodItem(
            id: "fish_curry", name: "Fish curry", category: "Dal & curries", serving: "1 bowl", carbs: 7, fiber: 1,
            protein: 24, fat: 12, kcal: 230, allergens: ["seafood"], keywords: ["fish", "seafood"]),
        FoodItem(
            id: "sambar", name: "Sambar (bowl)", category: "Dal & curries", serving: "1 bowl", carbs: 18, fiber: 6,
            protein: 7, fat: 4, kcal: 140, allergens: [], keywords: ["sambar", "soup"]),
        FoodItem(
            id: "salad_curd", name: "Salad & curd", category: "Salads", serving: "1 bowl", carbs: 14, fiber: 5,
            protein: 9, fat: 5, kcal: 140, allergens: ["dairy"], keywords: ["salad", "yogurt", "cucumber"]),
        FoodItem(
            id: "sprouts_salad", name: "Sprouts salad", category: "Salads", serving: "1 bowl", carbs: 20, fiber: 7,
            protein: 10, fat: 2, kcal: 140, allergens: [], keywords: ["sprouts", "salad", "bean"]),
        FoodItem(
            id: "kachumber", name: "Kachumber salad", category: "Salads", serving: "1 bowl", carbs: 9, fiber: 3,
            protein: 2, fat: 1, kcal: 50, allergens: [], keywords: ["salad", "tomato", "cucumber", "onion"]),
        FoodItem(
            id: "raita", name: "Raita", category: "Salads", serving: "1 bowl", carbs: 8, fiber: 1, protein: 5, fat: 4,
            kcal: 90, allergens: ["dairy"], keywords: ["raita", "yogurt"]),
        FoodItem(
            id: "roasted_chana", name: "Roasted chana", category: "Snacks", serving: "30 g", carbs: 17, fiber: 5,
            protein: 7, fat: 2, kcal: 120, allergens: [], keywords: ["chickpea", "roasted"]),
        FoodItem(
            id: "almonds", name: "Almonds", category: "Snacks", serving: "10 pieces", carbs: 3, fiber: 2, protein: 3,
            fat: 7, kcal: 80, allergens: ["nuts"], keywords: ["almond", "nut"]),
        FoodItem(
            id: "peanuts", name: "Roasted peanuts", category: "Snacks", serving: "30 g", carbs: 5, fiber: 3, protein: 8,
            fat: 14, kcal: 170, allergens: ["peanut"], keywords: ["peanut", "groundnut"]),
        FoodItem(
            id: "makhana", name: "Roasted makhana", category: "Snacks", serving: "1 cup", carbs: 20, fiber: 2,
            protein: 3, fat: 3, kcal: 110, allergens: [], keywords: ["makhana", "fox nut", "popcorn"]),
        FoodItem(
            id: "sprouts_chaat", name: "Sprouts chaat", category: "Snacks", serving: "1 bowl", carbs: 18, fiber: 6,
            protein: 9, fat: 2, kcal: 130, allergens: [], keywords: ["chaat", "sprouts"]),
        FoodItem(
            id: "paneer_tikka", name: "Paneer tikka", category: "Snacks", serving: "6 pieces", carbs: 6, fiber: 1,
            protein: 16, fat: 16, kcal: 230, allergens: ["dairy"], keywords: ["paneer", "tikka", "cheese"]),
        FoodItem(
            id: "boiled_egg", name: "Boiled eggs", category: "Snacks", serving: "2 eggs", carbs: 1, fiber: 0,
            protein: 12, fat: 10, kcal: 150, allergens: ["egg"], keywords: ["egg", "boiled egg"]),
        FoodItem(
            id: "samosa", name: "Samosa", category: "Snacks", serving: "1 piece", carbs: 30, fiber: 2, protein: 4,
            fat: 14, kcal: 260, allergens: ["gluten"], keywords: ["samosa", "fritter", "pastry"]),
        FoodItem(
            id: "pakora", name: "Pakora", category: "Snacks", serving: "5 pieces", carbs: 22, fiber: 3, protein: 6,
            fat: 15, kcal: 240, allergens: [], keywords: ["pakora", "fritter"]),
        FoodItem(
            id: "biscuits", name: "Biscuits", category: "Snacks", serving: "4 biscuits", carbs: 28, fiber: 1,
            protein: 3, fat: 8, kcal: 190, allergens: ["gluten"], keywords: ["biscuit", "cookie", "cracker"]),
        FoodItem(
            id: "apple", name: "Apple", category: "Fruits", serving: "1 medium", carbs: 25, fiber: 4, protein: 0,
            fat: 0, kcal: 95, allergens: [], keywords: ["apple", "fruit"]),
        FoodItem(
            id: "guava", name: "Guava", category: "Fruits", serving: "1 medium", carbs: 14, fiber: 5, protein: 3,
            fat: 1, kcal: 70, allergens: [], keywords: ["guava", "fruit"]),
        FoodItem(
            id: "papaya", name: "Papaya", category: "Fruits", serving: "1 cup", carbs: 16, fiber: 3, protein: 1, fat: 0,
            kcal: 62, allergens: [], keywords: ["papaya", "fruit"]),
        FoodItem(
            id: "banana", name: "Banana", category: "Fruits", serving: "1 medium", carbs: 27, fiber: 3, protein: 1,
            fat: 0, kcal: 105, allergens: [], keywords: ["banana", "fruit"]),
        FoodItem(
            id: "mango", name: "Mango", category: "Fruits", serving: "1 cup", carbs: 25, fiber: 3, protein: 1, fat: 1,
            kcal: 100, allergens: [], keywords: ["mango", "fruit"]),
        FoodItem(
            id: "orange", name: "Orange", category: "Fruits", serving: "1 medium", carbs: 15, fiber: 3, protein: 1,
            fat: 0, kcal: 62, allergens: [], keywords: ["orange", "citrus", "fruit"]),
        FoodItem(
            id: "masala_chai", name: "Masala chai with sugar", category: "Drinks", serving: "1 cup", carbs: 14,
            fiber: 0, protein: 3, fat: 3, kcal: 95, allergens: ["dairy"], keywords: ["tea", "chai", "cup"]),
        FoodItem(
            id: "buttermilk", name: "Buttermilk (chaas)", category: "Drinks", serving: "1 glass", carbs: 6, fiber: 0,
            protein: 4, fat: 2, kcal: 60, allergens: ["dairy"], keywords: ["buttermilk", "lassi", "milk"]),
        FoodItem(
            id: "mango_lassi", name: "Sweet lassi", category: "Drinks", serving: "1 glass", carbs: 40, fiber: 0,
            protein: 7, fat: 6, kcal: 240, allergens: ["dairy"], keywords: ["lassi", "smoothie"]),
        FoodItem(
            id: "fruit_juice", name: "Packaged fruit juice", category: "Drinks", serving: "1 glass", carbs: 30,
            fiber: 0, protein: 0, fat: 0, kcal: 120, allergens: [], keywords: ["juice"]),
        FoodItem(
            id: "gulab_jamun", name: "Gulab jamun", category: "Sweets", serving: "2 pieces", carbs: 45, fiber: 0,
            protein: 4, fat: 12, kcal: 300, allergens: ["dairy", "gluten"],
            keywords: ["sweet", "dessert", "gulab jamun"]),
        FoodItem(
            id: "kheer", name: "Kheer", category: "Sweets", serving: "1 bowl", carbs: 38, fiber: 0, protein: 7, fat: 8,
            kcal: 250, allergens: ["dairy", "nuts"], keywords: ["pudding", "kheer", "dessert"]),
        FoodItem(
            id: "pizza", name: "Pizza slice", category: "Other", serving: "2 slices", carbs: 60, fiber: 4, protein: 20,
            fat: 20, kcal: 540, allergens: ["gluten", "dairy"], keywords: ["pizza"]),
        FoodItem(
            id: "burger", name: "Burger", category: "Other", serving: "1 burger", carbs: 45, fiber: 3, protein: 18,
            fat: 18, kcal: 420, allergens: ["gluten"], keywords: ["burger", "hamburger", "cheeseburger", "sandwich"]),
        FoodItem(
            id: "veg_sandwich", name: "Veg sandwich", category: "Other", serving: "1 sandwich", carbs: 35, fiber: 4,
            protein: 8, fat: 8, kcal: 250, allergens: ["gluten"], keywords: ["sandwich", "bread", "toast"]),
        FoodItem(
            id: "noodles", name: "Veg noodles", category: "Other", serving: "1 plate", carbs: 65, fiber: 3, protein: 9,
            fat: 14, kcal: 420, allergens: ["gluten", "soy"], keywords: ["noodle", "spaghetti", "pasta", "carbonara"]),
        FoodItem(
            id: "pancakes", name: "Pancakes", category: "Breakfast", serving: "2 pancakes", carbs: 44, fiber: 1.5,
            protein: 8, fat: 10, kcal: 300, allergens: ["gluten", "egg", "dairy"], keywords: ["pancake", "hotcake"]),
        FoodItem(
            id: "waffle", name: "Waffle", category: "Breakfast", serving: "1 waffle", carbs: 33, fiber: 1, protein: 6,
            fat: 11, kcal: 250, allergens: ["gluten", "egg", "dairy"], keywords: ["waffle"]),
        FoodItem(
            id: "croissant", name: "Croissant", category: "Bakery", serving: "1 croissant", carbs: 26, fiber: 1.5,
            protein: 5, fat: 12, kcal: 230, allergens: ["gluten", "dairy", "egg"], keywords: ["croissant", "pastry"]),
        FoodItem(
            id: "bagel", name: "Bagel", category: "Bakery", serving: "1 bagel", carbs: 56, fiber: 2.5, protein: 11,
            fat: 1.5, kcal: 280, allergens: ["gluten"], keywords: ["bagel"]),
        FoodItem(
            id: "muffin", name: "Muffin", category: "Bakery", serving: "1 muffin", carbs: 55, fiber: 1.5, protein: 6,
            fat: 16, kcal: 380, allergens: ["gluten", "egg", "dairy"], keywords: ["muffin", "cupcake"]),
        FoodItem(
            id: "doughnut", name: "Doughnut", category: "Bakery", serving: "1 doughnut", carbs: 31, fiber: 1,
            protein: 3, fat: 14, kcal: 260, allergens: ["gluten", "egg", "dairy"], keywords: ["doughnut", "donut"]),
        FoodItem(
            id: "cake", name: "Cake slice", category: "Sweets", serving: "1 slice", carbs: 45, fiber: 1, protein: 4,
            fat: 14, kcal: 320, allergens: ["gluten", "egg", "dairy"], keywords: ["cake", "pastry"]),
        FoodItem(
            id: "ice_cream", name: "Ice cream", category: "Sweets", serving: "1 scoop", carbs: 16, fiber: 0.5,
            protein: 2.5, fat: 7, kcal: 140, allergens: ["dairy"], keywords: ["ice cream", "gelato"]),
        FoodItem(
            id: "strawberries", name: "Strawberries", category: "Fruits", serving: "1 cup", carbs: 12, fiber: 3,
            protein: 1, fat: 0.5, kcal: 48, allergens: [], keywords: ["strawberry", "berries", "fruit"]),
        FoodItem(
            id: "watermelon", name: "Watermelon", category: "Fruits", serving: "1 cup", carbs: 11, fiber: 0.6,
            protein: 1, fat: 0.2, kcal: 46, allergens: [], keywords: ["watermelon", "fruit"]),
        FoodItem(
            id: "grapes", name: "Grapes", category: "Fruits", serving: "1 cup", carbs: 27, fiber: 1.4, protein: 1,
            fat: 0.3, kcal: 104, allergens: [], keywords: ["grape", "fruit"]),
        FoodItem(
            id: "black_coffee", name: "Black coffee", category: "Drinks", serving: "1 cup", carbs: 0, fiber: 0,
            protein: 0.3, fat: 0, kcal: 2, allergens: [], keywords: ["coffee", "americano", "espresso"]),
        FoodItem(
            id: "cappuccino", name: "Cappuccino / latte", category: "Drinks", serving: "1 cup", carbs: 10, fiber: 0,
            protein: 6, fat: 6, kcal: 120, allergens: ["dairy"], keywords: ["cappuccino", "latte", "coffee"]),
        FoodItem(
            id: "veg_soup", name: "Vegetable soup", category: "Other", serving: "1 bowl", carbs: 15, fiber: 3,
            protein: 4, fat: 3, kcal: 100, allergens: [], keywords: ["soup", "broth"]),
        FoodItem(
            id: "hot_dog", name: "Hot dog", category: "Other", serving: "1 hot dog", carbs: 24, fiber: 1, protein: 10,
            fat: 15, kcal: 290, allergens: ["gluten"], keywords: ["hot dog", "sausage"]),
        FoodItem(
            id: "french_fries", name: "French fries", category: "Snacks", serving: "1 medium portion", carbs: 48,
            fiber: 4, protein: 4, fat: 17, kcal: 365, allergens: [], keywords: ["fries", "chips", "french fries"]),
        FoodItem(
            id: "burrito", name: "Bean & rice burrito", category: "Mexican", serving: "1 burrito", carbs: 70, fiber: 9,
            protein: 18, fat: 14, kcal: 480, allergens: ["gluten", "dairy"], keywords: ["burrito", "wrap", "mexican"]),
        FoodItem(
            id: "guacamole", name: "Guacamole & tortilla chips", category: "Mexican", serving: "1/4 cup + 10 chips",
            carbs: 22, fiber: 5, protein: 3, fat: 15, kcal: 230, allergens: [],
            keywords: ["guacamole", "nachos", "avocado", "mexican"])
    ]
}
