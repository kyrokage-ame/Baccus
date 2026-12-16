# UI

[Top](../README-EN.md)

## Files

- `ui/include/baccus_ui.h`
- `ui/src/baccus_ui.c`

## Functions

- Build layout input from settings
- Compute rectangles for content, address bar, tab bar, toolbar, sidebar, bookmark bar, and status bar
- Support bottom tab bar, bottom address bar, floating pill, fullscreen, auto-hiding bars, one-hand mode, and sidebar
- Generate draw commands for rounded rectangles, borders, text, and icons
- Filter the 444 features by search text and genre for settings

## Appearance

- White base, compact, one-line bar (default height 44, no shadow, no placeholder, no blue circle), unified across Android and desktop based on the iOS version.
- Icons: puzzle piece for extensions, gear for settings, brush for style/theme, ↻ for reload. Line weight is unified in settings.
- 8 style presets (floating, flat, compact, bottombar, topbar, orion, firefox, cake) plus fine adjustments (bar position, height, radius, margins, opacity, density, icon size, etc.). Styles and user scripts can be loaded and added; templates ship in `templates/` and in the app.
- 24 theme extensions, plus a photo theme using a chosen photo with overlay, blur, and brightness adjustments. The default app icon is white, selectable independently of the theme (white, blue, dark, black, mono). The Android adaptive icon glyph is smaller.
- The sidebar has no logo, app name, or version; items can be shown/hidden and reordered in settings. Items and the tab list stack vertically with no horizontal scrolling. The settings button opens settings immediately. The sidebar can hold the tab list, widgets, and other items as chosen.
- Web actions live in "My" (a circled-M letter icon) fixed at the very bottom of the sidebar, initially holding 100 items: Tor plus all 99 web actions (same items and order on iOS, Android, and desktop). Editing is in Settings > Appearance > My and in "Myを編集" (edit My) at the bottom of My; actions, the tab list, sidebar sections, sites, and RSS feeds can be added, removed, and reordered. Saved My items stay in use until reset to the initial state. Settings are full-screen and hold everything else. The About section holds "About Baccus" and "GitHub" side by side.
- The toolbar pinned button initially holds an RSS button (NHK News). Settings > Appearance > Pinned buttons can hide it or pin an action (including My), a site, or an RSS feed, with editable name and URL (up to 4 on Android, multiple on desktop open a list, 1 on iOS). Long-press opens settings. Sites use a circled initial-letter icon.
- "JIT off" sits directly under Tor in the Privacy section of settings (Tor, then JIT off, then Tor status; off by default, applies on restart). Turning it on switches `javascript.options.disable_jit` and related prefs to move to the sm-nojit no-JIT layer. Per-target application status goes into the table in [gecko.md](gecko.md) at integration time; unconfirmed targets are marked .
- The tab list button is not placed by default and can be enabled in settings (the sidebar covers it).
- Sidebar and My group ordering follows the toolbar position (top/bottom/floating). The My button itself always stays at the very bottom of the sidebar.
- Swiping the address area switches tabs and opens new tabs (horizontal wheel on desktop).

## Home and address display

- Home page widgets start empty. Settings > Home page and home editing add, reorder, and remove site/RSS/news widgets and set item count (1-30) and size. The top of the home page is the transparent logo only, shown large, with no "Baccus" text and no edit button (same on PC). "Home page wallpaper" at the top of Settings > Home page sets photo choice, wallpaper on/off, overlay (0-80), blur (0-24), brightness (-50 to 50), and wallpaper deletion, with identical placement and wording on all platforms, sharing the photo and adjustment values with the theme photo.
- The tab list shows home as "Home Page" with the white-background app icon as its favicon and `home://page` as its detail. The address field is empty on home, and typing `home://page` in the address field returns to the home page.
- On a site, the address field shows only the domain until tapped; tapping shows the full URL, fully selected.
- The tab list is a wide-bar list (height 44, gap 6): real favicons, thick border on the current tab, no "current" label, close buttons, swipe right-to-left to delete, left-to-right to stop background activity, "New tab" at the bottom. The sidebar tab list stacks the same wide bars vertically and scrolls past a certain count.

## Web rendering

- Android, iOS, and desktop all use Gecko 162.0 (self-built payloads; per-target status is in [gecko.md](gecko.md)). The UI is identical across platforms.
- Desktop and mobile display modes can be switched.
- Text zoom, minimum font size, line height, letter spacing, dark page, sepia, and inversion are applied through page injection.
- Image hiding, autoplay blocking, tracker blocking, and cookie banner hiding are applied.
- Search engines: 19 built in plus a custom URL.
- The Welcome page is a 4-page horizontal swipe flow ending in "始める！" (start), which opens home. It shows on first launch only and can be reopened from Settings > About > "About Baccus".
- User scripts can be loaded. Templates ship in `templates/` and in-app `templates/`.
- The progress bar is shown within the toolbar area.


