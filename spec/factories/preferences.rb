FactoryBot.define do
  factory :preference do
    household
    member { "tessa" }
    kind { "dislike" }
    subject { "cilantro" }
    note { nil }
    until_on { nil }
    source { "app" }

    trait :craving do
      kind { "craving" }
      subject { "pickles" }
      until_on { Date.current + 14 }
    end

    trait :allergy do
      kind { "allergy" }
      subject { "shellfish" }
    end

    trait :ended do
      ended_at { 1.day.ago }
      ended_by { "tessa" }
    end
  end
end
