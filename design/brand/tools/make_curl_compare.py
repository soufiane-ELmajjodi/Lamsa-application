#!/usr/bin/env python3
"""Compare the plain 9 with the two curl-9 variants: full lockup + a zoom on the last two glyphs."""
import pathlib
import re

M = pathlib.Path(__file__).resolve().parent.parent / "kit" / "masters"


def svg(name, vb, w, h):
    s = (M / name).read_text(encoding="utf-8")
    s = re.sub(r'(<svg[^>]*?)\s+width="[^"]*"', r"\1", s, count=1)
    s = re.sub(r'(<svg[^>]*?)\s+height="[^"]*"', r"\1", s, count=1)
    s = re.sub(r'viewBox="[^"]*"', f'viewBox="{vb}"', s, count=1)
    return s.replace("<svg ", f'<svg width="{w}" height="{h}" ', 1)


def lock(name, vb, w):
    parts = vb.split()
    h = round(w * (int(parts[3]) / int(parts[2])))
    return svg(name, vb, w, h)


ROWS = [
    ("Plain 9 — current kit", "lhla9-lockup-horizontal-colour.svg", "0 0 724 256"),
    ("Curl 9 — closed loop", "lhla9-lockup-horizontal-curl-loop-colour.svg", "0 0 724 280"),
    ("Curl 9 — open hook", "lhla9-lockup-horizontal-curl-open-colour.svg", "0 0 724 280"),
]

cards = "\n".join(
    f"""  <div class="card">
    <div class="label">{name}</div>
    <div class="pair">
      {lock(f, vb, 740)}
      <div class="zoom">{svg(f, "380 50 344 210", 290, 177)}</div>
    </div>
  </div>"""
    for name, f, vb in ROWS
)

html = f"""<!doctype html>
<html lang="en"><head><meta charset="utf-8"><title>Lhla9 — curl 9 comparison</title>
<style>
  * {{ box-sizing:border-box; }}
  body {{ margin:0; padding:34px 40px 40px; background:#F7F6FA; color:#242331; width:1290px;
         font-family:-apple-system,BlinkMacSystemFont,"Segoe UI",Helvetica,Arial,sans-serif; }}
  h1 {{ font-size:26px; letter-spacing:-0.5px; margin:0 0 8px; }}
  .sub {{ color:#898795; font-size:13.5px; margin:0 0 22px; line-height:1.5; }}
  .card {{ background:#fff; border:1px solid #E7E5EC; border-radius:16px; padding:18px 22px; margin-bottom:14px; }}
  .label {{ font-size:13.5px; font-weight:700; margin-bottom:10px; }}
  .pair {{ display:flex; align-items:center; justify-content:space-between; gap:24px; }}
  .zoom {{ background:#F7F6FA; border-radius:12px; padding:10px; }}
</style></head>
<body>
  <h1>Lhla9 — linking Le Fauteuil with La Boucle (the curl)</h1>
  <p class="sub">The curl becomes the final glyph of the wordmark (right: the last two letters, zoomed).
  In text, a tail that curls <b>left</b> reads as a <b>g</b> — "Lhlag", not "Lhla9". Both curl versions below show it;
  the plain 9 stays unambiguous.</p>
{cards}
</body></html>
"""

print(html)
