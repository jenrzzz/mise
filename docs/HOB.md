# mise ⇄ hob alignment

hob (~/Source/hob/DESIGN.md) is the household LLM substrate mise will
eventually sit on. hob doesn't exist yet (design doc + gem stub), so mise v2
implements the pieces it needs **in hob's shape**, keeping the migration a
seam-swap rather than a rewrite. Per hob's own sequencing, mise moves over in
hob v2, with this chat as the assembly pipeline's proving ground.

## What mise built hob-shaped

| mise piece | hob plane | migration story |
|---|---|---|
| `AIGateway` (model roles via `MISE_AI_MODEL_*`, `chat(role:)`) | Gateway — "model roles, not model IDs" | becomes `Hob::Client#chat(role:)`; role mapping moves to hob config |
| `ai_usage_events` ledger | Gateway usage ledger | rows migrate into hob's `usage_events`; mise stops writing its own |
| `ChatSession` / `ChatMessage` (linear log, `context_type`+`context_id`, speaker attribution, event rows) | Conversation plane (message DAG) | linear history imports as a single-branch DAG; content hashes computed at import |
| `Companions::PERSONAS` + `SystemPrompt` | Personas + assembly pipeline persona stage | prompt material becomes hob persona records (Saffron, Maggie) |
| `Companions::ContextBuilder` | Assembly pipeline surface-context stage | mise registers a context template with hob and passes `{recipe_id:}` etc. |
| `Companions::Tools::*` (search_recipes, add_to_meal_plan, add_to_shopping_list, save_recipe) | Execution fabric — app-hosted webhook tools | same schemas re-registered in hob's tool registry with `sink_realm: household`; mise exposes them as signed webhooks |
| `RecipeAI` extract/refine | Gateway `complete` with schema | `hob.complete(role: "extractor", schema: RECIPE_SCHEMA, ...)` |

## Deliberately not adopted (yet)

- **Realms / RLS** — mise is a single-realm (`household`) surface; realm
  enforcement is hob's job, on hob's Postgres. Nothing in mise's schema blocks
  it: hob reads mise data through tools, never the other way.
- **Message DAG / branches / swipes** — a linear log is right for kitchen
  chat. The DAG lives in hob; import is cheap because messages here are
  append-only and never edited.
- **History summarization** — `Responder::HISTORY_LIMIT` truncates instead.
  hob's budget-aware history stage replaces it.
- **Memory graph** — "Jenner hates cilantro" belongs in hob's entity graph
  with provenance, not in a mise table. Until then the companions only know
  what's in the conversation and the surface context.

## Tool sink notes (for hob's IFC gate)

All four companion tools write to `household`-visible surfaces (meal plan,
shopping list, recipe collection). When these become hob webhook tools they
should be registered `sink_realm: household` — meaning any conversation
tainted above `household` (e.g. kat's companion) needs gate confirmation to
call them. mise's own chat is `household`-clearance, so it never trips.
