module Sentinel
  # What mise offers hob's agents. A handler declares what it is (CAPABILITY:
  # the name, description, kind, realm, and input schema hob shows agents)
  # and does it (#call → a JSON-able Hash). Adding one is a class here and a
  # line in HANDLERS; hob picks it up the next time hob:surface:register
  # runs against the manifest.
  module Capabilities
    HANDLERS = {
      "mise.recipes" => "Sentinel::Capabilities::Recipes",
      "mise.recipe.get" => "Sentinel::Capabilities::RecipeGet",
      "mise.recipe.add" => "Sentinel::Capabilities::RecipeAdd",
      "mise.plan" => "Sentinel::Capabilities::Plan",
      "mise.plan.add" => "Sentinel::Capabilities::PlanAdd",
      "mise.plan.remove" => "Sentinel::Capabilities::PlanRemove",
      "mise.shopping_list" => "Sentinel::Capabilities::ShoppingList",
      "mise.shopping_list.add" => "Sentinel::Capabilities::ShoppingListAdd",
      "mise.shopping_list.check" => "Sentinel::Capabilities::ShoppingListCheck",
      "mise.shopping_list.generate" => "Sentinel::Capabilities::ShoppingListGenerate",
      "mise.chefs.ask" => "Sentinel::Capabilities::ChefsAsk",
      "mise.preferences" => "Sentinel::Capabilities::Preferences",
      "mise.preference.record" => "Sentinel::Capabilities::PreferenceRecord",
      "mise.preference.drop" => "Sentinel::Capabilities::PreferenceDrop"
    }.freeze

    module_function

    def handler(name)
      HANDLERS[name.to_s]&.constantize
    end

    def handlers
      HANDLERS.transform_values(&:constantize)
    end

    # GET /hob/capabilities: what hob registers. No urls and no secret; hob
    # derives the url from where it fetched the manifest and mints the secret.
    def manifest
      { "surface" => SURFACE, "capabilities" => handlers.values.map { |klass| klass::CAPABILITY } }
    end

    class Base
      WEEK = { "type" => "string",
               "description" => "Which week: \"current\" (the default), \"next\", or any date in it, YYYY-MM-DD. " \
                                "Weeks start on Monday" }.freeze
      MEAL_TYPES = PlannedMeal::MEAL_TYPES
      RECIPE_SUMMARY = "{ id, title, description, servings, total_minutes, prep_minutes, cook_minutes, tags, path }".freeze
      MEAL = "{ id, date, day, meal_type, recipe: { id, title } or null, note, servings }".freeze
      ITEM = "{ id, name, quantity, unit, section, checked, notes }".freeze
      PREFERENCE = "{ id, member, kind, subject, note, until, source, recorded_at, ended_at }".freeze

      attr_reader :household, :arguments, :delivery

      # `delivery` is hob's envelope: request, capability, agent, realm,
      # arguments, reason, decided_by, mission.
      def initialize(household, arguments, delivery = {})
        @household = household
        @arguments = (arguments || {}).to_h.deep_stringify_keys
        @delivery = (delivery || {}).to_h
      end

      # Who asked, as hob names it: an agent (marley), or a person whose
      # assistant called (jenner).
      def agent
        delivery["agent"].presence || "hob"
      end

      private

      def require_argument(name)
        value = arguments[name.to_s]
        raise Error, "#{name} is required" if value.blank? && value != false

        value
      end

      def integer_argument(name, required: false)
        value = required ? require_argument(name) : arguments[name.to_s]
        return nil if value.nil? || value == ""
        raise Error, "#{name} must be a whole number, got #{value.inspect}" unless value.to_s.match?(/\A\d+\z/)

        value.to_i
      end

      def date_argument(name, default: nil)
        value = arguments[name.to_s].presence
        return default if value.nil?

        Date.iso8601(value.to_s)
      rescue Date::Error
        raise Error, "#{name} must be a date, YYYY-MM-DD, got #{value.inspect}"
      end

      def enum_argument(name, allowed, default: nil)
        value = arguments[name.to_s].presence
        return default if value.nil?
        raise Error, "#{name} must be one of #{allowed.join(', ')}, got #{value.inspect}" unless allowed.include?(value.to_s)

        value.to_s
      end

      def limit_argument(default:, max:)
        value = integer_argument("limit") || default
        value.clamp(1, max)
      end

      # "current", "next", or a date → the Monday of that week.
      def week_start(value = arguments["week"])
        case value.presence
        when nil, "current", "this" then Date.current.beginning_of_week(:monday)
        when "next" then (Date.current + 7).beginning_of_week(:monday)
        else date_argument("week").beginning_of_week(:monday)
        end
      end

      def noticed(result)
        result.merge("notice" => NOTICE)
      end

      def recipe!(id)
        household.recipes.find_by(id: id) or raise NotFound, "no recipe with id #{id.inspect}"
      end
    end
  end
end
