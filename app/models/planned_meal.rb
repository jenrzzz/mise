class PlannedMeal < ApplicationRecord
  MEAL_TYPES = %w[breakfast lunch dinner snack].freeze

  belongs_to :meal_plan
  belongs_to :recipe, optional: true

  validates :date, presence: true
  validates :meal_type, presence: true, inclusion: { in: MEAL_TYPES }
  validates :servings, numericality: { greater_than: 0 }, allow_nil: true
  validate :date_within_meal_plan_week

  scope :for_date, ->(date) { where(date: date) }
  scope :by_meal_type, ->(type) { where(meal_type: type) }
  scope :with_recipe, -> { where.not(recipe_id: nil) }
  scope :without_recipe, -> { where(recipe_id: nil) }
  # By day, and through the day: breakfast before lunch before dinner.
  scope :ordered, -> { order(date: :asc).in_order_of(:meal_type, MEAL_TYPES).order(:id) }

  def effective_servings
    servings || recipe&.servings
  end

  def has_recipe?
    recipe.present?
  end

  def leftovers?
    !has_recipe? && notes.present? && notes.downcase.include?("leftover")
  end

  def eating_out?
    !has_recipe? && notes.present? && (notes.downcase.include?("eating out") || notes.downcase.include?("restaurant"))
  end

  def display_name
    return recipe.title if has_recipe?
    return notes if notes.present?

    "Unplanned"
  end

  private

  def date_within_meal_plan_week
    return unless date.present? && meal_plan.present?
    return if meal_plan.week_range.cover?(date)

    errors.add(:date, "must be within the meal plan week (#{meal_plan.week_starting} - #{meal_plan.week_ending})")
  end
end
