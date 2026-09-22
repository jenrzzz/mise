# One thing one member of the household feels about food: a standing
# allergy, diet, like, or dislike, or a passing craving or aversion. The
# companions read the active ones before suggesting anything; hob's agents
# record and end them through the sentinel (docs/HOB.md). Nothing here is
# deleted: what no longer holds is ended, with who ended it.
class Preference < ApplicationRecord
  KINDS = %w[allergy diet dislike like craving aversion].freeze
  # Kinds that describe right now rather than the person; they end on their
  # own when `until_on` passes.
  PASSING = %w[craving aversion].freeze
  MEMBER_FORMAT = /\A[a-z][a-z0-9-]*\z/

  belongs_to :household

  validates :member, presence: true, format: { with: MEMBER_FORMAT, message: "is a lowercase name like tessa" }
  validates :kind, inclusion: { in: KINDS }
  validates :subject, presence: true, length: { maximum: 120 }
  validates :note, length: { maximum: 500 }, allow_nil: true
  validates :source, presence: true

  before_validation { self.member = member.to_s.strip.downcase; self.subject = subject.to_s.strip }

  scope :active, -> { where(ended_at: nil).where("until_on IS NULL OR until_on >= ?", Date.current) }
  scope :ended, -> { where.not(ended_at: nil).or(where("until_on < ?", Date.current)) }
  scope :for_member, ->(member) { where(member: member.to_s.strip.downcase) }
  scope :ordered, -> { order(:member, :kind, :subject) }

  # The active preference that says the same thing, if there is one, so
  # recording "tessa craves pickles" twice is one row.
  def self.matching(member:, kind:, subject:)
    active.for_member(member).where(kind: kind).where("LOWER(subject) = ?", subject.to_s.strip.downcase).first
  end

  def active?
    ended_at.nil? && (until_on.nil? || until_on >= Date.current)
  end

  def passing?
    PASSING.include?(kind)
  end

  def end!(by:)
    update!(ended_at: Time.current, ended_by: by)
  end

  # "craving: pickles (until Oct 1) — the sour kind"
  def to_s
    text = +"#{kind}: #{subject}"
    text << " (until #{until_on.strftime('%b %-d')})" if until_on
    text << " — #{note}" if note.present?
    text
  end
end
