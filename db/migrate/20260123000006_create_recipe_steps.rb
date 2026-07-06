class CreateRecipeSteps < ActiveRecord::Migration[8.1]
  def change
    create_table :recipe_steps do |t|
      t.references :recipe, null: false, foreign_key: true
      t.integer :position, null: false
      t.text :instruction, null: false
      t.integer :duration_minutes

      t.timestamps
    end

    add_index :recipe_steps, [ :recipe_id, :position ], unique: true
  end
end
