# Maqui Linux website

Hugo source for https://maquilinux.org/.

## Build

Run Hugo from the repository root:

```sh
hugo --source web
```

The generated site is written to `web/public/`.

## Publish

Copy the generated files into the nginx site root for `maquilinux.org`. The site root also holds the download tree (`iso/`, `latest/`, `history/`, `index.json`, and the existing palette comparison page), so do not delete or replace those paths when publishing.

## Content

The home page content lives in `web/content/_index.md`. It can be edited directly or through Sveltia CMS at `/admin/`.

The CMS configuration is `web/static/admin/config.yml`. It uses the GitHub backend for `glats/maquilinux` on `main` and expects the Sveltia CMS Authenticator at `https://auth.maquilinux.org`. To enable production edits, register a GitHub App, deploy the authenticator, and point `base_url` at the deployed URL.
