require "rails_helper"

RSpec.describe ShoppingList, type: :model do
  describe "validations" do
    it "requires status" do
      shopping_list = build(:shopping_list, status: nil)
      expect(shopping_list).not_to be_valid
      expect(shopping_list.errors[:status]).to include("can't be blank")
    end

    it "requires status to be from allowed list" do
      shopping_list = build(:shopping_list, status: "invalid")
      expect(shopping_list).not_to be_valid
      expect(shopping_list.errors[:status]).to include("is not included in the list")
    end

    it "defaults status to draft" do
      shopping_list = ShoppingList.new
      expect(shopping_list.status).to eq("draft")
    end
  end

  describe "associations" do
    let(:shopping_list) { create(:shopping_list) }

    it "belongs to a household" do
      expect(shopping_list.household).to be_a(Household)
    end

    it "optionally belongs to a meal_plan" do
      list_without_plan = create(:shopping_list, meal_plan: nil)
      expect(list_without_plan).to be_valid
    end

    it "has many shopping_items" do
      item = create(:shopping_item, shopping_list: shopping_list)
      expect(shopping_list.shopping_items).to include(item)
    end

    it "destroys associated shopping_items when destroyed" do
      create(:shopping_item, shopping_list: shopping_list)
      expect { shopping_list.destroy }.to change(ShoppingItem, :count).by(-1)
    end
  end

  describe "#display_name" do
    it "returns name when present" do
      list = build(:shopping_list, name: "Costco Run")
      expect(list.display_name).to eq("Costco Run")
    end

    it "returns week of meal plan when meal plan present" do
      meal_plan = build(:meal_plan, week_starting: Date.parse("2026-01-26"))
      list = build(:shopping_list, name: nil, meal_plan: meal_plan)
      expect(list.display_name).to eq("Week of January 26")
    end

    it "returns generic name when no name or meal plan" do
      list = create(:shopping_list, name: nil, meal_plan: nil)
      expect(list.display_name).to eq("Shopping List ##{list.id}")
    end
  end

  describe "status methods" do
    let(:list) { create(:shopping_list, status: "draft") }

    describe "#draft?" do
      it "returns true when status is draft" do
        expect(list.draft?).to be true
      end
    end

    describe "#active?" do
      it "returns true when status is active" do
        list.update!(status: "active")
        expect(list.active?).to be true
      end
    end

    describe "#completed?" do
      it "returns true when status is completed" do
        list.update!(status: "completed")
        expect(list.completed?).to be true
      end
    end

    describe "#activate!" do
      it "transitions from draft to active" do
        expect { list.activate! }.to change { list.status }.from("draft").to("active")
      end
    end

    describe "#complete!" do
      it "transitions to completed" do
        list.update!(status: "active")
        expect { list.complete! }.to change { list.status }.from("active").to("completed")
      end
    end
  end

  describe "#progress_percentage" do
    let(:list) { create(:shopping_list) }

    it "returns 0 when no items" do
      expect(list.progress_percentage).to eq(0)
    end

    it "returns correct percentage" do
      create_list(:shopping_item, 3, shopping_list: list, checked: false)
      create(:shopping_item, shopping_list: list, checked: true)

      expect(list.progress_percentage).to eq(25)
    end

    it "returns 100 when all items checked" do
      create_list(:shopping_item, 2, shopping_list: list, checked: true)
      expect(list.progress_percentage).to eq(100)
    end
  end

  describe "#items_by_section" do
    let(:list) { create(:shopping_list) }

    it "groups items by effective section" do
      produce_item = create(:shopping_item, :produce, shopping_list: list)
      dairy_item = create(:shopping_item, :dairy, shopping_list: list)

      grouped = list.items_by_section
      expect(grouped["produce"]).to include(produce_item)
      expect(grouped["dairy"]).to include(dairy_item)
    end
  end

  describe "scopes" do
    describe ".draft" do
      it "returns draft lists" do
        draft = create(:shopping_list, status: "draft")
        active = create(:shopping_list, status: "active")

        expect(described_class.draft).to include(draft)
        expect(described_class.draft).not_to include(active)
      end
    end

    describe ".active" do
      it "returns active lists" do
        active = create(:shopping_list, status: "active")
        draft = create(:shopping_list, status: "draft")

        expect(described_class.active).to include(active)
        expect(described_class.active).not_to include(draft)
      end
    end

    describe ".in_progress" do
      it "returns draft and active lists" do
        draft = create(:shopping_list, status: "draft")
        active = create(:shopping_list, status: "active")
        completed = create(:shopping_list, status: "completed")

        expect(described_class.in_progress).to include(draft)
        expect(described_class.in_progress).to include(active)
        expect(described_class.in_progress).not_to include(completed)
      end
    end
  end
end
