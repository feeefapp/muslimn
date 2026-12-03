# The website

<https://muslimn.apps.feeef.dev> (Arabic, English, French; the privacy policy is at `/privacy/`, `/ar/privacy/`, `/fr/privacy/`).

- **Source:** `site/build.py` writes the static pages into `site/public` from the strings in the script, the
  store images in `docs/store` and the fonts in `design/fonts/dist`. `site/public` is committed so the host
  needs no build tools. Rebuild with `python3 site/build.py` (Pillow) after changing text or images.
- **Serving:** `site/Dockerfile` is nginx (about 1 MB of files). It sets no cookies, loads nothing from other
  hosts (the Content-Security-Policy enforces it) serves the download page (`/download/`, `/ar/download/`, `/fr/download/`) and redirects `/download/macos` to the latest GitHub release. Which platforms show a live button is `STATUS` in `site/build.py` (flip to `ready` when the Play listing, Windows installer or TestFlight link is live).
- **Hosting:** Dokploy on `server.feeef.dev`, organization `apps`, project `muslimn`, application `site`, built
  from this repository (`main`, build path `/site`, Dockerfile). Dokploy does not watch a plain git URL: after
  pushing a site change, press Deploy on the application (or call `application.deploy`).
- **Privacy policy:** it states what the app really does (no analytics, no GPS, local notifications, optional
  Feeef sign-in). Change it in the same commit as any change in that behaviour, and update the date.
- **Store listings:** copy and image sizes are in [store/README.md](store/README.md).
