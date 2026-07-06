require "rails_helper"

RSpec.describe Tag, type: :model do
  describe "validations" do
    it "requires a name" do
      tag = build(:tag, name: nil)
      expect(tag).not_to be_valid
      expect(tag.errors[:name]).to include("can't be blank")
    end

    it "requires unique name within category" do
      create(:tag, name: "Italian", category: "cuisine")
      tag = build(:tag, name: "italian", category: "cuisine")
      expect(tag).not_to be_valid
      expect(tag.errors[:name]).to include("has already been taken")
    end

    it "allows same name in different categories" do
      create(:tag, name: "quick", category: "effort")
      tag = build(:tag, name: "quick", category: "method")
      expect(tag).to be_valid
    end

    it "requires a category" do
      tag = build(:tag, category: nil)
      expect(tag).not_to be_valid
      expect(tag.errors[:category]).to include("can't be blank")
    end

    it "requires category to be from the allowed list" do
      tag = build(:tag, category: "invalid")
      expect(tag).not_to be_valid
      expect(tag.errors[:category]).to include("is not included in the list")
    end
  end

  describe "associations" do
    let(:tag) { create(:tag) }

    it "has many recipe_tags" do
      recipe = create(:recipe)
      rt = create(:recipe_tag, recipe: recipe, tag: tag)
      expect(tag.recipe_tags).to include(rt)
    end

    it "destroys associated recipe_tags when destroyed" do
      recipe = create(:recipe)
      create(:recipe_tag, recipe: recipe, tag: tag)
      expect { tag.destroy }.to change(RecipeTag, :count).by(-1)
    end

    it "has many recipes through recipe_tags" do
      recipe = create(:recipe)
      create(:recipe_tag, recipe: recipe, tag: tag)
      expect(tag.recipes).to include(recipe)
    end
  end

  describe "scopes" do
    let!(:cuisine_tag) { create(:tag, :cuisine) }
    let!(:dietary_tag) { create(:tag, :dietary) }
    let!(:effort_tag) { create(:tag, :effort) }

    describe ".by_category" do
      it "returns tags in the specified category" do
        expect(described_class.by_category("cuisine")).to include(cuisine_tag)
        expect(described_class.by_category("cuisine")).not_to include(dietary_tag)
      end
    end

    describe ".cuisines" do
      it "returns cuisine tags" do
        expect(described_class.cuisines).to include(cuisine_tag)
        expect(described_class.cuisines).not_to include(dietary_tag)
      end
    end

    describe ".dietary" do
      it "returns dietary tags" do
        expect(described_class.dietary).to include(dietary_tag)
        expect(described_class.dietary).not_to include(cuisine_tag)
      end
    end
  end

  describe "#display_name" do
    it "includes name and category" do
      tag = build(:tag, name: "Italian", category: "cuisine")
      expect(tag.display_name).to eq("Italian (cuisine)")
    end
  end

  describe "#to_s" do
    it "returns the tag name" do
      tag = build(:tag, name: "vegetarian")
      expect(tag.to_s).to eq("vegetarian")
    end
  end
end
