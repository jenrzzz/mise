# Mise iOS

The Mise site in a native shell: four `WKWebView` tabs (Recipes, Plan, Shop,
Chat) under a native tab bar, plus a share extension that sends links and
recipe text straight to the chefs. Same shape as KAT's shell
(`~/src/kat/ios`): the site does the work, and the app adds what Safari can't.

What the app adds over the site in Safari:

- **A native tab bar.** Each tab keeps its own web view, so the list you're
  checking off stays where you left it while you look up the recipe. Tap the
  tab you're on to go back to its front page (or the top of it). Swipe from the
  edge to go back; pull down to reload.
- **Share → Mise.** From Safari, Instagram, Notes, a message: share a link or
  a recipe's text and it goes to `POST /recipes/capture`, the same AI intake as
  the "Paste it, link it" box. See [Share sheet](#share-sheet).
- **Sign-in that sticks.** Cookies persist across launches, and one sign-in
  covers every tab.
- **A user-agent marker,** `MiseShell/<version>`. The layout sees it
  (`mise_shell?` in `ApplicationHelper`) and puts `mise-shell` on `<html>`,
  which hides the web's bottom nav and sidebar (`application.css`).

## Signing in (Authelia)

Mise has no accounts of its own. Traefik's forward-auth sends every request to
Authelia first (`docker-compose.coolify.yml`). In the app this looks like the
browser: the first tab you open is redirected to the Authelia portal, you sign
in there, and Authelia sends you back. The other tabs reuse that cookie, and
any tab still sitting on the portal retries on its own.

**Passkeys:** WebKit lets an app's web view run WebAuthn only for relying
parties the app is associated with. Without that association, a passkey or
security-key step on the portal fails inside the app. You can either:

- use a TOTP second factor for this sign-in (Authelia lets you pick a method), or
- associate the app with the portal: add a `webcredentials:<authelia host>`
  associated domain to the `Mise` target (this needs a paid developer account)
  and serve an `apple-app-site-association` file from that host that lists
  `<TEAM_ID>.place.amber.mise`.

Tick *Remember me* on the portal so the share extension keeps working between
visits to the app.

## Share sheet

`MiseShare` (`MiseShare/ShareViewController.swift`) takes the first shared web
link. Failing that, it takes shared text: text that is mostly a link is sent as
the link, and a longer recipe with its source URL inside is sent whole. It
shows one card ("In the kitchen." or the reason it couldn't) and closes. The
next time you open the app, the Recipes tab shows that capture's progress page,
which turns into the recipe once it's ready.

How it authenticates: the extension has no web view and can't sign in itself.
So the app mirrors its cookies for the server (Authelia's session, usually set
on the parent domain, and Rails' session) into the App Group
`group.place.amber.mise` (`Shared/ShareSession.swift`). It does this after
every full page load and whenever the app goes to the background. The extension
seeds an ephemeral URL session with those cookies, GETs `/recipes/new` for
Rails' CSRF token, and POSTs `input=<link or text>` to `/recipes/capture` with
`Accept: application/json`. The server answers:

| status | body | the card says |
|---|---|---|
| 202 | `{ id, status, url }` | In the kitchen |
| 422 | `{ error }` (blank input) | the error |
| 503 | `{ error }` (no `ANTHROPIC_API_KEY`) | the error |
| redirect off the host / 401 | Authelia's portal | open the app and sign in |

On a real phone the App Groups capability must be enabled on both targets' App
IDs; automatic signing adds it. If the sheet says "Open Mise and sign in
first", open the app once on a signed-in page and share again. Shake the phone
in the app to see when the cookies were last mirrored.

## App icon

`Assets.xcassets/AppIcon.appiconset` holds three 1024pt renders (light, dark,
tinted) of three prep bowls. They're generated: the artwork is in
`lib/mise_icon.rb` alongside the web icons, and `bin/rails icons:generate` (run
from the repo root) rewrites them all. Edit the Ruby, not the PNGs.

## Build

Requires Xcode 26 and [xcodegen](https://github.com/yonaskolb/XcodeGen)
(`brew install xcodegen`). The `.xcodeproj` is generated from `project.yml` and ignored.

```bash
cd ios
bin/build            # xcodegen generate + simulator build
bin/build run        # …then boot a simulator, install, launch
SIM="iPhone 17" bin/build run
open Mise.xcodeproj  # or work in Xcode after `xcodegen generate`
```

Without `xcode-select` pointing at Xcode, set
`DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer` (the script does).

### On a real phone

Open `Mise.xcodeproj` in Xcode, set your team under Signing & Capabilities on
both targets (`Mise` and `MiseShare`), pick the phone, and Run. A free Apple ID
works, but the install expires after seven days; a paid account gives a year.

## Settings (iOS Settings app → Mise)

| Setting | Default | Effect |
|---|---|---|
| Server URL | `https://mise.amber.place` | The site to load. Plain HTTP is allowed for LAN/localhost dev servers. |

Changing it rebuilds every tab the next time the app comes forward.

**Shake the phone** for a small menu: reload, the tab's front page, Settings.

## Debug probes (Debug builds)

Launch arguments land in `UserDefaults`, so the server can be overridden per
launch, and a JS snippet can run against the first server page that loads (an
async function body; `return` the value). The result is logged under subsystem
`place.amber.mise`:

```bash
xcrun simctl launch "iPhone 17 Pro" place.amber.mise \
  -server_url http://localhost:3000 \
  -MiseProbeJS "return document.documentElement.className"
xcrun simctl spawn "iPhone 17 Pro" log show --last 1m \
  --predicate 'subsystem == "place.amber.mise"' --style compact
```

A local `bin/dev` has no Authelia in front of it, so the app goes straight to
the recipes. A dev server on another machine reaches the simulator through a
reverse tunnel: `ssh -N -R 3000:127.0.0.1:3000 <mac>` makes it
`http://localhost:3000` on the Mac.

## Layout

```
project.yml                     xcodegen spec (both targets, Info.plist keys, App Group)
bin/build                       simulator build / run script
Mise/App/                       AppDelegate (defaults), SceneDelegate
Mise/Shell/TabsController       the root: tab bar, cookie mirroring, pending capture, shake menu, probes
Mise/Shell/WebTabViewController one tab's web view: navigation policy, sign-in retry, errors, JS panels
Mise/Shell/ShellSection         the four tabs: titles, paths, symbols
Mise/Shell/ShellSettings        server URL, user-agent marker
Mise/Shell/CookieMirror         web view cookies → ShareSession
Mise/Shell/ShellErrorView       "Couldn't reach Mise" + retry
Mise/Settings.bundle/           the iOS Settings pane
Shared/ShareSession             App Group store: server, mirrored cookies, pending capture
Shared/ShellTheme               the site's palette, light and dark
MiseShare/                      the share extension: Share → Mise → /recipes/capture
```
