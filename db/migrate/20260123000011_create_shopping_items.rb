class CreateShoppingItems < ActiveRecord::Migration[8.1]
  def change
    create_table :shopping_items do |t|
      t.references :shopping_list, null: false, foreign_key: true
      t.references :ingredient, foreign_key: true
      t.string :name
      t.decimal :quantity, precision: 10, scale: 3
      t.string :unit
      t.boolean :checked, null: false, default: false
      t.string :store_section
      t.text :notes
      t.integer :position

      t.timestamps
    end

    add_index :shopping_items, [ :shopping_list_id, :checked ]
    add_index :shopping_items, :store_section
  end
end
