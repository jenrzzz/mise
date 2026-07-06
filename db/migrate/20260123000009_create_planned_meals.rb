class CreatePlannedMeals < ActiveRecord::Migration[8.1]
  def change
    create_table :planned_meals do |t|
      t.references :meal_plan, null: false, foreign_key: true
      t.references :recipe, foreign_key: true
      t.date :date, null: false
      t.string :meal_type, null: false
      t.integer :servings
      t.text :notes

      t.timestamps
    end

    add_index :planned_meals, [ :meal_plan_id, :date, :meal_type ]
    add_index :planned_meals, :date
  end
end
