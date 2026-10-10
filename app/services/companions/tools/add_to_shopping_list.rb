module Companions
  module Tools
    class AddToShoppingList < Base
      description "Add items to the household's shopping list (the current active " \
                  "list, or a fresh one if there isn't one)."
      parameters(
        {
          type: "object",
          properties: {
            items: {
              type: "array",
              description: "Items to add",
              items: {
                type: "object",
                properties: {
                  name: { type: "string", description: "Grocery item name" },
                  quantity: { type: [ "number", "null" ] },
                  unit: { type: [ "string", "null" ] }
                },
                required: [ "name" ]
              }
            }
          },
          required: [ "items" ]
        }
      )

      def name = "add_to_shopping_list"

      def execute(items:)
        list = @household.shopping_lists.in_progress.order(updated_at: :desc).first ||
               @household.shopping_lists.create!(status: "active", name: "Chat additions")

        position = list.shopping_items.maximum(:position) || 0
        added = Array(items).filter_map do |item|
          attrs = item.with_indifferent_access
          next if attrs[:name].blank?

          position += 1
          list.shopping_items.create!(
            name: attrs[:name],
            quantity: attrs[:quantity],
            unit: attrs[:unit],
            position: position,
            notes: "added in chat"
          )
          attrs[:name]
        end

        return { error: "No items given" }.to_json if added.empty?

        emit_event("🛒 Added to #{list.display_name}: #{added.join(', ')}")
        { added: added, list: list.display_name }.to_json
      rescue ActiveRecord::RecordInvalid => e
        { error: e.record.errors.full_messages.to_sentence }.to_json
      end
    end
  end
end
