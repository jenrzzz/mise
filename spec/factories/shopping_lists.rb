FactoryBot.define do
  factory :shopping_list do
    household
    meal_plan { nil }
    name { nil }
    status { "draft" }

    trait :named do
      name { "Grocery Store Run" }
    end

    trait :for_meal_plan do
      meal_plan
    end

    trait :active do
      status { "active" }
    end

    trait :completed do
      status { "completed" }
    end

    trait :with_items do
      transient do
        item_count { 5 }
      end

      after(:create) do |list, evaluator|
        create_list(:shopping_item, evaluator.item_count, shopping_list: list)
      end
    end
  end

  factory :shopping_item do
    shopping_list
    ingredient
    name { nil }
    quantity { [ 1, 2, 0.5, 1.5, 3 ].sample }
    unit { %w[lb oz cup bag bottle box].sample }
    checked { false }
    store_section { nil }
    notes { nil }
    position { nil }

    trait :checked do
      checked { true }
    end

    trait :non_ingredient do
      ingredient { nil }
      name { [ "Paper towels", "Dish soap", "Aluminum foil", "Trash bags" ].sample }
      store_section { "household" }
    end

    trait :with_notes do
      notes { "The good brand, not the store brand" }
    end

    trait :produce do
      ingredient { association :ingredient, :produce }
      store_section { "produce" }
    end

    trait :dairy do
      ingredient { association :ingredient, :dairy }
      store_section { "dairy" }
    end
  end
end
