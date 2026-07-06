FactoryBot.define do
  factory :ingredient do
    sequence(:name) { |n| "#{Faker::Food.ingredient} #{n}" }
    category { Ingredient::CATEGORIES.sample }
    default_unit { %w[lb oz g kg cup tbsp tsp piece].sample }
    shelf_life_days { rand(3..30) }
    pantry_staple { false }

    trait :pantry_staple do
      pantry_staple { true }
      category { "pantry" }
    end

    trait :produce do
      category { "produce" }
      shelf_life_days { rand(3..14) }
    end

    trait :protein do
      category { "protein" }
      shelf_life_days { rand(3..7) }
    end

    trait :dairy do
      category { "dairy" }
      shelf_life_days { rand(7..21) }
    end

    trait :spice do
      category { "spices" }
      shelf_life_days { 365 }
      pantry_staple { true }
    end
  end
end
