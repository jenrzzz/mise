# Signing in

mise has no passwords. The household's OIDC provider (Pocket ID) says who
someone is, and mise keeps a `User` for each person it has vouched for:
their subject there, their name, and the household they cook in. Nothing sits
in front of the app at the proxy: `ApplicationController#require_user!` sends
every page to sign in, the API wants a key, and only `/up` and hob's door
(`/hob/*`, which checks hob's signature) are open.

## The site

```
GET  /login                    the sign-in page
POST /auth/oidc                OmniAuth starts the dance (config/initializers/omniauth.rb)
GET  /auth/oidc/callback       the provider sends people back; SessionsController#create
POST /logout
```

A session is a cookie, good for 30 days from sign-in
(`ApplicationController::SESSION_TTL`). A person's first sign-in makes their
`User`, in the one household there is.

**Who may sign in is Pocket ID's to say.** Anyone it lets through to the mise
client gets in, so limit that client to the household's user group there.

### Setting it up

1. In Pocket ID, add an OIDC client for mise with these callback URLs, one per
   host mise answers on (it comes back to whichever was asked):

   ```
   https://mise.amber.place/auth/oidc/callback
   https://mise.jfave.com/auth/oidc/callback
   ```

   Under *Allowed user groups*, pick the household's.
2. On mise's Coolify app (runtime variables; `docker-compose.coolify.yml`
   passes them through):

   | variable | what it is |
   |---|---|
   | `MISE_OIDC_ISSUER` | Pocket ID's URL, e.g. `https://id.example.com` |
   | `MISE_OIDC_CLIENT_ID` | the client's ID |
   | `MISE_OIDC_CLIENT_SECRET` | its secret |

3. Deploy. Set the variables **before** the deploy that drops the Authelia
   labels: without `MISE_OIDC_ISSUER`, production has no way to sign in and
   `/login` answers 503. That is on purpose (it fails closed), but it is also
   the site being down.

Without an issuer, development and test use OmniAuth's developer form: type a
name, be that person.

## The iOS app

The app (`ios/`) never sees a passkey or a cookie. It gets a key of its own,
the way hob's app does:

```
app      opens <server>/app/sign_in?redirect_uri=mise://signed-in&state=…
              &code_challenge=…&code_challenge_method=S256&device=Jenner's iPhone
         in the system sign-in sheet (ASWebAuthenticationSession)
person   signs in as for the site, and says yes        AppSignInsController
mise     redirects to mise://signed-in?code=…&state=…  a SignInGrant: one use, two minutes
app      POST /api/v1/app_sessions { code, code_verifier }
mise     201 { key, name, surface }                    an ApiKey, shown once
```

The code only works with the verifier behind the challenge (PKCE, S256), so
another app catching the redirect can't redeem it, and it is spent whether or
not the trade succeeds. The key (`mise_…`) is kept as a digest. There is one
per person per device name (`app:Jenner's iPhone`): signing in again from the
same device replaces it, signing out in the app deletes it
(`DELETE /api/v1/session`), and so does

```sh
bin/rails runner 'ApiKey.where(surface: "app:Jenner\'s iPhone").destroy_all'
```

For a key without the dance (a simulator, a script): `bin/rails "mise:key[Jenner,cli]"`.
