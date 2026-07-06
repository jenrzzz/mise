FactoryBot.define do
  factory :tag do
    sequence(:name) { |n| "Tag #{n}" }
    category { Tag::CATEGORIES.sample }

    trait :cuisine do
      category { "cuisine" }
      sequence(:name) { |n| "Cuisine #{n}" }
    end

    trait :dietary do
      category { "dietary" }
      sequence(:name) { |n| "Dietary #{n}" }
    end

    trait :effort do
      category { "effort" }
      sequence(:name) { |n| "Effort #{n}" }
    end

    trait :meal_type do
      category { "meal_type" }
      sequence(:name) { |n| "Meal Type #{n}" }
    end

    trait :method do
      category { "method" }
      sequence(:name) { |n| "Method #{n}" }
    end

    # Specific commonly used tags
    trait :vegetarian do
      name { "vegetarian" }
      category { "dietary" }
    end

    trait :quick do
      name { "quick" }
      category { "effort" }
    end

    trait :weeknight do
      name { "weeknight" }
      category { "effort" }
    end
  end

  factory :recipe_tag do
    recipe
    tag
  end
end
