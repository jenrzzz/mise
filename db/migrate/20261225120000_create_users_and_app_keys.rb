# Who can sign in (docs/AUTH.md): a person the household's OIDC provider
# vouches for, the keys their phones hold, and the one-time codes the iOS
# app trades for one.
class CreateUsersAndAppKeys < ActiveRecord::Migration[8.1]
  def change
    create_table :users do |t|
      t.references :household, null: false, foreign_key: true
      t.string :oidc_subject, null: false
      t.string :name, null: false
      t.string :email
      t.datetime :last_signed_in_at
      t.timestamps
      t.index :oidc_subject, unique: true
    end

    create_table :api_keys do |t|
      t.references :user, null: false, foreign_key: true
      t.string :surface, null: false
      t.string :token_digest, null: false
      t.datetime :last_used_at
      t.timestamps
      t.index :token_digest, unique: true
    end

    create_table :sign_in_grants do |t|
      t.references :user, null: false, foreign_key: true
      t.string :code_digest, null: false
      t.string :code_challenge, null: false
      t.string :surface, null: false
      t.datetime :expires_at, null: false
      t.datetime :redeemed_at
      t.timestamps
      t.index :code_digest, unique: true
    end
  end
end
