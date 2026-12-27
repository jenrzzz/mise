require 'rails_helper'

RSpec.describe KitchenQuantity do
  it "writes amounts the way a recipe card does" do
    amounts = { nil => nil, "2" => "2", "0.5" => "½", "2.5" => "2½", "0.333" => "⅓", "1.667" => "1⅔", "0.4" => "0.4", "0.375" => "⅜" }
    amounts.each do |quantity, text|
      expect(described_class.format(quantity && BigDecimal(quantity))).to eq(text)
    end
  end
end
