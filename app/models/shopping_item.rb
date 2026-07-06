class ShoppingItem < ApplicationRecord
  STORE_SECTIONS = %w[
    produce
    meat
    seafood
    dairy
    frozen
    bakery
    deli
    pantry
    beverages
    household
    other
  ].freeze

  belongs_to :shopping_list
  belongs_to :ingredient, optional: true

  validates :store_section, inclusion: { in: STORE_SECTIONS }, allow_nil: true
  validates :quantity, numericality: { greater_than: 0 }, allow_nil: true
  validate :ingredient_or_name_present

  scope :unchecked, -> { where(checked: false) }
  scope :checked, -> { where(checked: true) }
  scope :by_section, ->(section) { where(store_section: section) }
  scope :positioned, -> { order(position: :asc, id: :asc) }

  def display_name
    ingredient&.name || name
  end

  def display_quantity
    return nil unless quantity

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
    parts << display_name
    parts.join(" ")
  end

  def effective_section
    store_section || ingredient&.category || "other"
  end

  def check!
    update!(checked: true)
  end

  def uncheck!
    update!(checked: false)
  end

  def toggle_checked!
    update!(checked: !checked)
  end

  private

  def ingredient_or_name_present
    return if ingredient_id.present? || name.present?

    errors.add(:base, "must have either an ingredient or a name")
  end
end
