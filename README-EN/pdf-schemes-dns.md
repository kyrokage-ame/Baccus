# PDF, special schemes, DNS

[Top](../README-EN.md)

## PDF

- Android/desktop: built-in pdf.js enabled (`pdfjs.disabled=false`). Viewing, page navigation, search, zoom, annotation, form input, and saving are pdf.js features. Android adds an "Open PDF" file picker in My, opening from the downloads list, and PDF intent handling.
- iOS: built-in Gecko pdf.js (`pdfjs.disabled=false`). "Open PDF" in settings and My imports via the document picker into Documents/BaccusPDF/ and displays it. Display, form input, and saving are pdf.js features.
- On-device viewing and annotation saving are unverified.

## Special scheme support

| Scheme | Android | iOS | Desktop |
|---|---|---|---|
| http/https/file/data/blob/view-source/about etc. | Gecko | Gecko | Gecko |
| ftp | Built-in client (anonymous/auth, EPSV to PASV, MLSD to LIST listing, RETR download) | Built-in client with native listing screen | Extension handler with guidance, copy, external app |
| ftps | AUTH TLS implemented | Not supported (shown) | Same guidance as ftp |
| gopher | Built-in client (menu/text/search/download) | Built-in client with native listing screen | Extension handler guidance |
| ipfs/ipns/dweb | Rewrite to gateway with notice | Same | Gateway redirect |
| tel/sms/mailto/geo/magnet/ssh/irc/xmpp/sip/market/news etc. | External app after confirmation | External app after confirmation | External handler prefs with warning |
| intent | External app, fallback URL on failure | External | External |
| urn | Search | Search | Engine/external |
| ws/wss/mid/cid | Shown as not openable | Same | Engine |
| Unknown schemes | External app after confirmation | External confirmation | Engine/external |

- iOS does not intercept in-page ftp links (open via My/sidebar input).
- Real FTP/Gopher server connections are unverified.

## DNS settings

- "DNS settings" in basic settings: mode (system DNS / DoH preferred / DoH only), provider (Cloudflare/Google/Quad9/AdGuard/Control D/Mullvad/NextDNS/custom), custom DoH URL, DoT, cache clear.
- Android/desktop wiring: `network.trr.mode` (system=5, preferred=2, only=3), `network.trr.uri`, `network.trr.custom_uri`. Android applies immediately; desktop uses profile defaults and standard Gecko settings.
- iOS: the original shell reflects choices into Gecko `network.trr.mode`/`network.trr.uri` etc. DoT is hostname copy plus a link to iOS settings only.
- With Tor on, DNS also goes through Tor by design (Android/desktop force `network.trr.mode=5`; iOS uses Gecko proxy remote DNS). Effectiveness is not verified (see [tor.md](tor.md)).
- DNS over TLS: the provider DoT hostname and a link to OS settings are provided. In-app DoT resolution is not implemented.
- DNS switching effectiveness is unverified on devices.
