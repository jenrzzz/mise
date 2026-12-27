---

# MISE - Meals, Ingredients, Shopping, Eating

*Mise en place — everything in its place.*

A meal planning companion for home cooks who want structure without rigidity, guidance without condescension, and a system that survives the chaos of real family life.

**Live at:** `mise.amber.place`

---

## Philosophy

Meal planning apps fail because they demand perfection. Every ingredient tracked, every meal logged, every deviation a guilt trip. MISE assumes you're a real person with a real life—maybe a newborn screaming, maybe just tired—and meets you where you are.

The system should be useful with patchy data. "You might be low on eggs" beats "error: egg_count undefined."

---

## The Companions

Two AI personalities guide your kitchen:

### Chef Saffron
Former Michelin-starred chef. Obsessed with the sensory experience of food—how it smells while it cooks, how textures play together, why resting the meat actually matters. She'll teach you technique, push you to try something ambitious on a Saturday, and never let you serve something underseasoned.

### Maggie
Saffron's mother. Forty years of feeding a family on a budget and a schedule. She knows which corners to cut and which to protect. Batch cooking, freezer strategy, "the kids won't notice if you use dried herbs." She's not here to impress anyone. She's here to get dinner on the table.

They collaborate. They argue. Saffron wants fresh tarragon; Maggie points out you have a newborn and dried is fine. The tension between aspiration and pragmatism is the point.

---

## Core Features

### Recipe Management
- Structured recipe storage with ingredients, steps, timing, tags
- Import from URL with AI extraction
- Conversational refinement: "Make this dairy-free" / "Scale to 8 servings"
- Ask questions mid-cook: "What does 'fold gently' actually mean?"
- Companion commentary on recipes: technique tips, substitution ideas, make-ahead notes

### Meal Planning
- Weekly calendar view
- Drag recipes onto days/meals
- Companion suggestions based on what's in season, what you haven't made lately, what uses up that spinach before it wilts
- Batch cooking mode: "Give me 3 meals I can prep Sunday"
- Balance nudges: "That's a lot of pasta this week"

### Shopping Lists
- Auto-generated from meal plan
- Consolidated across recipes (one entry for "2.5 lbs chicken thighs" not three separate lines)
- Organized by store section
- Shareable with household members
- Check-off syncs across devices

### Inventory (Gentle)
Inventory tracking that doesn't punish you for forgetting:

- **Inference-based:** Checked off shopping item → you have it. Cooked a recipe → those ingredients decremented.
- **Receipt scanning:** Snap your receipt post-shopping. AI extracts items, quantities, rough prices. Cross-references your list.
- **Pantry staples:** Tracked loosely. "Flag when low" not "you have exactly 340g flour."
- **Expiration awareness:** Fresh stuff from Sunday's shop expires by next Sunday. Gentle nudges, not guilt.
- **Graceful gaps:** Missing data → wider suggestions, not errors.

### Contextual Chat
Conversations tied to context:
- Chatting on a recipe page → companions see that recipe
- Chatting on meal plan → they see your week
- Freeform chat → general cooking questions, technique, "what should I make tonight"

Chat history persists. You can pick up where you left off: "Remember that carbonara variation we talked about?"

**Archive** puts a conversation away and starts a fresh one; archived chats can be read, picked back up, or deleted. **Clear** deletes the current one for good. Either way the companions start over: they only remember the conversation they are in.

---

## New Parent Mode

Because you're building this with Solan arriving in April:

- **15 minutes or less** filter
- **One-handed cooking** tag (real ones know)
- **Freezer-friendly** bulk cooking emphasis
- **"Just defrost something"** quick suggestions
- **Minimal dishes** sorting
- **Batch prep** scheduling around nap time
- **Graceful degradation** everywhere—the app stays useful even when you're barely keeping up

---

## Data Model (Initial Sketch)

```
Recipe
├── title, description, servings
├── prep_time, cook_time, total_time
├── source_url, source_notes
├── has_many :recipe_ingredients
├── has_many :recipe_steps
├── has_many :tags

Ingredient
├── name, category (produce, protein, pantry, dairy, etc.)
├── default_unit
├── shelf_life_days
├── pantry_staple: boolean

RecipeIngredient
├── recipe_id, ingredient_id
├── quantity, unit, preparation_notes

RecipeStep
├── recipe_id, position
├── instruction, duration_minutes, technique_tags

MealPlan
├── week_starting: date
├── household_id
├── has_many :planned_meals

PlannedMeal
├── meal_plan_id, recipe_id
├── date, meal_type (breakfast, lunch, dinner, snack)
├── servings, notes

ShoppingList
├── meal_plan_id (optional)
├── status (draft, active, completed)
├── has_many :shopping_items

ShoppingItem
├── shopping_list_id, ingredient_id
├── quantity, unit, checked: boolean
├── store_section, notes

Pantry
├── household_id, ingredient_id
├── approximate_quantity, unit
├── acquired_on, expires_on (estimated)
├── status (stocked, low, out)

ChatSession
├── context_type (recipe, meal_plan, freeform)
├── context_id
├── has_many :messages
```

---

## Technical Stack

- **Rails 8** — same patterns as KAT, convention over configuration
- **SQLite** — simple, portable, enough for household scale
- **Turbo + Stimulus** — reactive UI without the SPA complexity
- **Solid Queue** — background jobs for AI calls, receipt processing
- **Claude API** — companion conversations, recipe extraction, receipt parsing

---

## Companion Integration

- System prompts define Chef Safffron and Maggie's personalities
- Context injection based on current page/recipe/meal plan
- Conversation memory within sessions
- Structured extraction when companions generate recipes (JSON mode)
- Tool calls for actions: `save_recipe`, `add_to_meal_plan`, `add_to_shopping_list`

---

## hob

The household's agents (Tessa's Muse, Jenner's, a person's own Claude Code)
reach the kitchen through [hob](https://github.com/jenrzzz/hob)'s sentinel:
recipes, the week's plan, the shopping list, each member's cravings and
aversions, and a word with the chefs, as `mise.*` capabilities mise hosts
itself and hob delivers to with a signed POST. [docs/HOB.md](docs/HOB.md)
is the contract.

## iOS

[`ios/`](ios/README.md) is the native app: recipes, the plan, the shopping
list and the chefs in SwiftUI, and a share extension that sends links and
recipe text to the chefs. It speaks the JSON API under `/api/v1`
([docs/API.md](docs/API.md)) with a key it gets by signing in.

## Signing in

Through the household's OIDC provider (Pocket ID), for the site and the app
alike. [docs/AUTH.md](docs/AUTH.md) has the setup and how the app gets its key.

## Future Ideas

- **Household members** — Tessa can add to the list, check things off, see the plan
- **Dietary constraints** — allergies and preferences are recorded (`preferences`, and the chefs read them); auto-filtering recipes by them is not
- **Cost tracking** — receipt data builds price history, budget awareness
- **Nutrition awareness** — gentle, not preachy
- **Leftover tracking** — "You have half that roast chicken, here's what to do with it"
- **Kitchen timer integration** — companion walks you through steps in real-time
- **Voice mode** — hands covered in flour, just talk

---

## The Name

*Mise en place* — the chef's practice of preparing and organizing all ingredients before cooking. MISE is that philosophy expanded to your whole week. Know what you're making. Know what you need. Have it ready.

Everything in its place. Including dinner.

---
