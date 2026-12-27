# Amounts the way a recipe card writes them: 0.5 is "½", 2.5 is "2½", 2 is
# "2". The iOS app does the same (Amount in Models.swift).
module KitchenQuantity
  FRACTIONS = {
    1 / 8r => "⅛", 1 / 4r => "¼", 1 / 3r => "⅓", 3 / 8r => "⅜", 1 / 2r => "½",
    5 / 8r => "⅝", 2 / 3r => "⅔", 3 / 4r => "¾", 7 / 8r => "⅞"
  }.freeze

  def self.format(quantity)
    return nil unless quantity

    whole = quantity.floor
    part = quantity - whole
    return whole.to_s if part < 0.005 && whole.positive?

    _, fraction = FRACTIONS.find { |value, _| (value - part).abs < 0.005 }
    return "#{whole if whole.positive?}#{fraction}" if fraction

    quantity.round(2).to_f.to_s.delete_suffix(".0")
  end

  def display_quantity
    KitchenQuantity.format(quantity)
  end
end
