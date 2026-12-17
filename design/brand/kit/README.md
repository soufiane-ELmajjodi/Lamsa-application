# Lhla9 logo kit — Le Fauteuil

The coiffeur's chair: **sit down, you're taken care of.** Ink frame `#242331`, lavender seat `#8D74D8`.
The chair also reads as someone sitting in it (the client), and the backrest + seat hide the initial **L**.

Everything here is vector, one-colour-safe and tested at 16 px. No live text, no strokes, no effects in the masters.

## What's in the kit

| Folder | What |
|---|---|
| `masters/` | Working SVGs: symbol (colour / ink / white / small cut), wordmark, horizontal + stacked lockups (colour / ink / reversed) |
| `variants/` | Black and white cuts of the lockups and wordmark + 1200 px PNGs |
| `icons/` | `favicon.ico` + 16/32/48 PNGs, `apple-touch-icon.png` (180), `icon-192/512.png`, `maskable-512.png`, `site.webmanifest`, `head-snippet.html`, plus black/white/mono/square/app-icon SVG+PNG variants of the symbol |
| `app-icons/` | Flutter-ready launcher icons: `ios/AppIcon.appiconset/*.png` (full-bleed ink tile + white chair) and `android-res/mipmap-*/ic_launcher.png`, plus optional `android-adaptive/` layers (foreground PNGs, `mipmap-anydpi-v26/ic_launcher.xml`, `values/ic_launcher_background.xml`) |
| `assets/` | 138 px PNGs for the in-app header (white / ink / colour) |
| `board/` | `lhla9-board.html` + `slides/` — the full presentation (idea, rationale, sizes, six mockups) |
| `guidelines/` | One-page usage guide: clear space, minimum sizes, colour codes, don'ts |

## Install — app launcher icons

```bash
# Android (legacy square icons)
cp -R kit/app-icons/android-res/mipmap-* ../app/android/app/src/main/res/
# Android adaptive icon (optional, for Android 8+)
cp -R kit/app-icons/android-adaptive/mipmap-* ../app/android/app/src/main/res/
cp -R kit/app-icons/android-adaptive/values/* ../app/android/app/src/main/res/values/
# iOS
cp kit/app-icons/ios/AppIcon.appiconset/*.png ../app/ios/Runner/Assets.xcassets/AppIcon.appiconset/
```
(paths assume you run them from the project root; adjust `../app` to your Flutter project root)

## Install — in-app header (replaces the scissors placeholder)

1. Copy the assets:
   ```bash
   mkdir -p assets/brand && cp design/brand/kit/assets/*.png assets/brand/
   ```
2. In `pubspec.yaml`, under `flutter:`, add:
   ```yaml
   assets:
     - assets/brand/
   ```
3. In `lib/main.dart`, replace the icon in the 46 px tile:

```dart
Container(
  width: 46,
  height: 46,
  decoration: BoxDecoration(
    color: _ink,
    borderRadius: BorderRadius.circular(15),
  ),
  padding: const EdgeInsets.all(8),
  child: Image.asset('assets/brand/lhla9-symbol-white-138.png', fit: BoxFit.contain),
),
```
Use `lhla9-symbol-ink-138.png` on the lavender client tile if you add one.

## Install — web / PWA

`icons/head-snippet.html` holds the `<link>` tags; copy `favicon.ico`, `favicon-*.png`, `apple-touch-icon.png`,
`icon-192.png`, `icon-512.png`, `maskable-512.png` and `site.webmanifest` next to your `index.html`.

## Tests run

- Audit: 100/100 on every master (structure, colours, angles, anchors).
- Size ladder 16 → 256 px, pixel test at 16/32/48 px, one-colour, reversed, squint, mirror, rotate 180°.
- Contexts: browser tab, app icon, avatar crop, site header, business card, storefront signage, badge.

## Open items

- **Trademark**: no clearance search was run. Check the mark (and the name) in your target registers before filing/launch.
- **Pantone**: not assigned — direct printers by the CMYK values in the guidelines.
- **Reversed weight**: white-on-dark reads marginally heavier (irradiation). If it ever looks too heavy in print,
  the wordmark's stems can be thinned by ~2 % for the white cut only.
- **Roboto** stays the UI font (Apache 2.0). The wordmark is custom-drawn — never retype it.
- Optional extras not built yet: a "ESPACE PRO / ESPACE CLIENT" tagline lockup, a pattern from the chair grid,
  animated splash (curtain-up on the seat).
