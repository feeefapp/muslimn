# Governance

Muslimn is a small project with a simple structure. It will grow if the community does.

## Roles

- **Maintainers** merge pull requests, cut releases, and hold the release signing process. They are listed
  below. Any maintainer can veto a change that breaks the [principles](README.md#principles).
- **Scholar reviewer(s)** review user-facing religious content that is new in kind (a new tafsir, hadith
  collection, or any ruling-like feature) and the wording of related UI.
  **There is no scholar reviewer yet.** Until one is named here, such features ship behind a "preview" label
  and say so to the user.
- **Contributors** is everyone else who sends an issue or a pull request.

## Decisions

- Day-to-day changes: one maintainer approval ([CONTRIBUTING.md](CONTRIBUTING.md#pull-requests)).
- Anything that changes a public format, a trust decision (signing, verification, install), a license, the
  dependency policy, or the religious-content rules needs an [ADR](docs/adr/README.md) and two maintainer
  approvals.
- Disputes are settled by maintainers' consensus; if there is none, by the project lead.
- Religious-content disputes are settled by the cited sources first; the scholar reviewer decides what ships
  when sources are understood differently.

## Roles in practice (to be filled in before the repository is public)

| Role | Who | Contact |
|---|---|---|
| Project lead | Feeef | _to be set_ |
| Maintainers | _to be set_ | |
| Scholar reviewer | _none yet_ | |
| Conduct reports and security | _to be set_ | private address; GitHub private advisories work meanwhile |

## Releases

Maintainers sign release packs offline with the project's release key. The ceremony, key custody and
rotation are in [docs/releasing.md](docs/releasing.md).

## Changing this document

By pull request, with two maintainer approvals.
