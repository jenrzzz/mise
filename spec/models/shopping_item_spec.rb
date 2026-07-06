require "rails_helper"

RSpec.describe ShoppingItem, type: :model do
  describe "validations" do
    it "validates store_section is from allowed list when present" do
      item = build(:shopping_item, store_section: "invalid")
      expect(item).not_to be_valid
      expect(item.errors[:store_section]).to include("is not included in the list")
    end

    it "allows nil store_section" do
      item = build(:shopping_item, store_section: nil, ingredient: create(:ingredient))
      expect(item).to be_valid
    end

    it "validates quantity is positive when present" do
      item = build(:shopping_item, quantity: 0)
      expect(item).not_to be_valid
      expect(item.errors[:quantity]).to include("must be greater than 0")
    end

    it "allows nil quantity" do
      item = build(:shopping_item, quantity: nil, ingredient: create(:ingredient))
      expect(item).to be_valid
    end

    describe "ingredient_or_name_present" do
      it "is valid with ingredient" do
        item = build(:shopping_item, ingredient: create(:ingredient), name: nil)
        expect(item).to be_valid
      end

      it "is valid with name" do
        item = build(:shopping_item, ingredient: nil, name: "Paper towels")
        expect(item).to be_valid
      end

      it "is valid with both" do
        item = build(:shopping_item, ingredient: create(:ingredient), name: "Extra chicken")
        expect(item).to be_valid
      end

      it "is invalid without either" do
        item = build(:shopping_item, ingredient: nil, name: nil)
        expect(item).not_to be_valid
        expect(item.errors[:base]).to include("must have either an ingredient or a name")
      end
    end
  end

  describe "associations" do
    it "belongs to a shopping_list" do
      item = create(:shopping_item)
      expect(item.shopping_list).to be_a(ShoppingList)
    end

    it "optionally belongs to an ingredient" do
      item = create(:shopping_item, ingredient: nil, name: "Paper towels")
      expect(item).to be_valid
      expect(item.ingredient).to be_nil
    end
  end

  describe "scopes" do
    let(:list) { create(:shopping_list) }

    describe ".unchecked" do
      it "returns unchecked items" do
        unchecked = create(:shopping_item, shopping_list: list, checked: false)
        checked = create(:shopping_item, shopping_list: list, checked: true)

        expect(described_class.unchecked).to include(unchecked)
        expect(described_class.unchecked).not_to include(checked)
      end
    end

    describe ".checked" do
      it "returns checked items" do
        checked = create(:shopping_item, shopping_list: list, checked: true)
        unchecked = create(:shopping_item, shopping_list: list, checked: false)

        expect(described_class.checked).to include(checked)
        expect(described_class.checked).not_to include(unchecked)
      end
    end

    describe ".by_section" do
      it "returns items in the specified section" do
        produce = create(:shopping_item, shopping_list: list, store_section: "produce")
        dairy = create(:shopping_item, shopping_list: list, store_section: "dairy")

        expect(described_class.by_section("produce")).to include(produce)
        expect(described_class.by_section("produce")).not_to include(dairy)
      end
    end
  end

  describe "#display_name" do
    it "returns ingredient name when ingredient present" do
      ingredient = create(:ingredient, name: "Chicken breast")
      item = build(:shopping_item, ingredient: ingredient, name: nil)
      expect(item.display_name).to eq("Chicken breast")
    end

    it "returns name when no ingredient" do
      item = build(:shopping_item, ingredient: nil, name: "Paper towels")
      expect(item.display_name).to eq("Paper towels")
    end
  end

  describe "#display_text" do
    it "combines quantity, unit, and name" do
      ingredient = create(:ingredient, name: "Milk")
      item = build(:shopping_item, ingredient: ingredient, quantity: 2, unit: "gallons")
      expect(item.display_text).to eq("2 gallons Milk")
    end

    it "handles missing quantity" do
      item = build(:shopping_item, ingredient: nil, name: "Toothpaste", quantity: nil, unit: nil)
      expect(item.display_text).to eq("Toothpaste")
    end

    it "handles integer quantities" do
      ingredient = create(:ingredient, name: "Apples")
      item = build(:shopping_item, ingredient: ingredient, quantity: 3.0, unit: "lb")
      expect(item.display_text).to eq("3 lb Apples")
    end
  end

  describe "#effective_section" do
    it "returns store_section when set" do
      item = build(:shopping_item, store_section: "frozen")
      expect(item.effective_section).to eq("frozen")
    end

    it "returns ingredient category when no store_section" do
      ingredient = create(:ingredient, category: "produce")
      item = build(:shopping_item, ingredient: ingredient, store_section: nil)
      expect(item.effective_section).to eq("produce")
    end

    it "returns 'other' when no section or ingredient" do
      item = build(:shopping_item, ingredient: nil, name: "Stuff", store_section: nil)
      expect(item.effective_section).to eq("other")
    end
  end

  describe "check methods" do
    let(:item) { create(:shopping_item, checked: false) }

    describe "#check!" do
      it "marks the item as checked" do
        expect { item.check! }.to change { item.checked }.from(false).to(true)
      end
    end

    describe "#uncheck!" do
      it "marks the item as unchecked" do
        item.update!(checked: true)
        expect { item.uncheck! }.to change { item.checked }.from(true).to(false)
      end
    end

    describe "#toggle_checked!" do
      it "toggles the checked state" do
        expect { item.toggle_checked! }.to change { item.checked }.from(false).to(true)
        expect { item.toggle_checked! }.to change { item.checked }.from(true).to(false)
      end
    end
  end
end
