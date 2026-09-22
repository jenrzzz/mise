# What each member of the household wants, will not eat, or is craving or
# avoiding right now (docs/HOB.md). Recorded by a person in mise or by an
# agent through hob's sentinel; read by the companions before they suggest
# anything. Nothing is deleted: a preference that no longer holds is ended.
class CreatePreferences < ActiveRecord::Migration[8.1]
  def change
    create_table :preferences do |t|
      t.references :household, null: false, foreign_key: true
      t.string :member, null: false
      t.string :kind, null: false
      t.string :subject, null: false
      t.text :note
      t.date :until_on
      t.string :source, null: false, default: "app"
      t.datetime :ended_at
      t.string :ended_by
      t.timestamps
    end

    add_index :preferences, [ :household_id, :member ]
    add_index :preferences, [ :household_id, :ended_at ]
  end
end
