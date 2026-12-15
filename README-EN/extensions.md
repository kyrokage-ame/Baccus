# Extensions

[Top](../README-EN.md)

## Install flow (Android / iOS)

1. Add from "Baccusに追加" (Add to Baccus) on a store page, or from a file (`.xpi`, `.crx`, `.zip`, `.baccus-ext`, or a file set containing `manifest.json`).
2. After download, installation runs automatically; it does not stop at the downloads list.
3. Enablement is verified and the extension appears in the extensions list. Failures show an error.
4. Tapping a list row opens its settings page; without one, the popup, and without that, the management screen. Long-press offers settings, popup, enable/disable, permissions, and delete.

- The store link in settings is labeled "Firefox" only.
- "Baccusに追加" works on each store page and for file installs. Some store pages open with a desktop UA and CRX packages are converted for install. A file set can also be added from files.
- The extensions screen uses the white Baccus UI. The icon is a puzzle piece.

## Platform differences

| Item | Android | iOS | Desktop |
|---|---|---|---|
| Engine | Runs as a self-built GeckoView 162.0 WebExtension | Runs as a self-built Gecko 162.0 WebExtension (automatic install, enablement check, list; not verified on device) | Runs as a self-built Gecko 162.0 WebExtension |
| Popup | Extension popup | Full-screen page | Standard Gecko popup |
| Settings page | Extension page | Full-screen extension page | Standard Gecko presentation |
| Background script | Resident in Gecko | Resident in Gecko by design (not verified on device) | Resident in Gecko |
| Content scripts/CSS | Run in Gecko | Run in Gecko | Run in Gecko |
| AdGuard filters | Path fixed to run in Gecko (not verified on device) | Path runs in Gecko (not verified on device) | Run in Gecko |
| declarativeNetRequest | Run in Gecko | Run in Gecko (`extensions.webextensions.dnr.enabled` etc. enabled; not verified on device) | Run in Gecko |
| Permission prompt | Gecko prompt | Permissions shown after install | Standard Gecko prompt |
| Unsigned extensions | Direct install with signature requirement off | Direct store/file install with signature requirement off (`xpinstall.signatures.required=false` etc.) | The Baccus extension is reinstalled every launch via autoconfig, and file installs go through about:addons |

## Baccus extensions

- Manifest: `manifest.json`
- Kinds: theme, toolbar, sidebar, gesture, feature-pack, webextension, content-blocker
- Packages: zip, `.baccus-ext`
- Loader: `core/src/baccus_ext.c`
- API header: `core/include/baccus_ext.h`
- Schema: `extensions/framework/manifest.schema.json`
- Shim: `extensions/framework/baccus-shim.js`
- Store integration: `extensions/framework/store-content.js`
- Desktop Baccus extension: `profile/extensions/baccus@kyrokage-ame.xpi` (388,216 bytes; rechecked at integration)

## Themes

There are 24 themes in `extensions/themes/`: system, white, dark, black, blue, mono, proton-esr140, nova, photon, australis, ios12, future-neon, compact, touch, sepia, high-contrast, retro-gradient, sakura, forest, ocean, sunset, paper, glass, terminal.

Each theme has `manifest.json` and `theme.json`. Tokens are color, corner radius, spacing, shadow, font scale, and dark flag. In-app theme choices differ by platform (iOS 24, Android 5). A photo theme using a chosen photo (overlay, blur, brightness) is also available. The default app icon is white, selectable independently of the theme.

## Examples

- `extensions/examples/toolbar-button/`
- `extensions/examples/sidebar-panel/`
- `extensions/examples/gesture-pack/`
- `extensions/examples/theme-example/`
- `extensions/examples/adblock-test/`
- `extensions/examples/chrome-mv3-test/`

## Feature packs

- `extensions/packs/index.json` is the index of 44 packs.
- `extensions/packs/pack-*.json` contains feature data by genre.
- `extensions/packs/pack-*.manifest.json` contains pack manifests.
- Startup uses only the pack index and the basic UI; packs load when custom settings open.

## Extension formats

- Firefox: Manifest V2, `.xpi`, addons.mozilla.org
- Manifest V3: service worker, sidebar, `.crx`
- File sets: file sets containing manifest.json, JS, CSS, HTML, and icons; zip files; files inside `.appex` bundles

APIs: tabs, storage, runtime messaging, webRequest, webRequestBlocking, declarativeNetRequest, contentScripts, scripting, userScripts, cookies, history, bookmarks, alarms, action/browserAction, sidebar, theme. Namespaces: `browser.*`, `chrome.*`, `safari.*`, `opr.*`.

## Store integration

Target URLs are the extension pages of each store, defined in the store integration code.

Install buttons on the page are detected and relabeled to Baccusに追加. If none is found, a Baccusに追加 button is added.

## Tests

```sh
make test
node scripts/test_store.js
```

`make test` verifies extension manifests, themes, WebExtension rules, cosmetic filtering, store detection, download URLs, and package kinds. `node scripts/test_store.js` verifies button relabeling, button insertion, click notification, and shim namespaces with a sample DOM.

## Not verified

- Real store downloads, automatic install, and enablement on devices are not verified.
- AdGuard effectiveness (Android and iOS) is not verified.
