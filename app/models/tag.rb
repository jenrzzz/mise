class Tag < ApplicationRecord
  CATEGORIES = %w[
    cuisine
    dietary
    effort
    meal_type
    method
    season
    occasion
  ].freeze
  FILTER_CATEGORIES = %w[dietary effort cuisine].freeze

  has_many :recipe_tags, dependent: :destroy
  has_many :recipes, through: :recipe_tags

  validates :name, presence: true, uniqueness: { scope: :category, case_sensitive: false }
  validates :category, presence: true, inclusion: { in: CATEGORIES }

  scope :by_category, ->(category) { where(category: category) }
  scope :cuisines, -> { by_category("cuisine") }
  scope :dietary, -> { by_category("dietary") }
  scope :effort_levels, -> { by_category("effort") }
  scope :meal_types, -> { by_category("meal_type") }
  # The filters worth offering a household: the ones its recipes carry.
  scope :filters_for, ->(household) {
    where(category: FILTER_CATEGORIES, id: RecipeTag.where(recipe: household.recipes).select(:tag_id)).order(:category, :name)
  }

  def to_s
    name
  end

  def display_name
    "#{name} (#{category})"
  end
end
