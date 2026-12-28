# Several recipes cooked at once: an entree and its sides. Nothing is saved;
# a cook is the recipes asked for, in the order asked, and when each should
# start for them all to be ready together.
class Cook
  MAX = 6

  # `start_after`: minutes after the longest dish starts; nil when the recipe
  # doesn't say how long it takes.
  Dish = Struct.new(:recipe, :minutes, :start_after)

  attr_reader :recipes

  # "3,1,2" (or a list of them) → [3, 1, 2]
  def self.ids(param)
    Array(param).flat_map { |part| part.to_s.split(",") }
                .filter_map { |id| Integer(id, 10, exception: false) }
                .select(&:positive?).uniq.first(MAX)
  end

  def initialize(household, ids)
    found = household.recipes.includes(:tags, :recipe_steps, recipe_ingredients: :ingredient)
                     .where(id: ids.first(MAX)).index_by(&:id)
    @recipes = ids.filter_map { |id| found[id] }
  end

  def ids
    recipes.map(&:id)
  end

  def dishes
    @dishes ||= recipes.map do |recipe|
      minutes = recipe.total_time.to_i
      Dish.new(recipe, minutes, (longest_minutes - minutes if minutes.positive?))
    end
  end

  def longest_minutes
    @longest_minutes ||= recipes.map { |recipe| recipe.total_time.to_i }.max.to_i
  end

  # Worth a schedule: more than one dish, and at least one that says how long it takes.
  def timed?
    recipes.many? && longest_minutes.positive?
  end

  # The dishes that say how long they take, in the order to start them.
  def schedule
    dishes.select(&:start_after).sort_by(&:start_after)
  end
end
