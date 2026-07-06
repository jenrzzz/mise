FactoryBot.define do
  factory :chat_session do
    household
    context_type { "freeform" }
    context_id { nil }

    trait :for_recipe do
      transient do
        recipe { create(:recipe, household: household) }
      end
      context_type { "recipe" }
      context_id { recipe.id }
    end

    trait :for_meal_plan do
      transient do
        meal_plan { create(:meal_plan, household: household) }
      end
      context_type { "meal_plan" }
      context_id { meal_plan.id }
    end
  end
end
