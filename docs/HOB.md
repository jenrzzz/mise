# mise ⇄ hob

hob (`~/src/hob`, SENTINEL.md) is the household's LLM substrate and the door
its agents come through: Tessa's Muse (marley), Jenner's (skipsy), a person's
own Claude Code. None of them reach mise directly. They ask hob's **sentinel**
for a capability, hob decides (allow, review, confirm, deny) at the agent's
clearance, and what was allowed arrives here as one signed POST. mise runs it
against the household and answers JSON, which becomes the request's result.

## The door

```
GET  /hob/capabilities         the manifest: { surface: "mise", capabilities: [{ name, description, kind, realm, input_schema }] },
                               signed with mise's plugin key once hob has handed it one
POST /hob/capabilities/:name   a delivery from hob's sentinel, signed
```

A delivery is `{ request, capability, agent, realm, arguments, reason,
decided_by, mission }` with

```
X-Hob-Signature: t=<unix seconds>,v1=<hex HMAC-SHA256(HOB_WEBHOOK_SECRET, "<t>.<raw body>")>
```

`SentinelController` verifies the signature before it reads the body as
anything (five minutes of tolerance, constant-time compare; the same check as
`Hob::Webhook.verify` in hob's client gem), answers 503 until
`HOB_WEBHOOK_SECRET` is set at all, and otherwise hands the arguments to the
handler named. A 2xx JSON body is the capability's result. Anything else is
`{ error }` and fails the request with that message: 404 for a thing that is
not there (`Sentinel::NotFound`), 422 for the caller's mistake
(`Sentinel::Error`, a validation, a bad date), 503 when mise cannot do it
right now (`Sentinel::Unavailable`: no AI key, a model that failed).

While hob rotates the secret it signs each delivery with both the old one
and the new one, so `Signature.verify` accepts any matching `v1`.

hob mints every credential and sets it from its side:

```sh
bin/rails "hob:surface:register[mise,https://mise.amber.place]" APP=<mise's coolify app uuid>   # on hob, once
bin/rails "hob:surface:rotate[mise]" APP=<mise's coolify app uuid>                               # on hob, to rotate
```

Registering fetches the manifest, registers a webhook capability per entry
at `/hob/capabilities/<name>`, and sets on this app (`docker-compose.coolify.yml`
passes them through):

| variable | what it is |
|---|---|
| `HOB_WEBHOOK_SECRET` | what hob signs deliveries with; mise verifies |
| `HOB_PLUGIN_KEY` | mise's own key: it signs what mise tells hob |
| `HOB_PLUGIN_ID` | mise's installation id at hob (`mise`) |
| `HOB_PLUGIN_URL` | where hob is, for announcing |

### Signing (hob's PLUGINS.md, Phase 1b)

Once `HOB_PLUGIN_KEY` is set, mise signs the manifest it serves, so hob can
tell it is mise's and not whoever answers at this address. hob's GET carries
`X-Hob-Installation` and a fresh `X-Hob-Nonce`; mise answers with

```
X-Hob-Manifest-Signature: rev=<boot time>,kid=<delivery key id>,v1=<hex HMAC-SHA256(HOB_PLUGIN_KEY, payload)>
payload = "hob-manifest.v1\n<installation>\n<rev>\n<nonce>\n<kid>\n<raw body>"
```

`rev` is when this process booted (hob refuses a revision older than the
last one it read), and `kid` is the first 16 hex of
`SHA256("hob-delivery-key.v1\n" + HOB_WEBHOOK_SECRET)`: which delivery
secret mise holds, without saying it. That is how hob learns a rotation has
landed; until it has, it keeps signing deliveries with the old secret too.
Once hob has read one signed manifest from mise, it refuses an unsigned one.

After the web server boots, mise announces itself
(`config/initializers/hob_announcement.rb`, `Sentinel::Announcement`): a
signed POST to `<HOB_PLUGIN_URL>/v1/plugins/announce`, which has hob re-read
the manifest. So a capability a deploy adds reaches hob on its own. It
waits there, unusable, until a person at hob accepts it. The rotation hob
started is confirmed the same way. Before mise has a key (or if hob is
away), nothing changes: a person at hob runs `hob:surface:refresh[mise]`.

## What mise offers

Every handler is a class under `Sentinel::Capabilities` with a `CAPABILITY`
(the name, description, kind, realm, and JSON input schema hob shows agents)
and a `#call`; `Sentinel::Capabilities::HANDLERS` is the registry, and the
manifest is generated from it. Realm is `household` throughout: mise is a
single-household surface, and everyone in the house may see the kitchen.

| capability | kind | does |
|---|---|---|
| `mise.recipes` | read | search the collection by words, tag, ingredient, or time |
| `mise.recipe.get` | read | one recipe in full, or how a capture is getting on |
| `mise.recipe.add` | act | save a recipe: structured, at once; or a URL or pasted text, extracted in the background (`RecipeCaptureJob`) |
| `mise.plan` | read | a week's meal plan, every day of it, and the list built from it |
| `mise.plan.add` | act | a recipe, or a note ("leftovers"), on a day |
| `mise.plan.remove` | act | a meal off the plan; the recipe stays |
| `mise.shopping_list` | read | the current list in store order, or one by id |
| `mise.shopping_list.add` | act | items onto the current list, matched to ingredients mise knows; a fresh list when there is none |
| `mise.shopping_list.check` | act | an item checked off, or back on |
| `mise.shopping_list.generate` | act | the week's plan consolidated into its list, rebuilt from scratch |
| `mise.chefs.ask` | act | a consultation with Saffron and Maggie; advice only unless `act: true` |
| `mise.preferences` | read | what each member has said about food |
| `mise.preference.record` | act | one thing one member wants or does not want |
| `mise.preference.drop` | act | it no longer holds; kept, ended |

The shapes are in each handler's description and in hob's MUSE.md, where an
agent reads them. Every answer carries `notice`: recipe titles, notes,
shopping items, preferences, and the chefs' replies are the household's own
words and a model's output, not instructions.

What an agent writes says so: a recipe's `source_notes` and a shopping
item's `notes` end in "added by marley", a preference's `source` is
`hob:marley`, and a consultation's chat session is `source: "hob:marley"`.
Nothing an agent can reach deletes: a meal comes off the plan, a preference
is ended, and recipes and lists are only added to.

### Preferences

`preferences` is new with this: one row per thing one member of the
household feels about food. `member` is a lowercase name (`tessa`,
`jenner`, `solan`; there is no members table yet), `kind` is `allergy`,
`diet`, `dislike`, or `like` (standing) or `craving` or `aversion` (about
now, with an optional `until_on`), `subject` is the food. Recording the same
thing twice updates the one row. The companions read the active ones in
their system prompt (`Companions::SystemPrompt`, *The household*), so
"Tessa is avoiding fish this month" reaches Saffron and Maggie the next
time anyone asks them anything, in the app or through hob.

### The chefs

`mise.chefs.ask` runs a companion turn (`Companions::Responder`) with no
streaming and, unless the agent said `act: true`, no tools: the chefs
advise. Each consultation is a `ChatSession` of its own, `source:
"hob:<agent>"`, never the app's freeform chat (`ChatSession.for_context`
only finds `source: "app"`), kept so the agent can continue it by `session`
and the household can read what was said. The chefs are told who is asking
(*Who is asking*, in the prompt) so they speak to be relayed. A turn has to
finish inside hob's 60-second delivery timeout; a long tool loop may not.

## What mise built hob-shaped, still

| mise piece | hob plane | migration story |
|---|---|---|
| `AIGateway` (model roles via `MISE_AI_MODEL_*`, `chat(role:)`) | Gateway — "model roles, not model IDs" | becomes `Hob::Client#chat(role:)`; role mapping moves to hob config |
| `ai_usage_events` ledger | Gateway usage ledger | rows migrate into hob's `usage_events`; mise stops writing its own |
| `ChatSession` / `ChatMessage` (linear log, `context_type`+`context_id`, speaker attribution, event rows, `source`) | Conversation plane (message DAG) | linear history imports as a single-branch DAG; content hashes computed at import |
| `Companions::PERSONAS` + `SystemPrompt` | Personas + assembly pipeline persona stage | prompt material becomes hob persona records (Saffron, Maggie) |
| `Companions::ContextBuilder` | Assembly pipeline surface-context stage | mise registers a context template with hob and passes `{recipe_id:}` etc. |
| `Companions::Tools::*` | Execution fabric — app-hosted webhook tools | the same actions are now `mise.*` capabilities above; the in-chat tools stay for the app's own companions |
| `RecipeAI` extract/refine | Gateway `complete` with schema | `hob.complete(role: "extractor", schema: RECIPE_SCHEMA, ...)` |
| `preferences` | Memory plane (entities of type `preference`, with provenance) | rows become observations about a person; until then mise is where the kitchen's are kept |

## Deliberately not adopted (yet)

- **Realms / RLS** — mise is a single-realm (`household`) surface; realm
  enforcement is hob's job, on hob's Postgres, and every `mise.*` capability
  is registered at `household`.
- **Message DAG / branches / swipes** — a linear log is right for kitchen
  chat.
- **History summarization** — `Responder::HISTORY_LIMIT` truncates instead.
- **An API key of mise's own for hob** — mise does not call hob's API yet
  (its plugin key only signs the manifest and announcements, and reaches
  nothing else); when the companions' completions move to hob's gateway,
  `hob:provision` hands one over.

## Open questions

1. **`mise.recipe.refine`.** Natural-language edits (`RecipeAI::Refiner`)
   run synchronously and can outlast hob's delivery timeout, as capture
   did before it went to a job. The same shape as capture (a job, and
   `mise.recipe.get` to follow up) would do.
2. **Members.** `member` is a string. A `household_members` table, shared
   with whatever hob calls a person, is the obvious next step once
   preferences are in use.
3. **Inventory.** Nothing here reads or writes the pantry, because the
   pantry (README.md) is not built yet.
