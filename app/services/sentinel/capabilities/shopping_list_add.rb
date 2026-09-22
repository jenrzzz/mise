module Sentinel
  module Capabilities
    # mise.shopping_list.add: items onto the current list, or a fresh one.
    class ShoppingListAdd < Base
      MAX_ITEMS = 50
      SECTIONS = ShoppingItem::STORE_SECTIONS

      CAPABILITY = {
        "name" => "mise.shopping_list.add",
        "description" => "Add items to the household's shopping list in mise: the current list, `list_id` if given, or " \
                         "a new active list when there is none. Each item is a `name` (a grocery item as the household " \
                         "would say it) with optional `quantity`, `unit`, store `section`, and `notes`. Returns " \
                         "{ list: { id, name }, added: [#{ITEM}], notice }. Look at mise.shopping_list first: an item " \
                         "already on the list should be left alone, not added twice.",
        "kind" => "act",
        "realm" => "household",
        "input_schema" => {
          "type" => "object",
          "properties" => {
            "items" => {
              "type" => "array", "minItems" => 1, "maxItems" => MAX_ITEMS,
              "items" => {
                "type" => "object",
                "properties" => {
                  "name" => { "type" => "string", "maxLength" => 120 },
                  "quantity" => { "type" => %w[number null] },
                  "unit" => { "type" => %w[string null], "maxLength" => 30 },
                  "section" => { "type" => %w[string null], "enum" => [ *SECTIONS, nil ],
                                 "description" => "Where in the store; guessed from the ingredient when left out" },
                  "notes" => { "type" => %w[string null], "maxLength" => 200 }
                },
                "required" => %w[name],
                "additionalProperties" => false
              }
            },
            "list_id" => { "type" => "integer", "description" => "A list id from mise.shopping_list; default the current list" }
          },
          "required" => %w[items],
          "additionalProperties" => false
        }
      }.freeze

      def call
        items = arguments["items"]
        raise Error, "items must be a non-empty array" unless items.is_a?(Array) && items.any?
        raise Error, "at most #{MAX_ITEMS} items at a time" if items.size > MAX_ITEMS

        list = target_list
        position = list.shopping_items.maximum(:position) || 0
        added = ::ShoppingList.transaction do
          items.map do |item|
            raise Error, "each item is an object with a name" unless item.is_a?(Hash) && item["name"].present?

            position += 1
            list.shopping_items.create!(item_attributes(item, position))
          end
        end
        list.touch
        noticed("list" => { "id" => list.id, "name" => list.display_name }, "added" => added.map { |i| Serialize.item(i) })
      end

      private

      def target_list
        if (id = integer_argument("list_id"))
          list = household.shopping_lists.find_by(id: id) or raise NotFound, "no shopping list with id #{id}"
          raise Error, "list #{id} is completed; add to the current list instead" if list.completed?

          list
        else
          household.shopping_lists.in_progress.order(updated_at: :desc).first ||
            household.shopping_lists.create!(status: "active", name: "Additions")
        end
      end

      def item_attributes(item, position)
        name = item["name"].to_s.strip
        section = item["section"].presence
        raise Error, "section must be one of #{SECTIONS.join(', ')}, got #{section.inspect}" if section && SECTIONS.exclude?(section)

        ingredient = Ingredient.where("LOWER(name) = ?", name.downcase).first
        {
          ingredient: ingredient, name: ingredient ? nil : name,
          quantity: item["quantity"].presence, unit: item["unit"].presence,
          store_section: section || (ingredient && ShoppingListGenerator::SECTION_FOR_CATEGORY[ingredient.category]),
          notes: [ item["notes"].presence, "added by #{agent}" ].compact.join("; "), position: position
        }
      end
    end
  end
end
