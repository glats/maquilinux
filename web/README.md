# Maqui Linux website

From the repository root, preview the English and Spanish site with Hugo 0.158 or later:

```sh
hugo server --source web
```

Build the static site with Nix:

```sh
nix build .#website --no-write-lock-file
```

Any web server can serve the static files in `result/`. The planned deployment on rog uses the `maquilinux-src` input of the NixOS repository.

For a new release, update `web/data/release.toml` and the file names in both Get started pages.
