# Someone the household's OIDC provider (Pocket ID) vouched for. mise keeps
# no passwords: a user is the provider's subject, the name it gave, and the
# household they cook in. See docs/AUTH.md.
class User < ApplicationRecord
  belongs_to :household
  has_many :api_keys, dependent: :destroy
  has_many :sign_in_grants, dependent: :destroy

  validates :oidc_subject, presence: true, uniqueness: true
  validates :name, presence: true

  # The user for a completed sign-in (an OmniAuth auth hash), made on their
  # first one. Who may come this far is the provider's to say: the mise
  # client there is limited to the household's group.
  def self.from_sign_in(auth)
    subject = auth.provider.to_s == "oidc" ? auth.uid.to_s : "#{auth.provider}:#{auth.uid}"
    user = find_or_initialize_by(oidc_subject: subject)
    user.household ||= Household.first_or_create!(name: "My Household")
    user.name = auth.info&.name.presence || auth.info&.email.presence || user.name || "Cook"
    user.email = auth.info&.email.presence || user.email
    user.last_signed_in_at = Time.current
    user.save!
    user
  end
end
