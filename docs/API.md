# The API

What the iOS app (`ios/`) speaks: JSON under `/api/v1`, with a device's key
(docs/AUTH.md) on every request.

```
Authorization: Bearer mise_…
```

Anything that isn't 2xx is `{ "error": "…" }`: 401 without a working key, 404
for a thing that isn't there, 422 for the caller's mistake, 503 when the
chefs are needed and the server has no `ANTHROPIC_API_KEY`. Recipes, plans,
lists and items have the shapes hob's agents get (`Sentinel::Serialize`):
dates as `YYYY-MM-DD`, quantities as numbers.

| | |
|---|---|
| `POST /app_sessions { code, code_verifier }` | trade a sign-in code for a key (no key needed) |
| `GET /session` | `{ user, household, surface, ai, companions }` |
| `DELETE /session` | sign out: the key stops working |
| `GET /recipes?q=&tag=&quick=1&page=` | `{ recipes, total, next_page, tags }`, 30 a page |
| `GET /recipes/:id` | the recipe, with ingredients and steps |
| `DELETE /recipes/:id` | |
| `POST /recipes/capture { input }` | 202 a capture: a link, pasted text or a description, for the chefs to write up |
| `GET /recipe_captures` | `{ captures }`: the ones still going, or failed in the last hour |
| `GET /recipe_captures/:id` | `{ id, status, input, error, recipe }` |
| `POST /recipes/:id/refine { instruction }` | `{ summary, recipe }`; the chefs rewrite it, which can take a minute |
| `GET /cook?recipes=3,1,2` | `{ dishes: [{ recipe, minutes, start_after_minutes }], longest_minutes }`: several recipes to cook at once, in the order asked; a dish starts `start_after_minutes` after the longest one for them to be ready together (null when it doesn't say how long it takes) |
| `POST /recipes/:id/plan { today }` | `{ date, day, plan }`: onto this week's next open dinner |
| `GET /plan/:date` | the week holding that date, every day of it (today without one) |
| `POST /meal_plans/:id/planned_meals { recipe_id, date, meal_type, servings, notes }` | the plan as it now stands |
| `DELETE /meal_plans/:id/planned_meals/:id` | the plan as it now stands |
| `POST /meal_plans/:id/shopping_list` | (re)build the week's list from its plan |
| `GET /shopping_lists` | `{ in_progress, completed }` |
| `GET /shopping_lists/:id` | the list, its items, and `sections` in store order |
| `PATCH /shopping_lists/:id { status }` | `completed` or `active` |
| `POST /shopping_lists/:id/items { name, quantity, unit, section, notes }` | the list as it now stands |
| `PATCH /shopping_lists/:id/items/:id { checked }` | says which way, so a retry can't undo it |
| `DELETE /shopping_lists/:id/items/:id` | the list as it now stands |
| `GET /chat?context_type=&context_id=` | the conversation: the kitchen's, or the one about a `recipe` or `meal_plan` |
| `POST /chat/messages { content, context_type, context_id }` | 201 the conversation, now `replying` |
| `POST /chats/:id/archive` | 204; put away, and `GET /chat` starts a new one |
| `POST /chats/:id/restore` | the conversation, current again; the one it replaces is archived. 422 if its recipe or week is gone |
| `DELETE /chats/:id` | 204; the conversation and its messages are gone for good, archived or not |
| `GET /chat_archives` | `{ archives: [{ id, title, opening, message_count, archived_at }] }`, newest first |
| `GET /chat_archives/:id` | an archived conversation, to read; `restorable` says whether it can be picked up again |

The chefs answer in the background. While a conversation is `replying`, ask
for it again every second or so; `draft` is what they have said so far.
