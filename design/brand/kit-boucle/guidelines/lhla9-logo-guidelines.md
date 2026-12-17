# Lhla9 — Logo guidelines

> One page, written for non-designers. When in doubt, use the horizontal lockup on a light background.

## 1. The logo

- **Idea** — *La Boucle*: the 9 whose tail curls into a strand of hair. A *boucle* is both a curl and a loop, and the
  numeral 9 is how Darija writes **ق** — so the mark is the name itself. Ink bowl, lavender curl.
- **Versions** — primary (horizontal) · stacked · symbol-only · wordmark-only.
- **Files** — `masters/` are the working SVGs · `variants/` black / white cuts · `icons/` web + PWA set ·
  `app-icons/` ready for Flutter.

## 2. Clear space

Keep a clear zone of **1 × X** around the logo, where **X = one stroke width** (30 units in the symbol — about 12 % of
its height). The zone scales with the logo; never use a fixed distance. Nothing enters it: no text, no image edge, no button.

## 3. Minimum size

| Version | Screen | Print |
|---|---|---|
| Horizontal lockup | 96 px wide | 25 mm wide |
| Stacked lockup | 64 px wide | 18 mm wide |
| Symbol (main master) | 32 px | 8 mm |
| Symbol (small-size cut) | 16 px — `masters/lhla9-symbol-small.svg` or `icons/favicon.svg` | 4 mm |

Below 48 px use the **small-size cut**: the curl's counter is opened (r19) so the hook never fills in.

## 4. Colour

| Name | HEX | RGB | CMYK | Use |
|---|---|---|---|---|
| Ink | `#242331` | 36 35 49 | 27 / 29 / 0 / 81 | the bowl, wordmark, dark tiles |
| Lavender | `#8D74D8` | 141 116 216 | 35 / 46 / 0 / 15 | the curl — the hair |
| Lavender (light, UI) | `#B7A3F5` | 183 163 245 | 25 / 34 / 0 / 4 | in-app accents (already in the app) |
| Surface | `#F7F6FA` | 247 246 250 | 2 / 2 / 0 / 0 | app background |

**Approved pairs** — full colour on white or Surface · **white bowl + lavender curl on Ink**
(`masters/lhla9-lockup-horizontal-reversed.svg`, `icons/app-icon-colour.svg`) · one colour (ink) on white/Surface ·
white on any dark background. On photos, place the white or ink version in a calm area, or inside a rounded tile.

No Pantone is assigned — direct the printer by the CMYK values above.

## 5. Typography

- The **wordmark is custom drawn** — never retype it. The 9 in "Lhla9" is always the **plain 9**: the curl lives in the
  symbol, never inside the name (a curling tail after "Lhla" would read as a *g*).
- In-app UI keeps **Roboto** (the app's current font, Apache 2.0).

## 6. Don'ts

Don't stretch, squash or rotate · don't recolour outside the palette · don't add shadows, outlines or effects ·
don't swap the plain 9 in the wordmark for the curl symbol · don't place the ink/dark version on a dark background ·
don't rebuild the curl from a stroke in a graphics tool — use the master files.

## 7. Contact

Master files: `design/brand/kit-boucle/`. Open items: see the kit's `README.md`
(the earlier chair direction, *Le Fauteuil*, remains archived in `design/brand/kit/`).
