# 0003. Optional "Sign in with Feeef"; the app never needs an account

- Status: Accepted
- Date: 2026-12-02
- Deciders: project lead

## Context

Muslimn must work 100% offline and ask nothing of its users. The project owner also runs the Feeef platform
and wants Feeef users to be able to sign in on first launch (and later sync bookmarks and progress). Content
is downloaded, so the app is online at least sometimes.

## Decision

- Signing in is **optional**. First launch offers "Sign in with Feeef" and "Continue without an account", with
  equal weight. No feature is gated on an account. No telemetry is sent either way.
- Sign-in uses the Feeef OAuth 2.0 authorization-code flow with **PKCE as a public client**
  (`tokenEndpointAuthMethod: none`, no client secret in the app), requesting only the `auth` (identity)
  scope. The profile (name, avatar) is cached locally and shown offline.
- The app **never checks token validity to decide whether to work**. An expired or revoked session only stops
  sync; reading, prayer times and everything else keep working.
- Sync (bookmarks, last read position, settings) is a later (phase 7), opt-in phase and does not change what the app can
  do offline.
- The OAuth application registration at Feeef is a production action done by a maintainer and recorded in
  [identity.md](../identity.md).

## Alternatives considered

- *Account required.* Violates the offline and no-gate principles.
- *Our own account system.* Needless: Feeef already provides one, and a second server is cost we do not want.
- *Confidential client with a secret in the app.* Secrets in a distributed binary are not secret.

## Consequences

- The app depends on Feeef only for an optional feature; Feeef being down or the project forked has no
  effect on core use. Forks can swap or remove the provider.
- We must keep the offline path first-class in tests: the app launches, reads, searches and computes times
  with the network disabled and with no account.
