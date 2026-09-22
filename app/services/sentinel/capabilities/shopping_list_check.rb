module Sentinel
  module Capabilities
    # mise.shopping_list.check: bought, or not after all.
    class ShoppingListCheck < Base
      CAPABILITY = {
        "name" => "mise.shopping_list.check",
        "description" => "Check an item off the household's shopping list in mise (`item_id` from mise.shopping_list), " \
                         "or uncheck it with `checked: false`. Returns { item: #{ITEM}, list: { id, unchecked }, notice }.",
        "kind" => "act",
        "realm" => "household",
        "input_schema" => {
          "type" => "object",
          "properties" => {
            "item_id" => { "type" => "integer", "description" => "An item id from mise.shopping_list" },
            "checked" => { "type" => "boolean", "default" => true }
          },
          "required" => %w[item_id],
          "additionalProperties" => false
        }
      }.freeze

      def call
        id = integer_argument("item_id", required: true)
        item = ShoppingItem.joins(:shopping_list).where(shopping_lists: { household_id: household.id }).find_by(id: id)
        raise NotFound, "no shopping item with id #{id}" if item.nil?

        checked = arguments.fetch("checked", true)
        raise Error, "checked must be true or false" unless [ true, false ].include?(checked)

        item.update!(checked: checked)
        noticed("item" => Serialize.item(item),
                "list" => { "id" => item.shopping_list_id, "unchecked" => item.shopping_list.unchecked_items.count })
      end
    end
  end
end
