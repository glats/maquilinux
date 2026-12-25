# Maqui Linux Design

Maqui Linux uses direction A: Maqui Uva in light mode and Maqui Uva Oscura in dark mode. The identity is typographic. There is no logo or emblem yet; use the words "Maqui Linux" as the wordmark and leave room for a future mark.

## Palette

### Maqui Uva (light)

| Name | Hex | Role |
| --- | --- | --- |
| Paper | `#F4EFE6` | Page background and light surfaces |
| Ink | `#1E1A24` | Primary text |
| Primary | `#6F2DA8` | Links, filled panels, primary actions |
| Accent | `#A020F0` | Hover, focus rings, and large details |
| Leaf | `#2F6B4F` | Secondary status and text selection |
| Muted | `#6B6470` | Secondary text |

### Maqui Uva Oscura (dark)

| Name | Hex | Role |
| --- | --- | --- |
| Night | `#141217` | Page background |
| Surface | `#221C27` | Raised panels |
| Paper | `#F4EFE6` | Primary text |
| Muted | `#B8AFBF` | Secondary text |
| Primary | `#6F2DA8` | Filled actions |
| Accent | `#C59AF0` | Links, focus rings, and active text |
| Hover | `#A020F0` | Hover and focus fills |
| Leaf | `#7FAF8D` | Secondary status and text selection |

### Contrast and use

- Primary `#6F2DA8` on Paper `#F4EFE6` is 7.0:1.
- White or Paper on Primary is 8.0:1.
- Accent `#C59AF0` is 8.2:1 on Night and 7.3:1 on Surface.
- On light surfaces, `#A020F0` is reserved for hover, focus, and large details. Use Primary for normal text actions.
- Reserve Leaf for secondary status and selection; it is not a primary action color.
- Keep surfaces flat. Use space and one high-contrast panel rather than shadows or gradients.

## Typography

- Display: `"Iowan Old Style", "Palatino Linotype", Palatino, "DejaVu Serif", Georgia, serif`. Used for the wordmark and section headings.
- Body: `"DejaVu Sans", Verdana, sans-serif`. Used for navigation, buttons, and prose.
- The wordmark is set large and tight on two lines. Do not add an icon, badge, or emblem until a real logo exists.

## Website

The website source lives in `web/` and is built with Hugo. It is a single home page served at `https://maquilinux.org/`.

- The layout is an asymmetric poster: a large stacked wordmark on the left and one flat color panel on the right, anchored to the bottom of the hero.
- Light mode uses a Primary panel with Paper text. Dark mode uses a Surface panel with Paper text, so both palettes are visible without introducing a second accent system.
- The page follows `prefers-color-scheme`; light is the default and dark is selected by the visitor's system preference.
- Links use Primary in light mode and Accent in dark mode. Focus rings use Accent on page surfaces and Paper inside the colored panel.
- The home copy is intentionally short: tagline, release line, primary download, source link, and a quiet two-column directory of release and project links.
- Content is stored in `web/content/_index.md` and edited through Sveltia CMS at `/admin/`. The CMS configuration is `web/static/admin/config.yml`.

## Desktop branding

Live MATE and LightDM assets live in `images/live-mate/rootfs/`:

- Wallpapers: `/usr/share/backgrounds/maqui/maqui-uva-light.png` and `/usr/share/backgrounds/maqui/maqui-uva-dark.png`.
- LightDM greeter: `/etc/lightdm/lightdm-gtk-greeter.conf`, using the light wallpaper, Adwaita, hicolor icons, and DejaVu Sans with no logo.
- MATE session defaults: `/etc/xdg/autostart/maqui-branding.desktop` runs `/usr/bin/maqui-branding` to apply the light wallpaper and interface defaults for the live session.

Source SVGs for the wallpapers are in `design/wallpapers/`.
