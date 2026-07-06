class CreateMealPlans < ActiveRecord::Migration[8.1]
  def change
    create_table :meal_plans do |t|
      t.references :household, null: false, foreign_key: true
      t.date :week_starting, null: false
      t.text :notes

      t.timestamps
    end

    add_index :meal_plans, :week_starting
    add_index :meal_plans, [ :household_id, :week_starting ], unique: true
  end
end
