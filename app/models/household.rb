class Household < ApplicationRecord
  has_many :recipes, dependent: :destroy
  has_many :recipe_captures, dependent: :destroy
  has_many :meal_plans, dependent: :destroy
  has_many :shopping_lists, dependent: :destroy
  has_many :chat_sessions, dependent: :destroy
  has_many :preferences, dependent: :destroy
  has_many :ai_usage_events, dependent: :nullify

  validates :name, presence: true
end
