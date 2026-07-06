class CreateRecipes < ActiveRecord::Migration[8.1]
  def change
    create_table :recipes do |t|
      t.references :household, null: false, foreign_key: true
      t.string :title, null: false
      t.text :description
      t.integer :servings, null: false
      t.integer :prep_time_minutes
      t.integer :cook_time_minutes
      t.integer :total_time_minutes
      t.string :source_url
      t.text :source_notes

      t.timestamps
    end

    add_index :recipes, :title
  end
end
