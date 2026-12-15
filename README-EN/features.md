# 444 features

[Top](../README-EN.md)

## Numbers

- Features: 444 (actual count after merging similar items)
- Genres: 44
- Packs: 44
- Single source: `core/features.csv`
- List: [FEATURES.md](../FEATURES.md)

## Generation

```sh
python3 scripts/generate_features.py
```

Outputs: `core/src/features_table.c`, `platform/ios/Resources/features.json`, `platform/android/assets/features.json`, `extensions/packs/index.json`, `extensions/packs/pack-*.json`, `extensions/packs/pack-*.manifest.json`, `platform/ios/Resources/packs/`, `platform/android/assets/packs/`, `FEATURES.md`.

## Fields

Each feature has id, key, genre, title, origin, type, default, options, min, max, effect, and param. Type is one of `b` (on/off, 163), `c` (choice, 158), `s` (slider, 58), or `a` (action, 65). Old keys migrate via `key_migration.json`.

## Settings

- Full-screen. Section order: Privacy, DNS, PDF, Performance, Basic, Extensions, Custom, Appearance, Home page, Scripts, Engine, About.
- Basic settings and custom features are separate. The Tor toggle (default OFF), "JIT off" directly under it (default OFF, applies on restart), and performance options such as tab unloading live in basic settings, outside Custom. The Engine section has no custom-feature-count entry.
- Custom features open from "カスタム機能" in settings: 444 features in 44 genre accordions, with no origin names or numbers shown, searchable by title, key, and genre.
- The About section holds "About Baccus" and "GitHub" side by side.
- The home page starts empty; Settings > Home page edits site/RSS/news widgets in detail (add, reorder, delete, item count 1-30, size). The tab list shows "Home Page" with `home://page` as detail.
- My initially holds 100 items, Tor plus all 99 web actions (same on all platforms). The pinned button initially holds RSS (NHK News).
- Themes are the 24 theme extensions plus a photo theme (photo choice, overlay, blur, brightness). The default app icon is white, selectable independently of the theme.
- Search engines: 18 built in plus a custom URL, 19 choices in total.

## Wiring

- Layout and theme settings apply to the UI.
- CSS, JS, and CSS variables apply through page injection.
- Blocking applies through content blockers and element removal.
- Data operations apply to storage, deletion, and export.
- All 65 actions have dedicated handling on iOS. Effectiveness on a real device is unverified. Actions used while browsing live in My (100 initial items) and can also be attached through sidebar editing. iOS My items with a different execution path are recorded in [ui.md](ui.md).
- Sliders and choices are saved and reapplied.
