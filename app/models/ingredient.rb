class Ingredient < ApplicationRecord
  CATEGORIES = %w[
    produce
    protein
    dairy
    pantry
    frozen
    bakery
    beverages
    condiments
    spices
    grains
    canned
    oils
    other
  ].freeze

  has_many :recipe_ingredients, dependent: :restrict_with_error
  has_many :recipes, through: :recipe_ingredients
  has_many :shopping_items, dependent: :nullify

  validates :name, presence: true, uniqueness: { case_sensitive: false }
  validates :category, presence: true, inclusion: { in: CATEGORIES }
  validates :shelf_life_days, numericality: { greater_than: 0 }, allow_nil: true

  scope :pantry_staples, -> { where(pantry_staple: true) }
  scope :by_category, ->(category) { where(category: category) }

  def to_s
    name
  end
end
