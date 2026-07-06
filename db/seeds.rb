# This file should ensure the existence of records required to run the application in every environment (production,
# development, test). The code here should be idempotent so that it can be executed at any point in every environment.
# The data can then be loaded with the bin/rails db:seed command (or created alongside the database with db:setup).

puts "Seeding database..."

# =============================================================================
# Default Household
# =============================================================================
puts "Creating default household..."
default_household = Household.find_or_create_by!(name: "My Household")

# =============================================================================
# Tags
# =============================================================================
puts "Creating tags..."

tags_data = {
  cuisine: %w[
    American
    Italian
    Mexican
    Chinese
    Japanese
    Thai
    Indian
    French
    Greek
    Mediterranean
    Korean
    Vietnamese
    Spanish
    Middle\ Eastern
    Caribbean
  ],
  dietary: %w[
    vegetarian
    vegan
    gluten-free
    dairy-free
    nut-free
    low-carb
    keto
    paleo
    whole30
    pescatarian
  ],
  effort: [
    "15-minutes-or-less",
    "30-minutes-or-less",
    "quick",
    "weeknight",
    "weekend-project",
    "batch-cook",
    "one-pot",
    "minimal-dishes",
    "one-handed",
    "freezer-friendly"
  ],
  meal_type: %w[
    breakfast
    lunch
    dinner
    snack
    dessert
    appetizer
    side
    main
    salad
    soup
    sandwich
  ],
  method: %w[
    grilled
    baked
    roasted
    fried
    sauteed
    steamed
    slow-cooker
    instant-pot
    air-fryer
    no-cook
    stovetop
  ],
  season: %w[
    spring
    summer
    fall
    winter
    year-round
  ],
  occasion: %w[
    holiday
    party
    potluck
    date-night
    meal-prep
    comfort-food
    healthy
    indulgent
    kid-friendly
  ]
}

tags_data.each do |category, names|
  names.each do |name|
    Tag.find_or_create_by!(name: name, category: category.to_s)
  end
end

puts "  Created #{Tag.count} tags"

# =============================================================================
# Ingredients
# =============================================================================
puts "Creating ingredients..."

ingredients_data = [
  # Produce
  { name: "onion", category: "produce", default_unit: "medium", shelf_life_days: 30, pantry_staple: true },
  { name: "garlic", category: "produce", default_unit: "clove", shelf_life_days: 21, pantry_staple: true },
  { name: "carrot", category: "produce", default_unit: "medium", shelf_life_days: 21 },
  { name: "celery", category: "produce", default_unit: "stalk", shelf_life_days: 14 },
  { name: "potato", category: "produce", default_unit: "medium", shelf_life_days: 21 },
  { name: "tomato", category: "produce", default_unit: "medium", shelf_life_days: 7 },
  { name: "bell pepper", category: "produce", default_unit: "medium", shelf_life_days: 10 },
  { name: "broccoli", category: "produce", default_unit: "cup", shelf_life_days: 7 },
  { name: "spinach", category: "produce", default_unit: "cup", shelf_life_days: 5 },
  { name: "lettuce", category: "produce", default_unit: "head", shelf_life_days: 7 },
  { name: "cucumber", category: "produce", default_unit: "medium", shelf_life_days: 7 },
  { name: "zucchini", category: "produce", default_unit: "medium", shelf_life_days: 7 },
  { name: "mushroom", category: "produce", default_unit: "cup", shelf_life_days: 7 },
  { name: "avocado", category: "produce", default_unit: "medium", shelf_life_days: 5 },
  { name: "lemon", category: "produce", default_unit: "medium", shelf_life_days: 21, pantry_staple: true },
  { name: "lime", category: "produce", default_unit: "medium", shelf_life_days: 21 },
  { name: "ginger", category: "produce", default_unit: "inch", shelf_life_days: 21 },
  { name: "green onion", category: "produce", default_unit: "stalk", shelf_life_days: 7 },
  { name: "jalapeño", category: "produce", default_unit: "medium", shelf_life_days: 14 },
  { name: "cilantro", category: "produce", default_unit: "bunch", shelf_life_days: 7 },
  { name: "parsley", category: "produce", default_unit: "bunch", shelf_life_days: 7 },
  { name: "basil", category: "produce", default_unit: "bunch", shelf_life_days: 5 },
  { name: "sweet potato", category: "produce", default_unit: "medium", shelf_life_days: 21 },
  { name: "corn", category: "produce", default_unit: "ear", shelf_life_days: 5 },
  { name: "asparagus", category: "produce", default_unit: "bunch", shelf_life_days: 5 },
  { name: "green beans", category: "produce", default_unit: "cup", shelf_life_days: 7 },
  { name: "cabbage", category: "produce", default_unit: "head", shelf_life_days: 14 },
  { name: "cauliflower", category: "produce", default_unit: "head", shelf_life_days: 7 },
  { name: "kale", category: "produce", default_unit: "bunch", shelf_life_days: 7 },

  # Protein
  { name: "chicken breast", category: "protein", default_unit: "lb", shelf_life_days: 3 },
  { name: "chicken thigh", category: "protein", default_unit: "lb", shelf_life_days: 3 },
  { name: "ground beef", category: "protein", default_unit: "lb", shelf_life_days: 2 },
  { name: "ground turkey", category: "protein", default_unit: "lb", shelf_life_days: 2 },
  { name: "pork chop", category: "protein", default_unit: "piece", shelf_life_days: 3 },
  { name: "pork tenderloin", category: "protein", default_unit: "lb", shelf_life_days: 3 },
  { name: "bacon", category: "protein", default_unit: "slice", shelf_life_days: 7 },
  { name: "sausage", category: "protein", default_unit: "link", shelf_life_days: 3 },
  { name: "salmon", category: "protein", default_unit: "fillet", shelf_life_days: 2 },
  { name: "shrimp", category: "protein", default_unit: "lb", shelf_life_days: 2 },
  { name: "tilapia", category: "protein", default_unit: "fillet", shelf_life_days: 2 },
  { name: "tuna", category: "protein", default_unit: "can", shelf_life_days: 730 },
  { name: "steak", category: "protein", default_unit: "piece", shelf_life_days: 3 },
  { name: "egg", category: "protein", default_unit: "large", shelf_life_days: 35, pantry_staple: true },
  { name: "tofu", category: "protein", default_unit: "block", shelf_life_days: 7 },

  # Dairy
  { name: "milk", category: "dairy", default_unit: "cup", shelf_life_days: 7 },
  { name: "butter", category: "dairy", default_unit: "tbsp", shelf_life_days: 30, pantry_staple: true },
  { name: "cheddar cheese", category: "dairy", default_unit: "cup", shelf_life_days: 28 },
  { name: "mozzarella cheese", category: "dairy", default_unit: "cup", shelf_life_days: 21 },
  { name: "parmesan cheese", category: "dairy", default_unit: "cup", shelf_life_days: 42, pantry_staple: true },
  { name: "cream cheese", category: "dairy", default_unit: "oz", shelf_life_days: 14 },
  { name: "sour cream", category: "dairy", default_unit: "cup", shelf_life_days: 14 },
  { name: "heavy cream", category: "dairy", default_unit: "cup", shelf_life_days: 14 },
  { name: "Greek yogurt", category: "dairy", default_unit: "cup", shelf_life_days: 14 },
  { name: "feta cheese", category: "dairy", default_unit: "cup", shelf_life_days: 21 },

  # Pantry
  { name: "olive oil", category: "pantry", default_unit: "tbsp", shelf_life_days: 730, pantry_staple: true },
  { name: "vegetable oil", category: "pantry", default_unit: "tbsp", shelf_life_days: 730, pantry_staple: true },
  { name: "flour", category: "pantry", default_unit: "cup", shelf_life_days: 365, pantry_staple: true },
  { name: "sugar", category: "pantry", default_unit: "cup", shelf_life_days: 730, pantry_staple: true },
  { name: "brown sugar", category: "pantry", default_unit: "cup", shelf_life_days: 730, pantry_staple: true },
  { name: "rice", category: "pantry", default_unit: "cup", shelf_life_days: 730, pantry_staple: true },
  { name: "pasta", category: "pantry", default_unit: "oz", shelf_life_days: 730, pantry_staple: true },
  { name: "bread crumbs", category: "pantry", default_unit: "cup", shelf_life_days: 180 },
  { name: "chicken broth", category: "pantry", default_unit: "cup", shelf_life_days: 365, pantry_staple: true },
  { name: "beef broth", category: "pantry", default_unit: "cup", shelf_life_days: 365 },
  { name: "vegetable broth", category: "pantry", default_unit: "cup", shelf_life_days: 365 },
  { name: "soy sauce", category: "pantry", default_unit: "tbsp", shelf_life_days: 1095, pantry_staple: true },
  { name: "vinegar", category: "pantry", default_unit: "tbsp", shelf_life_days: 1825, pantry_staple: true },
  { name: "balsamic vinegar", category: "pantry", default_unit: "tbsp", shelf_life_days: 1095 },
  { name: "honey", category: "pantry", default_unit: "tbsp", shelf_life_days: 1825, pantry_staple: true },
  { name: "maple syrup", category: "pantry", default_unit: "tbsp", shelf_life_days: 365 },
  { name: "peanut butter", category: "pantry", default_unit: "tbsp", shelf_life_days: 180 },
  { name: "hot sauce", category: "pantry", default_unit: "tsp", shelf_life_days: 1095 },
  { name: "Worcestershire sauce", category: "pantry", default_unit: "tbsp", shelf_life_days: 1095 },
  { name: "Dijon mustard", category: "pantry", default_unit: "tbsp", shelf_life_days: 365 },
  { name: "mayonnaise", category: "pantry", default_unit: "tbsp", shelf_life_days: 60 },
  { name: "ketchup", category: "pantry", default_unit: "tbsp", shelf_life_days: 180 },

  # Canned goods
  { name: "diced tomatoes", category: "canned", default_unit: "can", shelf_life_days: 730, pantry_staple: true },
  { name: "tomato paste", category: "canned", default_unit: "tbsp", shelf_life_days: 730, pantry_staple: true },
  { name: "tomato sauce", category: "canned", default_unit: "can", shelf_life_days: 730 },
  { name: "black beans", category: "canned", default_unit: "can", shelf_life_days: 730, pantry_staple: true },
  { name: "kidney beans", category: "canned", default_unit: "can", shelf_life_days: 730 },
  { name: "chickpeas", category: "canned", default_unit: "can", shelf_life_days: 730 },
  { name: "coconut milk", category: "canned", default_unit: "can", shelf_life_days: 730 },
  { name: "corn", category: "canned", default_unit: "can", shelf_life_days: 730 },

  # Spices
  { name: "salt", category: "spices", default_unit: "tsp", shelf_life_days: 1825, pantry_staple: true },
  { name: "black pepper", category: "spices", default_unit: "tsp", shelf_life_days: 730, pantry_staple: true },
  { name: "garlic powder", category: "spices", default_unit: "tsp", shelf_life_days: 730, pantry_staple: true },
  { name: "onion powder", category: "spices", default_unit: "tsp", shelf_life_days: 730, pantry_staple: true },
  { name: "paprika", category: "spices", default_unit: "tsp", shelf_life_days: 730, pantry_staple: true },
  { name: "cumin", category: "spices", default_unit: "tsp", shelf_life_days: 730, pantry_staple: true },
  { name: "chili powder", category: "spices", default_unit: "tsp", shelf_life_days: 730, pantry_staple: true },
  { name: "oregano", category: "spices", default_unit: "tsp", shelf_life_days: 730, pantry_staple: true },
  { name: "basil (dried)", category: "spices", default_unit: "tsp", shelf_life_days: 730 },
  { name: "thyme", category: "spices", default_unit: "tsp", shelf_life_days: 730 },
  { name: "rosemary", category: "spices", default_unit: "tsp", shelf_life_days: 730 },
  { name: "cinnamon", category: "spices", default_unit: "tsp", shelf_life_days: 730, pantry_staple: true },
  { name: "nutmeg", category: "spices", default_unit: "tsp", shelf_life_days: 730 },
  { name: "cayenne pepper", category: "spices", default_unit: "tsp", shelf_life_days: 730 },
  { name: "Italian seasoning", category: "spices", default_unit: "tsp", shelf_life_days: 730, pantry_staple: true },
  { name: "bay leaf", category: "spices", default_unit: "leaf", shelf_life_days: 730 },
  { name: "red pepper flakes", category: "spices", default_unit: "tsp", shelf_life_days: 730 },
  { name: "curry powder", category: "spices", default_unit: "tsp", shelf_life_days: 730 },
  { name: "turmeric", category: "spices", default_unit: "tsp", shelf_life_days: 730 },
  { name: "coriander", category: "spices", default_unit: "tsp", shelf_life_days: 730 },

  # Grains
  { name: "bread", category: "grains", default_unit: "slice", shelf_life_days: 7 },
  { name: "tortilla", category: "grains", default_unit: "piece", shelf_life_days: 14 },
  { name: "quinoa", category: "grains", default_unit: "cup", shelf_life_days: 365 },
  { name: "oats", category: "grains", default_unit: "cup", shelf_life_days: 365 },
  { name: "couscous", category: "grains", default_unit: "cup", shelf_life_days: 365 },
  { name: "brown rice", category: "grains", default_unit: "cup", shelf_life_days: 180 },

  # Frozen
  { name: "frozen peas", category: "frozen", default_unit: "cup", shelf_life_days: 365 },
  { name: "frozen corn", category: "frozen", default_unit: "cup", shelf_life_days: 365 },
  { name: "frozen broccoli", category: "frozen", default_unit: "cup", shelf_life_days: 365 },
  { name: "frozen spinach", category: "frozen", default_unit: "cup", shelf_life_days: 365 },
  { name: "frozen mixed vegetables", category: "frozen", default_unit: "cup", shelf_life_days: 365 },

  # Oils
  { name: "sesame oil", category: "oils", default_unit: "tsp", shelf_life_days: 365 },
  { name: "coconut oil", category: "oils", default_unit: "tbsp", shelf_life_days: 730 },
  { name: "avocado oil", category: "oils", default_unit: "tbsp", shelf_life_days: 365 },

  # Condiments
  { name: "fish sauce", category: "condiments", default_unit: "tbsp", shelf_life_days: 1095 },
  { name: "oyster sauce", category: "condiments", default_unit: "tbsp", shelf_life_days: 365 },
  { name: "hoisin sauce", category: "condiments", default_unit: "tbsp", shelf_life_days: 365 },
  { name: "sriracha", category: "condiments", default_unit: "tsp", shelf_life_days: 730 },
  { name: "salsa", category: "condiments", default_unit: "cup", shelf_life_days: 14 },
  { name: "ranch dressing", category: "condiments", default_unit: "tbsp", shelf_life_days: 60 },
  { name: "Italian dressing", category: "condiments", default_unit: "tbsp", shelf_life_days: 90 }
]

ingredients_data.each do |attrs|
  Ingredient.find_or_create_by!(name: attrs[:name]) do |ingredient|
    ingredient.category = attrs[:category]
    ingredient.default_unit = attrs[:default_unit]
    ingredient.shelf_life_days = attrs[:shelf_life_days]
    ingredient.pantry_staple = attrs[:pantry_staple] || false
  end
end

puts "  Created #{Ingredient.count} ingredients"
puts "  #{Ingredient.pantry_staples.count} are pantry staples"

puts "Seeding complete!"
