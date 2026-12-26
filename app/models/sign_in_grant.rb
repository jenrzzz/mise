# The iOS app signing in (ios/, docs/AUTH.md): after a person confirms in the
# browser sheet, mise hands the app a one-time code through its mise://
# redirect, and the app trades it for a key at POST /api/v1/app_sessions. The
# code is good once, for TTL, and only with the verifier behind the app's
# PKCE challenge (RFC 7636, S256), so another app catching the redirect can't
# redeem it. The same shape as hob's SignInGrant.
class SignInGrant < ApplicationRecord
  TTL = 2.minutes
  CHALLENGE_FORMAT = /\A[A-Za-z0-9_-]{43}\z/ # base64url(SHA-256), unpadded

  class Invalid < StandardError; end

  belongs_to :user

  validates :code_digest, :surface, :expires_at, presence: true
  validates :code_challenge, format: { with: CHALLENGE_FORMAT }

  # -> the raw code, for the redirect; only its digest is kept.
  def self.issue!(user:, code_challenge:, surface:)
    where(expires_at: ...1.hour.ago).delete_all
    code = SecureRandom.urlsafe_base64(32)
    create!(user: user, code_challenge: code_challenge, surface: surface,
            code_digest: ApiKey.digest(code), expires_at: TTL.from_now)
    code
  end

  # Burn the code whatever happens, then mint the key. -> [token, grant]
  def self.redeem!(code:, code_verifier:)
    grant = find_by(code_digest: ApiKey.digest(code))
    raise Invalid, "unknown code" if grant.nil?

    burned = where(id: grant.id, redeemed_at: nil).where(expires_at: Time.current..).update_all(redeemed_at: Time.current)
    raise Invalid, "code expired or already used" unless burned == 1
    raise Invalid, "code_verifier does not match" unless grant.verifies?(code_verifier)

    [ ApiKey.rotate!(user: grant.user, surface: grant.surface), grant ]
  end

  def verifies?(verifier)
    return false if verifier.blank?

    challenge = Base64.urlsafe_encode64(Digest::SHA256.digest(verifier.to_s), padding: false)
    ActiveSupport::SecurityUtils.secure_compare(challenge, code_challenge)
  end
end
