#!/usr/bin/env python3
"""Write the La Boucle (concept D) masters into kit-boucle/masters/.

Geometry (256 grid): ring bowl outer 64 / inner 34 centred (128,85); tail 30 wide from the ring's
centreline (cap r15 inscribed in the annulus) straight down to the hook; hook = half-annulus r15..45
about (147,189) with a round end cap. Small-size cut opens the hook's counter to r19.
"""
import pathlib

OUT = pathlib.Path(__file__).resolve().parent.parent / "kit-boucle" / "masters"
OUT.mkdir(parents=True, exist_ok=True)

INK, LAV, WHITE = "#242331", "#8D74D8", "#FFFFFF"

RING = "M 64 85 A 64 64 0 1 1 192 85 A 64 64 0 1 1 64 85 Z"
RING_HOLE = "M 94 85 A 34 34 0 1 0 162 85 A 34 34 0 1 0 94 85 Z"
TAIL = "M 162 85 A 15 15 0 0 1 192 85 L 192 189 A 45 45 0 0 1 102 189 A 15 15 0 0 1 132 189 A 15 15 0 0 0 162 189 Z"
TAIL_SMALL = "M 162 85 A 15 15 0 0 1 192 85 L 192 189 A 45 45 0 0 1 102 189 A 13 13 0 0 1 128 189 A 19 19 0 0 0 162 189 Z"

WORDMARK = """    M 20 67 A 15 15 0 0 1 50 67 L 50 165 A 15 15 0 0 1 20 165 Z
    M 35 180 A 15 15 0 0 1 35 150 L 95 150 A 15 15 0 0 1 95 180 Z
    M 136 67 A 15 15 0 0 1 166 67 L 166 165 A 15 15 0 0 1 136 165 Z
    M 136 137 A 45 45 0 0 1 226 137 L 196 137 A 15 15 0 0 0 166 137 Z
    M 196 137 A 15 15 0 0 1 226 137 L 226 165 A 15 15 0 0 1 196 165 Z
    M 252 67 A 15 15 0 0 1 282 67 L 282 165 A 15 15 0 0 1 252 165 Z
    M 308 136 A 44 44 0 1 1 396 136 A 44 44 0 1 1 308 136 Z
    M 338 136 A 14 14 0 1 0 366 136 A 14 14 0 1 0 338 136 Z
    M 366 136 A 15 15 0 0 1 396 136 L 396 165 A 15 15 0 0 1 366 165 Z
    M 422 136 A 44 44 0 1 1 510 136 A 44 44 0 1 1 422 136 Z
    M 452 136 A 14 14 0 1 0 480 136 A 14 14 0 1 0 452 136 Z
    M 480 136 A 15 15 0 0 1 510 136 L 510 189 A 15 15 0 0 1 480 189 Z"""


def head(title, vb, w, h):
    return (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="{vb}" width="{w}" height="{h}" '
            f'role="img" aria-labelledby="t"><title id="t">{title}</title>\n')


def write(name, body):
    (OUT / name).write_text(body, encoding="utf-8")
    print("wrote", name)


# ---- symbol masters -------------------------------------------------------------------
write("lhla9-symbol.svg", head("Lhla9 symbol — La Boucle (curl 9), one colour", "0 0 256 256", 256, 256) +
      f'  <path fill="{INK}" d="{RING} {RING_HOLE} {TAIL}"/>\n</svg>\n')

write("lhla9-symbol-colour.svg", head("Lhla9 symbol — La Boucle (curl 9), ink bowl + lavender curl", "0 0 256 256", 256, 256) +
      f'  <path fill="{INK}" d="{RING} {RING_HOLE}"/>\n'
      f'  <path fill="{LAV}" d="{TAIL}"/>\n</svg>\n')

write("lhla9-symbol-white.svg", head("Lhla9 symbol — La Boucle, reversed", "0 0 256 256", 256, 256) +
      f'  <path fill="{WHITE}" d="{RING} {RING_HOLE} {TAIL}"/>\n</svg>\n')

write("lhla9-symbol-reversed-colour.svg", head("Lhla9 symbol — La Boucle, reversed with lavender curl", "0 0 256 256", 256, 256) +
      f'  <path fill="{WHITE}" d="{RING} {RING_HOLE}"/>\n'
      f'  <path fill="{LAV}" d="{TAIL}"/>\n</svg>\n')

write("lhla9-symbol-small.svg", head("Lhla9 symbol — small-size cut (16–32 px): hook counter opened to r19", "0 0 256 256", 256, 256) +
      f'  <path fill="{INK}" d="{RING} {RING_HOLE} {TAIL_SMALL}"/>\n</svg>\n')

# ---- wordmark (plain 9 in the name) ---------------------------------------------------
write("lhla9-wordmark.svg", head("Lhla9 wordmark — custom monoline rounded, outlined", "0 0 530 256", 530, 256) +
      f'  <path fill="{INK}" d="\n{WORDMARK}\n  "/>\n</svg>\n')

# ---- lockups --------------------------------------------------------------------------
SYM_T = 'translate(0.9,43.1) scale(0.704)'   # symbol ink 46..136 x, 57.9..208 y (base on the baseline)
WORD_T = 'translate(184,28)'                 # wordmark ink 204..694 x, 80..232 y


def lockup(title, vb, w, h, symbol_markup, colour=True):
    return (head(title, vb, w, h) + f'  <g transform="{SYM_T}">\n{symbol_markup}\n  </g>\n'
            f'  <g transform="{WORD_T}">\n    <path fill="{INK if colour else INK}" d="\n{WORDMARK}\n    "/>\n  </g>\n</svg>\n')


mono_symbol = f'    <path fill="{INK}" d="{RING} {RING_HOLE} {TAIL}"/>'
colour_symbol = f'    <path fill="{INK}" d="{RING} {RING_HOLE}"/>\n    <path fill="{LAV}" d="{TAIL}"/>'
white_symbol = f'    <path fill="{WHITE}" d="{RING} {RING_HOLE}"/>\n    <path fill="{LAV}" d="{TAIL}"/>'

write("lhla9-lockup-horizontal-colour.svg", lockup("Lhla9 — horizontal lockup, colour", "0 0 724 256", 724, 256, colour_symbol))
write("lhla9-lockup-horizontal.svg", lockup("Lhla9 — horizontal lockup, one colour", "0 0 724 256", 724, 256, mono_symbol))
write("lhla9-lockup-horizontal-reversed.svg", lockup("Lhla9 — horizontal lockup, reversed", "0 0 724 256", 724, 256, white_symbol))

# ---- stacked --------------------------------------------------------------------------
SYM_S = 'translate(143.4,0.05) scale(0.95)'  # symbol ink 143.4..265 x, 20..222 y
WORD_S = 'translate(0,196)'                  # wordmark ink 20..510 x, 248..400 y


def stacked(title, symbol_markup):
    return (head(title, "0 0 530 420", 530, 420) + f'  <g transform="{SYM_S}">\n{symbol_markup}\n  </g>\n'
            f'  <g transform="{WORD_S}">\n    <path fill="{INK}" d="\n{WORDMARK}\n    "/>\n  </g>\n</svg>\n')


write("lhla9-lockup-stacked-colour.svg", stacked("Lhla9 — stacked lockup, colour", colour_symbol))
write("lhla9-lockup-stacked.svg", stacked("Lhla9 — stacked lockup, one colour", mono_symbol))
