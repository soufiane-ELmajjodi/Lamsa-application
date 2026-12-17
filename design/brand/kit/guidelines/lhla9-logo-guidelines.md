# Lhla9 — Logo guidelines

> One page, written for non-designers. When in doubt, use the horizontal lockup on a light background.

## 1. The logo

- **Idea** — *Le Fauteuil*: the coiffeur's chair. Sit down, you're taken care of. The lavender seat is the cushion — the
  service; the ink frame is the craft. The backrest and seat also hide the brand's initial **L**.
- **Versions** — primary (horizontal) · stacked · symbol-only · wordmark-only.
- **Files** — `masters/` are the working SVGs. `variants/` holds black / white / mono cuts. `icons/` is the
  web + PWA set. `app-icons/` is ready to drop into the Flutter project.

## 2. Clear space

Keep a clear zone of **1 × X** around the logo, where **X = the height of the seat** (≈ 14 % of the symbol's height).
The zone scales with the logo — never use a fixed distance. Nothing enters that zone: no text, no image edge, no button.

## 3. Minimum size

| Version | Screen | Print |
|---|---|---|
| Horizontal lockup | 96 px wide | 25 mm wide |
| Stacked lockup | 64 px wide | 18 mm wide |
| Symbol (main master) | 32 px | 8 mm |
| Symbol (small-size cut) | 16 px — use `masters/lhla9-symbol-small.svg` or `icons/favicon.svg` | 4 mm |

Below 48 px use the **small-size cut**: the armrest is raised so its slot stays open at 16 px.

## 4. Colour

| Name | HEX | RGB | CMYK | Use |
|---|---|---|---|---|
| Ink | `#242331` | 36 35 49 | 27 / 29 / 0 / 81 | frame, wordmark, dark tiles |
| Lavender | `#8D74D8` | 141 116 216 | 35 / 46 / 0 / 15 | the seat — the one accent |
| Lavender (light, UI) | `#B7A3F5` | 183 163 245 | 25 / 34 / 0 / 4 | in-app accents (already in the app) |
| Surface | `#F7F6FA` | 247 246 250 | 2 / 2 / 0 / 0 | app background |

**Approved pairs** — full colour on white or Surface · white frame + lavender seat on Ink (use
`masters/lhla9-lockup-horizontal-reversed.svg`) · one colour (ink) on white/Surface · white on any dark background.
On photos, place the white or ink version in a calm area, or inside a rounded tile.

No Pantone is assigned — direct the printer by the CMYK values above.

## 5. Typography

- The **wordmark is custom drawn** — never retype it in a font. Use the SVG.
- In-app UI keeps **Roboto** (the app's current font, Apache 2.0). Headlines are bold with tight tracking
  (−0.5 to −0.8 px), as already used in the app.

## 6. Don'ts

Don't stretch or squash · don't rotate · don't recolour outside the palette · don't add shadows, outlines or effects ·
don't rearrange lockup parts or change the symbol-to-wordmark gap · don't outline the wordmark in a font · don't place
the ink version on a dark background (use the reversed cut).

## 7. Contact

Master files: `design/brand/kit/`. Open items: see `kit/README.md`.
