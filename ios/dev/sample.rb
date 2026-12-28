# An invented kitchen for the simulator (bin/sim): a few recipes, this week
# half planned, a shopping list part-way through, a conversation, a capture
# that failed, and a key for the app. Run again to put it all back as it began.
#
#   DATABASE_URL=postgresql:///mise_ios_development KEY_FILE=tmp/ios-sim/key bin/rails runner ios/dev/sample.rb
abort "sample.rb is for a development database" unless Rails.env.development?

load Rails.root.join("db/seeds.rb") if Tag.none?

household = Household.first_or_create!(name: "My Household")
household.update!(name: "The Sample Kitchen")
[ household.shopping_lists, household.meal_plans, household.chat_sessions, household.recipe_captures, household.recipes ].each(&:destroy_all)

recipes = [
  { "title" => "Weeknight Chili", "description" => "A cozy one-pot chili that is better the next day.", "servings" => 4,
    "prep_time_minutes" => 10, "cook_time_minutes" => 35, "source_notes" => "Maggie's, more or less.",
    "ingredients" => [
      { "name" => "ground beef", "quantity" => 1, "unit" => "lb", "category" => "protein" },
      { "name" => "yellow onion", "quantity" => 1, "preparation" => "diced", "category" => "produce" },
      { "name" => "garlic", "quantity" => 3, "unit" => "cloves", "preparation" => "minced", "category" => "produce" },
      { "name" => "kidney beans", "quantity" => 2, "unit" => "cans", "preparation" => "drained", "category" => "canned" },
      { "name" => "crushed tomatoes", "quantity" => 28, "unit" => "oz", "category" => "canned" },
      { "name" => "chili powder", "quantity" => 2.5, "unit" => "tbsp", "category" => "spices" },
      { "name" => "sour cream", "preparation" => "to serve", "optional" => true, "category" => "dairy" }
    ],
    "steps" => [
      { "instruction" => "Brown the beef with the onion in a heavy pot over medium-high heat, breaking it up as it cooks.", "duration_minutes" => 8 },
      { "instruction" => "Stir in the garlic and chili powder until fragrant." },
      { "instruction" => "Add the beans and tomatoes, bring to a simmer, and cook uncovered until thick.", "duration_minutes" => 25 },
      { "instruction" => "Season to taste. Serve with sour cream." }
    ],
    "tags" => [ { "name" => "Weeknight", "category" => "effort" }, { "name" => "American", "category" => "cuisine" } ] },
  { "title" => "Lemon Herb Roast Chicken", "description" => "Crisp skin, a pan of schmaltzy potatoes, and leftovers for days.", "servings" => 6,
    "prep_time_minutes" => 20, "cook_time_minutes" => 75, "source_url" => "https://example.com/roast-chicken",
    "ingredients" => [
      { "name" => "whole chicken", "quantity" => 4.5, "unit" => "lb", "category" => "protein" },
      { "name" => "lemon", "quantity" => 2, "preparation" => "halved", "category" => "produce" },
      { "name" => "yukon gold potatoes", "quantity" => 1.5, "unit" => "lb", "preparation" => "quartered", "category" => "produce" },
      { "name" => "butter", "quantity" => 4, "unit" => "tbsp", "preparation" => "softened", "category" => "dairy" },
      { "name" => "fresh thyme", "quantity" => 0.5, "unit" => "bunch", "category" => "produce" }
    ],
    "steps" => [
      { "instruction" => "Heat the oven to 425°F. Pat the chicken very dry and rub the butter under and over the skin." },
      { "instruction" => "Stuff with the lemon and thyme. Scatter the potatoes around it and salt everything well." },
      { "instruction" => "Roast until the thigh reads 165°F.", "duration_minutes" => 75 },
      { "instruction" => "Rest before carving. Don't skip it.", "duration_minutes" => 15 }
    ],
    "tags" => [ { "name" => "French", "category" => "cuisine" } ] },
  { "title" => "Miso Butter Noodles", "description" => "Fifteen minutes, one pot, deeply savory.", "servings" => 2,
    "prep_time_minutes" => 5, "cook_time_minutes" => 10,
    "ingredients" => [
      { "name" => "spaghetti", "quantity" => 8, "unit" => "oz", "category" => "grains" },
      { "name" => "white miso", "quantity" => 2, "unit" => "tbsp", "category" => "condiments" },
      { "name" => "butter", "quantity" => 3, "unit" => "tbsp", "category" => "dairy" },
      { "name" => "scallions", "quantity" => 3, "preparation" => "thinly sliced", "category" => "produce" }
    ],
    "steps" => [
      { "instruction" => "Boil the spaghetti in well-salted water. Save a cup of the water.", "duration_minutes" => 9 },
      { "instruction" => "Mash the miso into the butter, then toss with the hot noodles and a splash of pasta water until glossy." },
      { "instruction" => "Top with the scallions." }
    ],
    "tags" => [ { "name" => "Quick", "category" => "effort" }, { "name" => "Vegetarian", "category" => "dietary" }, { "name" => "Japanese", "category" => "cuisine" } ] },
  { "title" => "Sheet Pan Sausage and Peppers", "description" => "Dinner on one pan, in a roll or over rice.", "servings" => 4,
    "prep_time_minutes" => 10, "cook_time_minutes" => 30,
    "ingredients" => [
      { "name" => "italian sausage", "quantity" => 1.25, "unit" => "lb", "category" => "protein" },
      { "name" => "bell pepper", "quantity" => 3, "preparation" => "sliced", "category" => "produce" },
      { "name" => "yellow onion", "quantity" => 1, "preparation" => "sliced", "category" => "produce" },
      { "name" => "olive oil", "quantity" => 2, "unit" => "tbsp", "category" => "oils" }
    ],
    "steps" => [
      { "instruction" => "Heat the oven to 425°F. Toss the peppers and onion with the oil and salt on a sheet pan." },
      { "instruction" => "Nestle in the sausages and roast, turning once, until browned.", "duration_minutes" => 30 }
    ],
    "tags" => [ { "name" => "Weeknight", "category" => "effort" }, { "name" => "Italian", "category" => "cuisine" } ] },
  { "title" => "Garlicky Green Beans", "description" => "Blistered, not steamed.", "servings" => 4,
    "prep_time_minutes" => 5, "cook_time_minutes" => 10,
    "ingredients" => [
      { "name" => "green beans", "quantity" => 1, "unit" => "lb", "preparation" => "trimmed", "category" => "produce" },
      { "name" => "garlic", "quantity" => 4, "unit" => "cloves", "preparation" => "sliced", "category" => "produce" },
      { "name" => "olive oil", "quantity" => 2, "unit" => "tbsp", "category" => "oils" }
    ],
    "steps" => [
      { "instruction" => "Get a wide skillet very hot. Add the oil, then the beans in one layer, and leave them alone until they blister.", "duration_minutes" => 4 },
      { "instruction" => "Toss, add the garlic and a good pinch of salt, and cook until the garlic is golden.", "duration_minutes" => 2 },
      { "instruction" => "Off the heat. Taste for salt." }
    ],
    "tags" => [ { "name" => "Quick", "category" => "effort" }, { "name" => "Vegetarian", "category" => "dietary" } ] },
  { "title" => "Rice Pilaf", "description" => "Toasted in butter, then left alone.", "servings" => 4,
    "prep_time_minutes" => 5, "cook_time_minutes" => 30,
    "ingredients" => [
      { "name" => "long-grain rice", "quantity" => 1.5, "unit" => "cups", "preparation" => "rinsed", "category" => "grains" },
      { "name" => "butter", "quantity" => 2, "unit" => "tbsp", "category" => "dairy" },
      { "name" => "yellow onion", "quantity" => 0.5, "preparation" => "finely diced", "category" => "produce" },
      { "name" => "chicken stock", "quantity" => 2.25, "unit" => "cups", "category" => "canned" }
    ],
    "steps" => [
      { "instruction" => "Melt the butter in a saucepan and soften the onion.", "duration_minutes" => 4 },
      { "instruction" => "Stir in the rice and toast until it smells nutty." },
      { "instruction" => "Add the stock, bring to a boil, cover, and turn the heat to low.", "duration_minutes" => 17 },
      { "instruction" => "Off the heat, still covered. Then fluff with a fork.", "duration_minutes" => 10 }
    ],
    "tags" => [ { "name" => "Vegetarian", "category" => "dietary" } ] }
].map do |data|
  data["ingredients"].each { |i| i.reverse_merge!("quantity" => nil, "unit" => nil, "preparation" => nil, "optional" => false) }
  data["steps"].each { |s| s.reverse_merge!("duration_minutes" => nil) }
  RecipeAI::Builder.new(household).create!(data.reverse_merge("source_notes" => nil, "change_summary" => nil))
end
chili, chicken, noodles, sausage, beans, pilaf = recipes

monday = Date.current.beginning_of_week(:monday)
plan = household.meal_plans.create!(week_starting: monday)
# An entree and two sides: a dinner to cook together.
[ chicken, pilaf, beans ].each { |recipe| plan.planned_meals.create!(recipe: recipe, date: monday, meal_type: "dinner") }
plan.planned_meals.create!(recipe: noodles, date: monday + 1, meal_type: "lunch")
plan.planned_meals.create!(recipe: sausage, date: monday + 2, meal_type: "dinner")
plan.planned_meals.create!(date: monday + 3, meal_type: "dinner", notes: "Leftover chicken")
plan.planned_meals.create!(recipe: chili, date: monday + 6, meal_type: "dinner")

list = ShoppingListGenerator.new(plan).generate!
list.shopping_items.positioned.limit(4).each(&:check!)
list.shopping_items.create!(name: "paper towels", store_section: "household", position: 99)
household.shopping_lists.create!(name: "Thanksgiving", status: "completed").shopping_items.create!(name: "turkey", checked: true, position: 1)

chat = ChatSession.for_context(household, nil)
chat.chat_messages.create!(role: "user", content: "What should I do with the leftover roast chicken?")
chat.chat_messages.create!(role: "assistant", speaker: "saffron", content: "Pull the meat while it is still a little warm. **Save the carcass** for stock: that is where the flavor lives.")
chat.chat_messages.create!(role: "assistant", speaker: "maggie", content: "Or: chicken salad sandwiches tomorrow and nobody has to simmer anything. Mayo, celery, a squeeze of that lemon.")

old = household.chat_sessions.create!(context_type: "recipe", context_id: chili.id)
old.chat_messages.create!(role: "user", content: "Can I make this in the slow cooker?")
old.chat_messages.create!(role: "assistant", speaker: "maggie", content: "Yes! Brown the beef first, then **low for 6 hours**.")
old.archive!

household.recipe_captures.create!(input: "https://example.com/a-page-that-is-not-a-recipe", status: :failed,
                                  error_message: "I couldn't find a recipe on that page. Try pasting the text instead.")

user = User.create_with(household: household, name: "Jenner").find_or_create_by!(oidc_subject: "developer:Jenner")
key = ApiKey.rotate!(user: user, surface: "app:simulator")
if (file = ENV["KEY_FILE"].presence)
  File.write(file, key, perm: 0o600)
  puts "#{household.recipes.count} recipes, a plan, a list; key in #{file}"
else
  puts key
end
