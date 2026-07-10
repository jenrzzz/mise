class CreateRecipeCaptures < ActiveRecord::Migration[8.1]
  def change
    create_table :recipe_captures do |t|
      t.references :household, null: false, foreign_key: true
      t.references :recipe, foreign_key: true
      t.text :input, null: false
      t.string :status, null: false, default: "pending"
      t.string :error_message

      t.timestamps
    end
  end
end
