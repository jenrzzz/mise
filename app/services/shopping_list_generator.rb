# Builds (or rebuilds) a consolidated shopping list from a meal plan:
# one line per ingredient+unit across all planned recipes, quantities summed
# and scaled to planned servings, grouped into store sections. A rebuild keeps
# what people did to the list: items they added stay, and what was checked off
# stays checked unless the plan now needs more of it.
class ShoppingListGenerator
  SECTION_FOR_CATEGORY = {
    "produce" => "produce",
    "protein" => "meat",
    "dairy" => "dairy",
    "frozen" => "frozen",
    "bakery" => "bakery",
    "beverages" => "beverages",
    "pantry" => "pantry",
    "condiments" => "pantry",
    "spices" => "pantry",
    "grains" => "pantry",
    "canned" => "pantry",
    "oils" => "pantry",
    "other" => "other"
  }.freeze

  def initialize(meal_plan)
    @meal_plan = meal_plan
  end

  def generate!
    list = @meal_plan.shopping_lists.first_or_initialize(household: @meal_plan.household)

    ShoppingList.transaction do
      list.status = "active"
      list.save!
      # A line of the plan's names its recipes; one an agent added may not.
      planned = list.shopping_items.where.not(ingredient_id: nil).where.not(notes: [ nil, "" ])
      in_cart = planned.checked.to_h { |item| [ line_key(item), item.quantity ] }
      planned.destroy_all

      build_items(list, in_cart)
    end

    list
  end

  private

  Line = Struct.new(:ingredient, :unit, :quantity, :recipes, :optional_only) do
    def note
      parts = recipes.uniq
      parts << "optional" if optional_only
      parts.join(", ")
    end
  end

  def line_key(item) = [ item.ingredient_id, item.unit.to_s.downcase.presence ]

  # The cart already has this line: checked off, and for at least this much.
  def in_cart?(in_cart, line)
    key = [ line.ingredient.id, line.unit.to_s.downcase.presence ]
    in_cart.key?(key) && (line.quantity.nil? || (in_cart[key] && in_cart[key] >= line.quantity.round(3)))
  end

  def build_items(list, in_cart)
    lines = consolidated_lines
    # What people added goes after what the plan needs.
    list.shopping_items.positioned.each.with_index(lines.size + 1) { |item, position| item.update!(position: position) }

    lines.each_with_index do |line, index|
      list.shopping_items.create!(
        ingredient: line.ingredient,
        quantity: line.quantity&.round(3),
        unit: line.unit,
        store_section: SECTION_FOR_CATEGORY.fetch(line.ingredient.category, "other"),
        notes: line.note,
        checked: in_cart?(in_cart, line),
        position: index + 1
      )
    end
  end

  def consolidated_lines
    lines = {}

    planned_recipe_meals.each do |meal|
      factor = scale_factor(meal)

      meal.recipe.recipe_ingredients.includes(:ingredient).each do |ri|
        key = line_key(ri)
        line = lines[key] ||= Line.new(ri.ingredient, ri.unit, nil, [], true)

        line.quantity = (line.quantity || 0) + ri.quantity * factor if ri.quantity
        line.recipes << meal.recipe.title
        line.optional_only &&= ri.optional?
      end
    end

    lines.values.sort_by { |line| [ section_order(line), line.ingredient.name ] }
  end

  def planned_recipe_meals
    @meal_plan.planned_meals.with_recipe.includes(recipe: { recipe_ingredients: :ingredient })
  end

  def scale_factor(meal)
    return 1.0 unless meal.servings && meal.recipe.servings&.positive?

    meal.servings.to_f / meal.recipe.servings
  end

  def section_order(line)
    section = SECTION_FOR_CATEGORY.fetch(line.ingredient.category, "other")
    ShoppingItem::STORE_SECTIONS.index(section) || ShoppingItem::STORE_SECTIONS.size
  end
end
