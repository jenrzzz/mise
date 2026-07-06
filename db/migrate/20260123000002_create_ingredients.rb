class CreateIngredients < ActiveRecord::Migration[8.1]
  def change
    create_table :ingredients do |t|
      t.string :name, null: false
      t.string :category, null: false
      t.string :default_unit
      t.integer :shelf_life_days
      t.boolean :pantry_staple, default: false, null: false

      t.timestamps
    end

    add_index :ingredients, :name, unique: true
    add_index :ingredients, :category
  end
end
