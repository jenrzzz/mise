FactoryBot.define do
  factory :recipe do
    household
    title { Faker::Food.dish }
    description { Faker::Food.description }
    servings { rand(2..8) }
    prep_time_minutes { [ 10, 15, 20, 30 ].sample }
    cook_time_minutes { [ 15, 20, 30, 45, 60 ].sample }
    total_time_minutes { nil }
    source_url { nil }
    source_notes { nil }

    trait :quick do
      prep_time_minutes { 5 }
      cook_time_minutes { 10 }
    end

    trait :complex do
      prep_time_minutes { 45 }
      cook_time_minutes { 120 }
    end

    trait :with_ingredients do
      transient do
        ingredient_count { 5 }
      end

      after(:create) do |recipe, evaluator|
        evaluator.ingredient_count.times do |i|
          create(:recipe_ingredient, recipe: recipe, position: i + 1)
        end
      end
    end

    trait :with_steps do
      transient do
        step_count { 4 }
      end

      after(:create) do |recipe, evaluator|
        evaluator.step_count.times do |i|
          create(:recipe_step, recipe: recipe, position: i + 1)
        end
      end
    end

    trait :complete do
      with_ingredients
      with_steps
    end
  end

  factory :recipe_ingredient do
    recipe
    ingredient
    quantity { [ 1, 2, 0.5, 0.25, 1.5 ].sample }
    unit { %w[cup tbsp tsp oz lb piece].sample }
    preparation { [ "diced", "minced", "sliced", nil ].sample }
    sequence(:position) { |n| n }
    optional { false }

    trait :optional do
      optional { true }
    end

    trait :to_taste do
      quantity { nil }
      unit { nil }
      preparation { "to taste" }
    end
  end

  factory :recipe_step do
    recipe
    sequence(:position) { |n| n }
    instruction { Faker::Lorem.paragraph(sentence_count: 2) }
    duration_minutes { [ nil, 5, 10, 15, 20, 30 ].sample }

    trait :with_timer do
      duration_minutes { [ 5, 10, 15, 20, 30 ].sample }
    end

    trait :no_timer do
      duration_minutes { nil }
    end
  end
end
