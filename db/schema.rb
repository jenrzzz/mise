# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2026_12_27_120000) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"
  enable_extension "vector"

  create_table "ai_usage_events", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "household_id"
    t.integer "input_tokens"
    t.string "model", null: false
    t.integer "output_tokens"
    t.string "ref"
    t.string "role", null: false
    t.string "surface", default: "mise", null: false
    t.index ["created_at"], name: "index_ai_usage_events_on_created_at"
    t.index ["household_id"], name: "index_ai_usage_events_on_household_id"
    t.index ["role"], name: "index_ai_usage_events_on_role"
  end

  create_table "api_keys", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "surface", null: false
    t.string "token_digest", null: false
    t.datetime "last_used_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["token_digest"], name: "index_api_keys_on_token_digest", unique: true
    t.index ["user_id"], name: "index_api_keys_on_user_id"
  end

  create_table "chat_messages", force: :cascade do |t|
    t.bigint "chat_session_id", null: false
    t.text "content", null: false
    t.datetime "created_at", null: false
    t.jsonb "metadata", default: {}, null: false
    t.string "role", null: false
    t.string "speaker"
    t.index ["chat_session_id", "created_at"], name: "index_chat_messages_on_chat_session_id_and_created_at"
    t.index ["chat_session_id"], name: "index_chat_messages_on_chat_session_id"
  end

  create_table "chat_sessions", force: :cascade do |t|
    t.bigint "context_id"
    t.string "context_type", default: "freeform", null: false
    t.datetime "created_at", null: false
    t.bigint "household_id", null: false
    t.string "source", default: "app", null: false
    t.string "title"
    t.datetime "updated_at", null: false
    t.datetime "archived_at"
    t.index ["household_id", "context_type", "context_id"], name: "idx_on_household_id_context_type_context_id_d0fb2941a9"
    t.index ["household_id", "source"], name: "index_chat_sessions_on_household_id_and_source"
    t.index ["household_id"], name: "index_chat_sessions_on_household_id"
  end

  create_table "households", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "name", null: false
    t.datetime "updated_at", null: false
  end

  create_table "ingredients", force: :cascade do |t|
    t.string "category", null: false
    t.datetime "created_at", null: false
    t.string "default_unit"
    t.string "name", null: false
    t.boolean "pantry_staple", default: false, null: false
    t.integer "shelf_life_days"
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_ingredients_on_category"
    t.index ["name"], name: "index_ingredients_on_name", unique: true
  end

  create_table "meal_plans", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "household_id", null: false
    t.text "notes"
    t.datetime "updated_at", null: false
    t.date "week_starting", null: false
    t.index ["household_id", "week_starting"], name: "index_meal_plans_on_household_id_and_week_starting", unique: true
    t.index ["household_id"], name: "index_meal_plans_on_household_id"
    t.index ["week_starting"], name: "index_meal_plans_on_week_starting"
  end

  create_table "planned_meals", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.date "date", null: false
    t.bigint "meal_plan_id", null: false
    t.string "meal_type", null: false
    t.text "notes"
    t.bigint "recipe_id"
    t.integer "servings"
    t.datetime "updated_at", null: false
    t.index ["date"], name: "index_planned_meals_on_date"
    t.index ["meal_plan_id", "date", "meal_type"], name: "index_planned_meals_on_meal_plan_id_and_date_and_meal_type"
    t.index ["meal_plan_id"], name: "index_planned_meals_on_meal_plan_id"
    t.index ["recipe_id"], name: "index_planned_meals_on_recipe_id"
  end

  create_table "preferences", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.datetime "ended_at"
    t.string "ended_by"
    t.bigint "household_id", null: false
    t.string "kind", null: false
    t.string "member", null: false
    t.text "note"
    t.string "source", default: "app", null: false
    t.string "subject", null: false
    t.date "until_on"
    t.datetime "updated_at", null: false
    t.index ["household_id", "ended_at"], name: "index_preferences_on_household_id_and_ended_at"
    t.index ["household_id", "member"], name: "index_preferences_on_household_id_and_member"
    t.index ["household_id"], name: "index_preferences_on_household_id"
  end

  create_table "recipe_captures", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "error_message"
    t.bigint "household_id", null: false
    t.text "input", null: false
    t.bigint "recipe_id"
    t.string "status", default: "pending", null: false
    t.datetime "updated_at", null: false
    t.index ["household_id"], name: "index_recipe_captures_on_household_id"
    t.index ["recipe_id"], name: "index_recipe_captures_on_recipe_id"
  end

  create_table "recipe_ingredients", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "ingredient_id", null: false
    t.boolean "optional", default: false, null: false
    t.integer "position", null: false
    t.string "preparation"
    t.decimal "quantity", precision: 10, scale: 3
    t.bigint "recipe_id", null: false
    t.string "unit"
    t.datetime "updated_at", null: false
    t.index ["ingredient_id"], name: "index_recipe_ingredients_on_ingredient_id"
    t.index ["recipe_id", "position"], name: "index_recipe_ingredients_on_recipe_id_and_position", unique: true
    t.index ["recipe_id"], name: "index_recipe_ingredients_on_recipe_id"
  end

  create_table "recipe_steps", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.integer "duration_minutes"
    t.text "instruction", null: false
    t.integer "position", null: false
    t.bigint "recipe_id", null: false
    t.datetime "updated_at", null: false
    t.index ["recipe_id", "position"], name: "index_recipe_steps_on_recipe_id_and_position", unique: true
    t.index ["recipe_id"], name: "index_recipe_steps_on_recipe_id"
  end

  create_table "recipe_tags", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "recipe_id", null: false
    t.bigint "tag_id", null: false
    t.datetime "updated_at", null: false
    t.index ["recipe_id", "tag_id"], name: "index_recipe_tags_on_recipe_id_and_tag_id", unique: true
    t.index ["recipe_id"], name: "index_recipe_tags_on_recipe_id"
    t.index ["tag_id"], name: "index_recipe_tags_on_tag_id"
  end

  create_table "recipes", force: :cascade do |t|
    t.integer "cook_time_minutes"
    t.datetime "created_at", null: false
    t.text "description"
    t.bigint "household_id", null: false
    t.integer "prep_time_minutes"
    t.integer "servings", null: false
    t.text "source_notes"
    t.string "source_url"
    t.string "title", null: false
    t.integer "total_time_minutes"
    t.datetime "updated_at", null: false
    t.index ["household_id"], name: "index_recipes_on_household_id"
    t.index ["title"], name: "index_recipes_on_title"
  end

  create_table "shopping_items", force: :cascade do |t|
    t.boolean "checked", default: false, null: false
    t.datetime "created_at", null: false
    t.bigint "ingredient_id"
    t.string "name"
    t.text "notes"
    t.integer "position"
    t.decimal "quantity", precision: 10, scale: 3
    t.bigint "shopping_list_id", null: false
    t.string "store_section"
    t.string "unit"
    t.datetime "updated_at", null: false
    t.index ["ingredient_id"], name: "index_shopping_items_on_ingredient_id"
    t.index ["shopping_list_id", "checked"], name: "index_shopping_items_on_shopping_list_id_and_checked"
    t.index ["shopping_list_id"], name: "index_shopping_items_on_shopping_list_id"
    t.index ["store_section"], name: "index_shopping_items_on_store_section"
  end

  create_table "shopping_lists", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "household_id", null: false
    t.bigint "meal_plan_id"
    t.string "name"
    t.string "status", default: "draft", null: false
    t.datetime "updated_at", null: false
    t.index ["household_id"], name: "index_shopping_lists_on_household_id"
    t.index ["meal_plan_id"], name: "index_shopping_lists_on_meal_plan_id"
    t.index ["status"], name: "index_shopping_lists_on_status"
  end

  create_table "sign_in_grants", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "code_digest", null: false
    t.string "code_challenge", null: false
    t.string "surface", null: false
    t.datetime "expires_at", null: false
    t.datetime "redeemed_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["code_digest"], name: "index_sign_in_grants_on_code_digest", unique: true
    t.index ["user_id"], name: "index_sign_in_grants_on_user_id"
  end

  create_table "tags", force: :cascade do |t|
    t.string "category", null: false
    t.datetime "created_at", null: false
    t.string "name", null: false
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_tags_on_category"
    t.index ["name", "category"], name: "index_tags_on_name_and_category", unique: true
    t.index ["name"], name: "index_tags_on_name"
  end

  create_table "users", force: :cascade do |t|
    t.bigint "household_id", null: false
    t.string "oidc_subject", null: false
    t.string "name", null: false
    t.string "email"
    t.datetime "last_signed_in_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["household_id"], name: "index_users_on_household_id"
    t.index ["oidc_subject"], name: "index_users_on_oidc_subject", unique: true
  end

  add_foreign_key "ai_usage_events", "households"
  add_foreign_key "api_keys", "users"
  add_foreign_key "chat_messages", "chat_sessions"
  add_foreign_key "chat_sessions", "households"
  add_foreign_key "meal_plans", "households"
  add_foreign_key "planned_meals", "meal_plans"
  add_foreign_key "planned_meals", "recipes"
  add_foreign_key "preferences", "households"
  add_foreign_key "recipe_captures", "households"
  add_foreign_key "recipe_captures", "recipes"
  add_foreign_key "recipe_ingredients", "ingredients"
  add_foreign_key "recipe_ingredients", "recipes"
  add_foreign_key "recipe_steps", "recipes"
  add_foreign_key "recipe_tags", "recipes"
  add_foreign_key "recipe_tags", "tags"
  add_foreign_key "recipes", "households"
  add_foreign_key "shopping_items", "ingredients"
  add_foreign_key "shopping_items", "shopping_lists"
  add_foreign_key "shopping_lists", "households"
  add_foreign_key "shopping_lists", "meal_plans"
  add_foreign_key "sign_in_grants", "users"
  add_foreign_key "users", "households"
end
