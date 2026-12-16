# Core

[Top](../README-EN.md)

## Files

- `core/include/baccus_core.h`
- `core/include/baccus_ext.h`
- `core/src/baccus_core.c`
- `core/src/baccus_ext.c`
- `core/src/features_table.c`
- `core/features.csv`

`core/src/features_table.c` is generated from `core/features.csv` by `scripts/generate_features.py`.

## Functions

- Registry of custom features
- Enumeration of 44 genres
- Settings defaults, access, serialization, and parsing
- URL detection and search URL generation
- Host name extraction
- Tab add, close, restore, duplicate, switch, and freeze checks
- Gesture classification
- Accent colors and luminance
- History add, deduplication, and search
- Page injection string generation from CSS, JS, and CSS variables
- Extension manifest parsing
- Extension registry
- Permission checks
- Theme token parsing
- Tor SOCKS5 data generation
- Tor bootstrap state parsing
- WebExtension rule decisions
- Cosmetic filtering CSS generation
- Store detection, extension ID extraction, and download URL generation
- Extension package kind detection

## Dependencies

- C11 standard library
- libm

No platform-specific APIs are used.
