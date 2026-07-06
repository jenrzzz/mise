class ShoppingList < ApplicationRecord
  STATUSES = %w[draft active completed].freeze

  belongs_to :household
  belongs_to :meal_plan, optional: true

  has_many :shopping_items, dependent: :destroy

  validates :status, presence: true, inclusion: { in: STATUSES }

  scope :by_household, ->(household) { where(household: household) }
  scope :draft, -> { where(status: "draft") }
  scope :active, -> { where(status: "active") }
  scope :completed, -> { where(status: "completed") }
  scope :in_progress, -> { where(status: %w[draft active]) }

  def display_name
    return name if name.present?
    return "Week of #{meal_plan.week_starting.strftime('%B %d')}" if meal_plan.present?

    "Shopping List ##{id}"
  end

  def draft?
    status == "draft"
  end

  def active?
    status == "active"
  end

  def completed?
    status == "completed"
  end

  def activate!
    update!(status: "active")
  end

  def complete!
    update!(status: "completed")
  end

  def unchecked_items
    shopping_items.where(checked: false)
  end

  def checked_items
    shopping_items.where(checked: true)
  end

  def progress_percentage
    total = shopping_items.count
    return 0 if total.zero?

    (checked_items.count.to_f / total * 100).round
  end

  def items_by_section
    shopping_items.group_by(&:effective_section)
  end
end
