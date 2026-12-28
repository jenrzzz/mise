# Mise iOS

Mise on a phone, natively: the household's recipes, the week's plan, the
shopping list, and Saffron and Maggie. SwiftUI over the site's JSON API
([docs/API.md](../docs/API.md)), laid out the way hob's app is
(`~/src/hob/clients/ios`).

- **Recipes.** Search and filter; open one to cook from: tick ingredients off,
  tap the step you're on, and the screen stays awake. **+** hands the chefs a
  link, a pasted recipe or a description to write up; the list shows how they
  are getting on. Refine one in words ("make it dairy-free").
- **Cooking together.** An entree and its sides on one screen: when to start
  each for them to land together, the step each is on, and a timer a pot,
  which rings as a notification. From a recipe ("Cook with other recipes") or
  a planned meal with more than one recipe ("Cook dinner together").
- **Plan.** The week a day at a time: add a recipe or a note to a day, swipe to
  remove, and make the shopping list from it.
- **Shop.** A list by store section. Tap to check off; what someone else
  checks off turns up within a few seconds.
- **Chat.** Saffron and Maggie, in the kitchen's conversation or one about a
  recipe or a week. The menu archives a conversation or clears it, and has the
  archived ones to read, pick back up or delete.
- **Share → Mise.** From Safari, Notes, a message: a link or a recipe's text
  goes to the chefs (`MiseShare`).

`mise://recipe/<id>` and `mise://list/<id>` open that screen.

## Signing in

**Sign in** opens mise's `/app/sign_in` in the system sign-in sheet. You sign
in there as for the site (your passkey, at the household's Pocket ID) and
confirm; mise redirects to `mise://signed-in` with a one-time code, and the
app trades it with its PKCE verifier for a key of its own, kept in the
keychain. [docs/AUTH.md](../docs/AUTH.md) has the whole exchange. Signing out
(the gear on Recipes) ends the key.

The share extension has no sign-in of its own: it uses the app's key, from a
keychain group both targets belong to (`keychain-access-groups` in
`project.yml`). The app re-saves its key there at every launch, so open the
app once after signing in before sharing. That group needs a signed build, so
on an unsigned simulator build the extension says to sign in first.

## Build

Requires Xcode 27 or later and [xcodegen](https://github.com/yonaskolb/XcodeGen)
(`brew install xcodegen`). The `.xcodeproj` is generated from `project.yml` and ignored.

```bash
cd ios
bin/build            # xcodegen generate + simulator build
bin/build run        # …then boot a simulator, install, launch
SIM="iPhone 17" bin/build run
open Mise.xcodeproj  # or work in Xcode after `xcodegen generate`
```

The app starts pointed at `MISE_SERVER_URL` (`project.yml`; override on the
`bin/build` or xcodebuild line), and the sign-in screen can change it. To land
signed in on a simulator, hand it a key (a key saved in the app still wins):

```bash
SIMCTL_CHILD_MISE_URL=http://localhost:3000 SIMCTL_CHILD_MISE_KEY=mise_… bin/build run
```

### From another machine

`bin/sim` runs the app on a simulator on a Mac while you (or an agent) edit
it somewhere without Xcode. It copies `ios/` to `~/build/mise-ios` on the Mac
over ssh, builds there, launches on a simulator of its own ("Mise Dev"), and
brings the screenshot back:

```bash
echo user@mac > ../tmp/ios-sim/mac   # or MISE_SIM_MAC; mkdir -p the folder first
bin/sim up                # everything, from nothing
bin/sim run               # after an edit: build, install, launch, screenshot
bin/sim ui                # what is on screen
bin/sim tap "Plan"
bin/sim relaunch signed-out          # the sign-in screen, and the sheet behind it
bin/sim look dark accessibility-large
bin/sim                   # the rest of the commands
```

The app talks to a mise on the editing machine through an ssh tunnel, on
loopback at both ends. That mise has its own database
(`mise_ios_development`), the developer sign-in form, and the invented kitchen
in `dev/sample.rb`; `bin/sim seed` puts it back as it began. It has no AI key,
so the chefs are out: put `ANTHROPIC_API_KEY=…` in `tmp/ios-sim/env` to have
them in. Files it keeps are in `tmp/ios-sim`.

The Mac needs Xcode, xcodegen, and, for `ui`, `tap`, `type` and `scroll`,
[AXe](https://github.com/cameroncooke/AXe) 2.3 or later unpacked in
`~/build/mise-ios/tools/axe`. AXe can't see inside the sign-in sheet: tap
there by position (`bin/sim tap -x … -y …`, in points).

### On a phone

Open `Mise.xcodeproj`, set your team under Signing & Capabilities on both
targets, pick the phone, Run. For every device in the household, see
[TESTFLIGHT.md](TESTFLIGHT.md).

## App icon

`Assets.xcassets/AppIcon.appiconset` holds three 1024pt renders (light, dark,
tinted) of three prep bowls. They're generated: the artwork is in
`lib/mise_icon.rb` alongside the web icons, and `bin/rails icons:generate` (run
from the repo root) rewrites them all. Edit the Ruby, not the PNGs.

## Layout

```
project.yml              xcodegen spec (both targets, Info.plist keys, keychain group)
bin/build                simulator build / run on this Mac
bin/sim                  the same on a Mac over ssh, with a sample mise behind it
dev/sample.rb            the sample kitchen
Mise/MiseApp             the app; Config (server URL, key, keychain); Theme (the site's palette)
Mise/SignIn              the PKCE sign-in request and its callback
Mise/MiseClient          the API, one method a call; Models are what it answers with
Mise/Session             who is signed in, where each tab is; every call goes through it
Mise/Views/              RootView (tabs), Welcome, Recipes, Recipe, Capture, Plan,
                         ShoppingLists, ShoppingList, Chat, ChatArchives, Settings, Bits
MiseShare/               the share extension: Share → Mise → /api/v1/recipes/capture
ExportOptions.plist, bin/fetch-profiles, ../.github/workflows/ios.yml   TestFlight
```

## Not here yet

- Writing or editing a recipe by hand, field by field: the site still has that
  form. The app adds recipes through the chefs and changes them with Refine.
- Push notifications (a capture finishing, say).
- Anything offline: every screen asks the server.
