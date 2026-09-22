module Sentinel
  module Capabilities
    # mise.shopping_list: the list the household is shopping from.
    class ShoppingList < Base
      CAPABILITY = {
        "name" => "mise.shopping_list",
        "description" => "The household's shopping list in mise: the current one (draft or active, most recently " \
                         "changed) unless `id` names another. Returns { list: { id, name, status, meal_plan, items: " \
                         "[#{ITEM}], count, unchecked, updated_at } or null, lists: [{ id, name, status, unchecked }], " \
                         "notice }. Items are in store order (produce, meat, dairy...).",
        "kind" => "read",
        "realm" => "household",
        "input_schema" => {
          "type" => "object",
          "properties" => { "id" => { "type" => "integer", "description" => "A list id; default the current list" } },
          "additionalProperties" => false
        }
      }.freeze

      def call
        list = if (id = integer_argument("id"))
          household.shopping_lists.find_by(id: id) or raise NotFound, "no shopping list with id #{id}"
        else
          household.shopping_lists.in_progress.order(updated_at: :desc).first
        end
        lists = household.shopping_lists.in_progress.order(updated_at: :desc).limit(10).map do |l|
          { "id" => l.id, "name" => l.display_name, "status" => l.status, "unchecked" => l.unchecked_items.count }
        end
        noticed("list" => list && Serialize.shopping_list(list), "lists" => lists)
      end
    end
  end
end
