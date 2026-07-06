class Recipe < ApplicationRecord
  belongs_to :household

  has_many :recipe_ingredients, dependent: :destroy
  has_many :ingredients, through: :recipe_ingredients
  has_many :recipe_steps, dependent: :destroy
  has_many :recipe_tags, dependent: :destroy
  has_many :tags, through: :recipe_tags
  has_many :planned_meals, dependent: :nullify

  validates :title, presence: true
  validates :servings, presence: true, numericality: { greater_than: 0 }
  validates :prep_time_minutes, numericality: { greater_than_or_equal_to: 0 }, allow_nil: true
  validates :cook_time_minutes, numericality: { greater_than_or_equal_to: 0 }, allow_nil: true
  validates :total_time_minutes, numericality: { greater_than_or_equal_to: 0 }, allow_nil: true

  accepts_nested_attributes_for :recipe_ingredients, allow_destroy: true
  accepts_nested_attributes_for :recipe_steps, allow_destroy: true

  scope :by_household, ->(household) { where(household: household) }
  scope :with_tag, ->(tag) { joins(:tags).where(tags: { id: tag }) }
  scope :with_tag_category, ->(category) { joins(:tags).where(tags: { category: category }) }
  scope :with_ingredient, ->(ingredient) { joins(:ingredients).where(ingredients: { id: ingredient }) }
  scope :search, ->(query) {
    return all if query.blank?
    where("title ILIKE :q OR description ILIKE :q", q: "%#{query}%")
  }
  scope :quick, -> { where("COALESCE(total_time_minutes, COALESCE(prep_time_minutes, 0) + COALESCE(cook_time_minutes, 0)) <= 30") }
  scope :recent, -> { order(updated_at: :desc) }

  def total_time
    total_time_minutes || [ prep_time_minutes, cook_time_minutes ].compact.sum
  end

  def ordered_ingredients
    recipe_ingredients.positioned.includes(:ingredient)
  end

  def ordered_steps
    recipe_steps.positioned
  end

  def to_s
    title
  end
end
