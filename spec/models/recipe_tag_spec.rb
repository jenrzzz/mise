require "rails_helper"

RSpec.describe RecipeTag, type: :model do
  describe "validations" do
    it "requires unique tag per recipe" do
      recipe = create(:recipe)
      tag = create(:tag)
      create(:recipe_tag, recipe: recipe, tag: tag)

      duplicate = build(:recipe_tag, recipe: recipe, tag: tag)
      expect(duplicate).not_to be_valid
      expect(duplicate.errors[:tag_id]).to include("has already been taken")
    end

    it "allows same tag on different recipes" do
      tag = create(:tag)
      create(:recipe_tag, tag: tag)
      recipe_tag = build(:recipe_tag, tag: tag)
      expect(recipe_tag).to be_valid
    end
  end

  describe "associations" do
    it "belongs to a recipe" do
      recipe_tag = create(:recipe_tag)
      expect(recipe_tag.recipe).to be_a(Recipe)
    end

    it "belongs to a tag" do
      recipe_tag = create(:recipe_tag)
      expect(recipe_tag.tag).to be_a(Tag)
    end
  end
end
