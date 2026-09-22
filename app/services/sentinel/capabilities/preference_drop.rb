module Sentinel
  module Capabilities
    # mise.preference.drop: it no longer holds. Kept, marked ended.
    class PreferenceDrop < Base
      CAPABILITY = {
        "name" => "mise.preference.drop",
        "description" => "End a recorded preference in mise (`id` from mise.preferences): the craving passed, the " \
                         "dislike turned out to be a phase. It is kept, marked ended and by whom; there is no delete. " \
                         "Returns { preference: #{PREFERENCE}, notice }.",
        "kind" => "act",
        "realm" => "household",
        "input_schema" => {
          "type" => "object",
          "properties" => { "id" => { "type" => "integer", "description" => "A preference id from mise.preferences" } },
          "required" => %w[id],
          "additionalProperties" => false
        }
      }.freeze

      def call
        id = integer_argument("id", required: true)
        preference = household.preferences.find_by(id: id) or raise NotFound, "no preference with id #{id}"
        preference.end!(by: "hob:#{agent}") if preference.active?
        noticed("preference" => Serialize.preference(preference))
      end
    end
  end
end
