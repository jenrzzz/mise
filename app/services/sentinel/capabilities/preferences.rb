module Sentinel
  module Capabilities
    # mise.preferences: what the household has said about food.
    class Preferences < Base
      CAPABILITY = {
        "name" => "mise.preferences",
        "description" => "What each member of the household has said about food, as recorded in mise: standing " \
                         "allergies, diets, likes, and dislikes, and passing cravings and aversions, with a date when " \
                         "a passing one is expected to end. Only active ones unless `ended: true`. Returns " \
                         "{ preferences: [#{PREFERENCE}], members: [names], notice }. An allergy is absolute; a " \
                         "craving is a hint for this week's plan.",
        "kind" => "read",
        "realm" => "household",
        "input_schema" => {
          "type" => "object",
          "properties" => {
            "member" => { "type" => "string", "description" => "One member's name (lowercase, as recorded)" },
            "kind" => { "type" => "string", "enum" => Preference::KINDS },
            "ended" => { "type" => "boolean", "default" => false, "description" => "true: the ended ones too" }
          },
          "additionalProperties" => false
        }
      }.freeze

      def call
        rows = household.preferences.ordered
        rows = rows.active unless arguments["ended"] == true
        rows = rows.for_member(arguments["member"]) if arguments["member"].present?
        rows = rows.where(kind: enum_argument("kind", Preference::KINDS)) if arguments["kind"].present?
        noticed("preferences" => rows.map { |p| Serialize.preference(p) },
                "members" => household.preferences.distinct.order(:member).pluck(:member))
      end
    end
  end
end
