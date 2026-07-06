class RecipeIngredient < ApplicationRecord
  include Positionable

  belongs_to :recipe
  belongs_to :ingredient

  validates :position, presence: true, uniqueness: { scope: :recipe_id }
  validate :quantity_or_preparation_present

  scope :required, -> { where(optional: false) }
  scope :optional, -> { where(optional: true) }

  def display_quantity
    return nil unless quantity

    # Format nicely: 1.0 becomes "1", 0.5 becomes "1/2", etc.
    if quantity == quantity.to_i
      quantity.to_i.to_s
    else
      quantity.to_s
    end
  end

  def display_text
    parts = []
    parts << display_quantity if quantity
    parts << unit if unit.present?
    parts << ingredient.name
    parts << "(#{preparation})" if preparation.present?
    parts << "(optional)" if optional?
    parts.join(" ")
  end

  private

  def position_scope
    recipe.recipe_ingredients
  end

  def quantity_or_preparation_present
    return if quantity.present? || preparation.present?

    errors.add(:base, "must have either a quantity or a preparation note")
  end
end
