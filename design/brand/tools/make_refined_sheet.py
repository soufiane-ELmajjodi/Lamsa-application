#!/usr/bin/env python3
"""Refined-direction sheet: symbol, lockup, app tile and a mock of Lhla9's real header."""
import pathlib
import re

BASE = pathlib.Path(__file__).resolve().parent.parent


def load(name, cls=""):
    svg = (BASE / name).read_text(encoding="utf-8")
    svg = re.sub(r'(<svg[^>]*?)\s+width="[^"]*"', r"\1", svg, count=1)
    svg = re.sub(r'(<svg[^>]*?)\s+height="[^"]*"', r"\1", svg, count=1)
    if cls:
        svg = svg.replace("<svg ", f'<svg class="{cls}" ', 1)
    return svg


SYM_COLOUR = load("chair-final-colour.svg")
SYM_MONO = load("chair-final.svg")
SYM_WHITE = load("chair-final-white.svg")
LOCK_COLOUR = load("lockup-chair-colour.svg")
LOCK_MONO = load("lockup-chair.svg")

html = f"""<!doctype html>
<html lang="en"><head><meta charset="utf-8"><title>Lhla9 — Le Fauteuil, refined</title>
<style>
  :root {{ --ink:#242331; --muted:#898795; --line:#E7E5EC; }}
  * {{ box-sizing:border-box; }}
  body {{ margin:0; padding:36px 40px 44px; background:#F7F6FA; color:var(--ink);
         font-family:-apple-system,BlinkMacSystemFont,"Segoe UI",Helvetica,Arial,sans-serif; }}
  h1 {{ font-size:30px; letter-spacing:-0.6px; margin:0 0 6px; }}
  .sub {{ color:var(--muted); font-size:14px; margin:0 0 26px; }}
  .row {{ display:flex; gap:22px; align-items:stretch; flex-wrap:wrap; }}
  .card {{ background:#fff; border:1px solid var(--line); border-radius:18px; padding:22px; }}
  .card h3 {{ font-size:12px; letter-spacing:1.4px; text-transform:uppercase; color:var(--muted);
              font-weight:700; margin:0 0 16px; }}
  .art {{ display:flex; align-items:center; justify-content:center; gap:26px; }}
  .art svg {{ max-height:230px; max-width:100%; height:auto; width:auto; }}
  .sizes {{ display:flex; align-items:flex-end; gap:22px; }}
  .sizes .cap {{ font-size:10px; color:var(--muted); text-align:center; margin-top:8px; }}
  /* app header mock: mirrors lib/main.dart (46px ink squircle, 15 radius; Lhla9 + ESPACE PRO) */
  .app {{ background:#F7F6FA; border-radius:14px; padding:16px 18px; display:flex; align-items:center; gap:12px;
          border:1px dashed #DAD7E2; }}
  .tile {{ width:46px; height:46px; border-radius:15px; background:#242331; display:flex;
           align-items:center; justify-content:center; overflow:hidden; }}
  .tile svg {{ width:30px; height:30px; }}
  .tile.lav {{ background:#B7A3F5; }}
  .brandname {{ font-size:20px; font-weight:800; letter-spacing:-0.5px; line-height:1.05; }}
  .tagline {{ font-size:9px; font-weight:700; letter-spacing:1.6px; color:var(--muted); }}
  .note {{ color:var(--muted); font-size:12.5px; margin-top:14px; line-height:1.5; }}
</style></head>
<body>
  <h1>Le Fauteuil — refined</h1>
  <p class="sub">Final geometry on a 256 grid, tested at 16–256 px, in one colour and reversed. Ink #242331, lavender #8D74D8 (your palette).</p>

  <div class="row" style="margin-bottom:22px;">
    <div class="card" style="flex:1;">
      <h3>Symbol — colour</h3>
      <div class="art">{SYM_COLOUR}<span style="width:1px;height:120px;background:var(--line)"></span>{SYM_MONO}</div>
      <div class="note">Left: lavender seat on ink frame — the cushion is the service. Right: one-colour, used for stamps, engraving, embroidery.</div>
    </div>
    <div class="card" style="flex:1;">
      <h3>Lockup — horizontal</h3>
      <div class="art">{LOCK_COLOUR}</div>
      <div class="note">Chair base sits on the wordmark baseline; symbol ≈ 1.2× cap height. Wordmark is custom monoline (outlined in the kit).</div>
    </div>
  </div>

  <div class="row">
    <div class="card" style="flex:0 0 300px;">
      <h3>Sizes</h3>
      <div class="sizes">
        <div><div style="width:64px;height:64px">{SYM_COLOUR}</div><div class="cap">64 px</div></div>
        <div><div style="width:46px;height:46px">{SYM_MONO}</div><div class="cap">46 px</div></div>
        <div><div style="width:32px;height:32px">{SYM_MONO}</div><div class="cap">32 px</div></div>
        <div><div style="width:16px;height:16px">{SYM_MONO}</div><div class="cap">16 px</div></div>
      </div>
      <div class="note">A simplified small-size cut is part of the kit (armrest slot thickened) so 16 px stays crisp.</div>
    </div>
    <div class="card" style="flex:1;">
      <h3>In your app — header (46 px tile, as it is today)</h3>
      <div class="app">
        <div class="tile">{SYM_WHITE}</div>
        <div>
          <div class="brandname">Lhla9</div>
          <div class="tagline">ESPACE PRO</div>
        </div>
        <div class="tile lav" style="margin-left:26px">{SYM_MONO}</div>
        <div>
          <div class="brandname">Lhla9</div>
          <div class="tagline">ESPACE CLIENT</div>
        </div>
      </div>
      <div class="note">Replaces the scissors placeholder in lib/main.dart. Ink tile for the pro space, lavender tile for clients — the app already uses both.</div>
    </div>
  </div>
</body></html>
"""

print(html)
