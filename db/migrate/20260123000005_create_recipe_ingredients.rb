class CreateRecipeIngredients < ActiveRecord::Migration[8.1]
  def change
    create_table :recipe_ingredients do |t|
      t.references :recipe, null: false, foreign_key: true
      t.references :ingredient, null: false, foreign_key: true
      t.decimal :quantity, precision: 10, scale: 3
      t.string :unit
      t.string :preparation
      t.integer :position, null: false
      t.boolean :optional, default: false, null: false

      t.timestamps
    end

    add_index :recipe_ingredients, [ :recipe_id, :position ], unique: true
  end
end
