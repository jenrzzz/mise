class RecipeStep < ApplicationRecord
  include Positionable

  belongs_to :recipe

  validates :instruction, presence: true
  validates :position, presence: true, uniqueness: { scope: :recipe_id }
  validates :duration_minutes, numericality: { greater_than: 0 }, allow_nil: true

  def display_position
    position
  end

  def has_timer?
    duration_minutes.present?
  end

  private

  def position_scope
    recipe.recipe_steps
  end
end
