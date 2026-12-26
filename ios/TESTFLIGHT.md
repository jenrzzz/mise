# TestFlight

The same pipeline as hob's app (`~/src/hob/clients/ios/TESTFLIGHT.md`, which
explains each piece): a push to `main` that touches `ios/` archives the app on
a GitHub-hosted Mac, uploads it to App Store Connect, and an internal
TestFlight group with automatic distribution installs it on every device.

Status: the repo's part is written (`.github/workflows/ios.yml`,
`ExportOptions.plist`, `bin/fetch-profiles`, `project.yml`) and has never run.
The workflow is switched off until the Apple side exists.

## To turn it on

1. **App IDs.** In the developer portal: explicit App IDs `place.amber.mise`
   and `place.amber.mise.share`. Neither needs a capability beyond the
   defaults (keychain sharing isn't one you switch on).
2. **App record.** App Store Connect → Apps → + → New App: iOS, bundle ID
   `place.amber.mise`. The store name must be unique; the name on the home
   screen stays Mise.
3. **Profiles.** Two App Store provisioning profiles, tied to the team's
   distribution certificate, named exactly **Mise App Store** and **Mise Share
   App Store** (`ExportOptions.plist` names them; `bin/fetch-profiles`
   installs them).
4. **Secrets** on `jenrzzz/mise`, the same ones hob's workflow uses: the API
   key, the signing `.p12` and the team are the team's, not the app's.

   ```sh
   gh secret set ASC_KEY_P8        < AuthKey_XXXXXXXXXX.p8
   gh secret set ASC_KEY_ID        --body XXXXXXXXXX
   gh secret set ASC_ISSUER_ID     --body xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx
   base64 -i signing.p12 | gh secret set SIGNING_P12_BASE64
   gh secret set SIGNING_P12_PASSWORD
   gh secret set APPLE_TEAM_ID     --body XXXXXXXXXX
   ```
5. **TestFlight group.** In the app → TestFlight → Internal Testing: add the
   app to the household's group, automatic distribution on.
6. **Switch it on:** `gh variable set TESTFLIGHT --body on`, then push
   something under `ios/` or run the workflow by hand.

This repo is private, unlike hob's, so the macOS runner's minutes are billed.

The server the app starts pointed at is `MISE_SERVER_URL` in `project.yml`.
