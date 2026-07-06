FactoryBot.define do
  factory :meal_plan do
    household
    week_starting { Date.current.beginning_of_week(:monday) }
    notes { nil }

    trait :with_notes do
      notes { "This week: focus on using up what's in the fridge" }
    end

    trait :next_week do
      week_starting { (Date.current + 1.week).beginning_of_week(:monday) }
    end

    trait :with_planned_meals do
      transient do
        meals_per_day { 3 }
      end

      after(:create) do |meal_plan, evaluator|
        (0..6).each do |day_offset|
          date = meal_plan.week_starting + day_offset.days
          %w[breakfast lunch dinner].first(evaluator.meals_per_day).each do |meal_type|
            create(:planned_meal, meal_plan: meal_plan, date: date, meal_type: meal_type)
          end
        end
      end
    end
  end

  factory :planned_meal do
    meal_plan
    recipe
    date { meal_plan&.week_starting || Date.current.beginning_of_week(:monday) }
    meal_type { PlannedMeal::MEAL_TYPES.sample }
    servings { nil }
    notes { nil }

    trait :breakfast do
      meal_type { "breakfast" }
    end

    trait :lunch do
      meal_type { "lunch" }
    end

    trait :dinner do
      meal_type { "dinner" }
    end

    trait :snack do
      meal_type { "snack" }
    end

    trait :leftovers do
      recipe { nil }
      notes { "Leftovers from earlier this week" }
    end

    trait :eating_out do
      recipe { nil }
      notes { "Eating out" }
    end

    trait :with_servings_override do
      servings { rand(2..8) }
    end
  end
end
