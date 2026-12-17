#!/usr/bin/env python3
"""Assemble the round-2 steering sheet: quick direction sketches in one HTML grid.

Run:  python3 tools/make_sketch_sheet.py > sketch-sheet.html
Then: python3 <logo-skill>/scripts/render_png.py sketch-sheet.html -o renders/sketch-sheet.png --width 1400 --height 1000
"""
import pathlib
import re

BASE = pathlib.Path(__file__).resolve().parent.parent

CARDS = [
    ("s1-fauteuil.svg", "A · Le Fauteuil", "The coiffeur's chair: sit down, you're taken care of. Booking made warm — and it quietly hides an L."),
    ("s2-ciseaux.svg", "B · Les Ciseaux", "The symbol everyone knows, redrawn chunky and friendly so it feels like your app, not a stock icon."),
    ("s3-degrade.svg", "C · Le Dégradé", "A comb whose teeth graduate — the fade, your app's signature service, as the mark."),
    ("s4-raie.svg", "D · La Raie", "One disc parted in two, halves offset: client and coiffeur, and the parting of hair. Lavender + ink."),
    ("s5-tete.svg", "E · La Tête", "A faceless avatar with a straight-fringe bob — human, warm, and it drops straight into app avatars."),
    ("s6-nom.svg", "F · Le Nom", "No symbol at all: the name beautifully set. The safest, most timeless option."),
]


def load(name):
    svg = (BASE / name).read_text(encoding="utf-8")
    # let CSS size it: drop fixed width/height on the root tag
    svg = re.sub(r'(<svg[^>]*?)\s+width="[^"]*"', r"\1", svg, count=1)
    svg = re.sub(r'(<svg[^>]*?)\s+height="[^"]*"', r"\1", svg, count=1)
    return svg


cards_html = "\n".join(
    f"""    <div class="card">
      <div class="art">{load(f)}</div>
      <div class="meta"><div class="name">{name}</div><p>{note}</p></div>
    </div>"""
    for f, name, note in CARDS
)

html = f"""<!doctype html>
<html lang="en"><head><meta charset="utf-8"><title>Lhla9 — direction sketches</title>
<style>
  :root {{ --ink:#242331; --muted:#8A8794; --line:#E7E5EC; }}
  * {{ box-sizing:border-box; }}
  body {{ margin:0; padding:36px 40px 40px; background:#F7F6FA; color:var(--ink);
         font-family:-apple-system,BlinkMacSystemFont,"Segoe UI",Helvetica,Arial,sans-serif; }}
  h1 {{ font-size:30px; letter-spacing:-0.6px; margin:0 0 6px; }}
  .sub {{ color:var(--muted); font-size:14px; margin:0 0 26px; }}
  .grid {{ display:grid; grid-template-columns:repeat(3,1fr); gap:22px; }}
  .card {{ background:#fff; border:1px solid var(--line); border-radius:18px; padding:22px 22px 18px;
           display:flex; flex-direction:column; }}
  .art {{ height:190px; display:flex; align-items:center; justify-content:center; margin-bottom:14px; }}
  .art svg {{ max-width:100%; max-height:100%; height:auto; width:auto; }}
  .name {{ font-weight:800; font-size:17px; letter-spacing:-0.2px; margin-bottom:6px; }}
  .meta p {{ color:#5E5B68; font-size:13px; line-height:1.45; margin:0; }}
  .foot {{ margin-top:26px; color:var(--muted); font-size:13px; }}
</style></head>
<body>
  <h1>Lhla9 — six directions to steer from</h1>
  <p class="sub">Quick sketches, black + your app palette (#242331 ink, #8D74D8 lavender). Tell me which letters feel right — or which are wrong and why — and I'll develop the best two properly.</p>
  <div class="grid">
{cards_html}
  </div>
  <p class="foot">Sketches are not final artwork: paths will be redrawn, optical corrections and small-size cuts applied to whichever directions you pick.</p>
</body></html>
"""

print(html)
