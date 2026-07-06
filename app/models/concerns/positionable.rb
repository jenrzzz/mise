module Positionable
  extend ActiveSupport::Concern

  included do
    scope :positioned, -> { order(position: :asc) }

    before_validation :set_default_position, on: :create
  end

  private

  def set_default_position
    return if position.present?

    self.position = next_position
  end

  def next_position
    scope = position_scope
    max_position = scope.maximum(:position) || 0
    max_position + 1
  end

  def position_scope
    raise NotImplementedError, "Subclasses must define #position_scope"
  end
end
