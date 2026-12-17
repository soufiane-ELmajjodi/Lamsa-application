# Lhla9 logo kit — La Boucle (final)

The 9 whose tail curls into a strand of hair. **Ink bowl `#242331`, lavender curl `#8D74D8`.**
Everything is vector, one-colour-safe, and tested at 16 px. No live text, no strokes, no effects in the masters.

> The earlier chair direction (*Le Fauteuil*) is kept at `design/brand/kit/` if you ever want to compare or revisit.

## What's in the kit

| Folder | What |
|---|---|
| `masters/` | Symbol (colour / ink / white / **reversed colour** / **small-size cut**), the custom wordmark, and horizontal + stacked lockups (colour / ink / reversed) |
| `variants/` | Black and white cuts of the lockups and wordmark + 1200 px PNGs |
| `icons/` | `favicon.ico` + 16/32/48 PNGs, `apple-touch-icon.png`, `icon-192/512.png`, `maskable-512.png`, `site.webmanifest`, `head-snippet.html`, **`app-icon-colour.svg`** (white bowl + lavender curl on ink — the branded icon) and the export variants of the symbol |
| `app-icons/` | Flutter-ready launcher icons: `ios/AppIcon.appiconset/*.png`, `android-res/mipmap-*/ic_launcher.png`, plus `android-adaptive/` layers (foreground PNGs, `mipmap-anydpi-v26/ic_launcher.xml`, `values/ic_launcher_background.xml`) |
| `assets/` | 138 px PNGs for the in-app header (white / ink / colour) |
| `board/` | `lhla9-board.html` + `slides/` — the presentation (idea, rationale, sizes, six mockups) |
| `guidelines/` | One-page usage guide: clear space, minimum sizes, colour codes, don'ts |

## Install — app launcher icons

```bash
# Android (legacy square icons)
cp -R design/brand/kit-boucle/app-icons/android-res/mipmap-* android/app/src/main/res/
# Android adaptive icon (optional, Android 8+)
cp -R design/brand/kit-boucle/app-icons/android-adaptive/mipmap-* android/app/src/main/res/
cp -R design/brand/kit-boucle/app-icons/android-adaptive/values/* android/app/src/main/res/values/
# iOS
cp design/brand/kit-boucle/app-icons/ios/AppIcon.appiconset/*.png ios/Runner/Assets.xcassets/AppIcon.appiconset/
```
(paths assume you run them from the project root)

## Install — in-app header (replaces the scissors placeholder)

1. Copy the assets:
   ```bash
   mkdir -p assets/brand && cp design/brand/kit-boucle/assets/*.png assets/brand/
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
Use `lhla9-symbol-colour-138.png` if you prefer the lavender curl inside the dark tile (in the app the tile is ink, so
the colour version reads: ink bowl invisible, lavender curl visible — the white version is the safe choice in-app).

## Install — web / PWA

`icons/head-snippet.html` holds the `<link>` tags; copy `favicon.ico`, `favicon-*.png`, `apple-touch-icon.png`,
`icon-192.png`, `icon-512.png`, `maskable-512.png` and `site.webmanifest` next to your `index.html`.

## Tests run

- Audit: 100/100 on every symbol and lockup master (structure, colours, angles, anchors).
- Size ladder 16 → 256 px with the small-size cut below 48 px, pixel test at 16/32/48 px, one-colour, reversed, squint.
- Contexts: browser tab, app icon, social avatar, site header, business card, storefront signage, badge.

## Open items

- **Trademark**: no clearance search was run. Check the mark and the name in your target registers before filing/launch.
- **Pantone**: not assigned — direct printers by the CMYK values in the guidelines.
- **The curl never goes inside the name**: in the wordmark the 9 is always plain; a curling tail after "Lhla" reads as
  a *g* ("Lhlag"). The curl lives in the symbol, the app icon and the patterned/social assets.
- **Roboto** stays the UI font (Apache 2.0). The wordmark is custom-drawn — never retype it.
- **Tagline**: "Votre coiffeur, près de vous" is a proposal used in the board mockups, not a locked brand line.
- Optional extras not built: an animated splash (the curl drawing itself on), a pattern from the curl, an "ESPACE PRO /
  ESPACE CLIENT" lockup.
