module Sentinel
  module Capabilities
    # mise.preference.record: one thing one person feels about food.
    class PreferenceRecord < Base
      CAPABILITY = {
        "name" => "mise.preference.record",
        "description" => "Record what a member of the household wants or does not want to eat, for the chefs and " \
                         "anyone planning meals: `member` (their name, lowercase), `kind` (allergy, diet, dislike, " \
                         "like: standing; craving, aversion: about right now), `subject` (\"shellfish\", \"cilantro\", " \
                         "\"pickles\", \"spicy food\"), optional `note` and, for a passing one, `until` (YYYY-MM-DD, " \
                         "when it is expected to end). Recording the same thing again updates it rather than " \
                         "doubling it. Returns { preference: #{PREFERENCE}, notice }. Record what a person said, " \
                         "not what you inferred.",
        "kind" => "act",
        "realm" => "household",
        "input_schema" => {
          "type" => "object",
          "properties" => {
            "member" => { "type" => "string", "pattern" => "^[a-z][a-z0-9-]*$", "description" => "The member's name, lowercase" },
            "kind" => { "type" => "string", "enum" => Preference::KINDS },
            "subject" => { "type" => "string", "maxLength" => 120, "description" => "The food, dish, cuisine, or ingredient" },
            "note" => { "type" => %w[string null], "maxLength" => 500, "description" => "In their words, if it helps" },
            "until" => { "type" => %w[string null], "description" => "YYYY-MM-DD: when a craving or aversion should lapse" }
          },
          "required" => %w[member kind subject],
          "additionalProperties" => false
        }
      }.freeze

      def call
        member = require_argument(:member).to_s.strip.downcase
        kind = enum_argument("kind", Preference::KINDS) or raise Error, "kind is required"
        subject = require_argument(:subject).to_s.strip
        until_on = date_argument("until")
        raise Error, "until is in the past" if until_on && until_on < Date.current

        preference = household.preferences.matching(member: member, kind: kind, subject: subject) ||
                     household.preferences.build(member: member, kind: kind, subject: subject, source: "hob:#{agent}")
        preference.note = arguments["note"].presence if arguments.key?("note")
        preference.until_on = until_on if arguments.key?("until")
        preference.save!
        noticed("preference" => Serialize.preference(preference))
      end
    end
  end
end
