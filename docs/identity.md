# Identity and the optional Feeef account

**Rule: Muslimn works fully with no account and no network.** Signing in is a convenience for people who already
have a Feeef account, and the basis for opt-in sync later. See [ADR 0003](adr/0003-optional-feeef-sign-in.md).

## First launch

Two equal choices: **Sign in with Feeef** and **Continue without an account**. The choice can be changed in
Settings at any time. Skipping asks nothing again.

## How sign-in works

1. The app opens the system browser (not an embedded web view) at the Feeef authorize endpoint with
   `response_type=code`, the app's `client_id`, a redirect URI the app owns, a random `state`, and a PKCE
   `code_challenge` (S256).
2. The user signs in and consents on Feeef's own page. Muslimn never sees the password.
3. Feeef redirects back with a `code`; the app exchanges it at the token endpoint with the PKCE
   `code_verifier`. There is **no client secret** in the app (public client).
4. The app stores the refresh token in the platform's secure storage (Keychain, Keystore), fetches the
   profile once, and **caches it locally** (display name, avatar). The profile screen reads the cache, so it
   works offline.

Requested scope: `auth` (identity) and `ai.generate` (only so the opt-in AI summary can call Muslimn's backend; it spends Muslimn's own Cloud grant, never the person's wallet). Nothing about stores, orders or finance is requested. Tokens stay in memory, never on disk.

## What an account does and does not do

| | With account | Without |
|---|---|---|
| Reading, search, prayer times, qibla, reminders, downloads | yes | yes |
| Show name and avatar | yes | no |
| Sync bookmarks, last position, settings (later phase, opt-in) | yes | no |
| Anything else | no difference | no difference |

## Offline rules (tested)

- The app never blocks on a token check, refresh or profile fetch.
- An expired or revoked session disables sync and shows a "sign in again" note; nothing else changes.
- Sign-out deletes tokens and the cached profile from the device. Local reading data stays unless the user
  asks to clear it.
- No analytics or telemetry with or without an account.

## For maintainers: registering the OAuth app (production action)

Done once, by a maintainer, in the Feeef developer console (not by the build or by CI):

| Field | Value |
|---|---|
| Name | Muslimn |
| Token endpoint auth method | `none` (public, PKCE required) |
| Redirect URIs | the app's custom-scheme and universal-link callbacks, exact match |
| Scopes | `auth` |

Record the `client_id` (public) in the app config. Facts checked in the Feeef backend on 2026-12-02: apps
support `tokenEndpointAuthMethod: none` with PKCE, the default scope for an app with no explicit scopes is
identity-only (`auth`), and authorize/token/revoke/introspect live under `/v1/oauth/`. **Not yet verified
end to end:** which endpoint returns the profile for an `auth`-only token (`GET /v1/users/auth` is the "me"
route). Verify with a real token when the app is registered, and adjust this page.

## Forks

The provider is behind a small interface in the app shell. A fork can replace Feeef with another OpenID
Connect provider or remove sign-in entirely without touching the core crates.
