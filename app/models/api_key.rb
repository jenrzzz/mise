# A device's key to the API (Api::V1::BaseController): what the iOS app holds
# after signing in. Shown once, kept only as a digest. One per person per
# surface ("app:Jenner's iPhone"): signing in again from the same device
# replaces it.
class ApiKey < ApplicationRecord
  belongs_to :user

  validates :token_digest, presence: true, uniqueness: true
  validates :surface, presence: true

  # -> the raw token; the user's older keys for that surface are revoked.
  def self.rotate!(user:, surface:)
    token = "mise_#{SecureRandom.hex(24)}"
    transaction do
      user.api_keys.where(surface: surface).destroy_all
      create!(user: user, surface: surface, token_digest: digest(token))
    end
    token
  end

  def self.authenticate(token)
    return nil if token.blank?

    find_by(token_digest: digest(token))
  end

  def self.digest(token)
    Digest::SHA256.hexdigest(token.to_s)
  end

  # Once an hour is enough to tell a key in use from a forgotten one.
  def used!
    touch(:last_used_at) if last_used_at.nil? || last_used_at < 1.hour.ago
  end
end
