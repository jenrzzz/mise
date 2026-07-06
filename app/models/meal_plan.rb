class MealPlan < ApplicationRecord
  belongs_to :household

  has_many :planned_meals, dependent: :destroy
  has_many :recipes, through: :planned_meals
  has_many :shopping_lists, dependent: :nullify

  validates :week_starting, presence: true, uniqueness: { scope: :household_id }
  validate :week_starting_is_monday

  scope :by_household, ->(household) { where(household: household) }
  scope :for_week, ->(date) { where(week_starting: date.beginning_of_week(:monday)) }
  scope :current, -> { for_week(Date.current) }
  scope :upcoming, -> { where("week_starting >= ?", Date.current.beginning_of_week(:monday)) }

  def week_ending
    week_starting + 6.days
  end

  def week_range
    week_starting..week_ending
  end

  def meals_for_date(date)
    planned_meals.where(date: date).order(:meal_type)
  end

  # First day in the week (from `from` onward) without that meal planned;
  # falls back to the start of the searchable range.
  def next_open_date(meal_type: "dinner", from: Date.current)
    start = from.clamp(week_starting, week_ending)
    taken = planned_meals.by_meal_type(meal_type).pluck(:date)
    (start..week_ending).find { |date| taken.exclude?(date) } || start
  end

  def to_s
    "Week of #{week_starting.strftime('%B %d, %Y')}"
  end

  private

  def week_starting_is_monday
    return unless week_starting.present?
    return if week_starting.monday?

    errors.add(:week_starting, "must be a Monday")
  end
end
