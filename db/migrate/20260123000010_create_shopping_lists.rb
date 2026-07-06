class CreateShoppingLists < ActiveRecord::Migration[8.1]
  def change
    create_table :shopping_lists do |t|
      t.references :household, null: false, foreign_key: true
      t.references :meal_plan, foreign_key: true
      t.string :name
      t.string :status, null: false, default: "draft"

      t.timestamps
    end

    add_index :shopping_lists, :status
  end
end
