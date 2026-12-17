#!/usr/bin/env python3
"""Final kit summary sheet for La Boucle (concept D)."""
import base64
import pathlib
import re

BASE = pathlib.Path(__file__).resolve().parent.parent
KIT = BASE / "kit-boucle"


def load(path):
    svg = pathlib.Path(path).read_text(encoding="utf-8")
    svg = re.sub(r'(<svg[^>]*?)\s+width="[^"]*"', r"\1", svg, count=1)
    svg = re.sub(r'(<svg[^>]*?)\s+height="[^"]*"', r"\1", svg, count=1)
    return svg


def png_uri(path):
    return "data:image/png;base64," + base64.b64encode(pathlib.Path(path).read_bytes()).decode()


LOCK_H = load(KIT / "masters/lhla9-lockup-horizontal-colour.svg")
LOCK_S = load(KIT / "masters/lhla9-lockup-stacked-colour.svg")
WORD = load(KIT / "masters/lhla9-wordmark.svg")
SYM = load(KIT / "masters/lhla9-symbol-colour.svg")
SYM_R = load(KIT / "masters/lhla9-symbol-reversed-colour.svg")
SYM_W = load(KIT / "masters/lhla9-symbol-white.svg")
APPICON = png_uri(KIT / "icons/app-icon-colour-512.png")
FAV = [("16", KIT / "icons/favicon-16.png", 48), ("32", KIT / "icons/favicon-32.png", 64),
       ("48", KIT / "icons/favicon-48.png", 96), ("180", KIT / "icons/apple-touch-icon.png", 120)]

fav_html = "\n".join(
    f'<figure><img src="{png_uri(p)}" width="{w}" style="border-radius:12px"><figcaption>{s} px</figcaption></figure>'
    for s, p, w in FAV)

html = f"""<!doctype html>
<html lang="en"><head><meta charset="utf-8"><title>Lhla9 — La Boucle, final kit</title>
<style>
  :root {{ --ink:#242331; --muted:#898795; --line:#E7E5EC; }}
  * {{ box-sizing:border-box; }}
  body {{ margin:0; padding:36px 40px 44px; background:#F7F6FA; color:var(--ink); width:1320px;
         font-family:-apple-system,BlinkMacSystemFont,"Segoe UI",Helvetica,Arial,sans-serif; }}
  h1 {{ font-size:30px; letter-spacing:-0.6px; margin:0 0 6px; }}
  .sub {{ color:var(--muted); font-size:14px; margin:0 0 24px; }}
  .row {{ display:flex; gap:20px; margin-bottom:20px; align-items:stretch; }}
  .card {{ background:#fff; border:1px solid var(--line); border-radius:18px; padding:20px; }}
  h3 {{ font-size:11.5px; letter-spacing:1.4px; text-transform:uppercase; color:var(--muted);
        font-weight:700; margin:0 0 14px; }}
  .center {{ display:flex; align-items:center; justify-content:center; gap:22px; min-height:150px; }}
  .card svg {{ max-height:200px; width:auto; height:auto; }}
  figure {{ margin:0; text-align:center; }}
  figcaption {{ font-size:10px; color:var(--muted); margin-top:6px; }}
  .app {{ background:#F7F6FA; border-radius:14px; padding:14px 16px; display:flex; align-items:center; gap:12px;
          border:1px dashed #DAD7E2; }}
  .tile {{ width:46px; height:46px; border-radius:15px; background:#242331; display:flex;
           align-items:center; justify-content:center; }}
  .tile svg {{ width:28px; height:28px; }}
  .tile.lav {{ background:#B7A3F5; }}
  .brandname {{ font-size:20px; font-weight:800; letter-spacing:-0.5px; line-height:1.05; }}
  .tagline {{ font-size:9px; font-weight:700; letter-spacing:1.6px; color:var(--muted); }}
  .note {{ color:var(--muted); font-size:12.5px; margin-top:12px; line-height:1.5; }}
</style></head>
<body>
  <h1>Lhla9 — La Boucle · final design</h1>
  <p class="sub">Concept D chosen · ink #242331 + lavender #8D74D8 · all vector, one-colour safe, tested at 16 px.</p>

  <div class="row">
    <div class="card" style="flex:1.5;"><h3>Primary lockup</h3><div class="center">{LOCK_H}</div></div>
    <div class="card" style="flex:1;"><h3>Stacked lockup</h3><div class="center">{LOCK_S}</div></div>
  </div>

  <div class="row">
    <div class="card" style="flex:1.2;"><h3>Wordmark — the 9 stays plain here</h3><div class="center">{WORD}</div></div>
    <div class="card" style="flex:0.9;"><h3>Symbol</h3>
      <div class="center">{SYM}
        <span style="display:inline-flex;align-items:center;justify-content:center;width:120px;height:120px;background:#242331;border-radius:26px">{SYM_R}</span>
      </div>
      <div class="note">Full colour · in-app reversed (white bowl, lavender curl)</div>
    </div>
    <div class="card" style="flex:0.8;"><h3>App icon</h3>
      <div class="center"><img src="{APPICON}" width="150" style="border-radius:34px"></div></div>
  </div>

  <div class="row">
    <div class="card" style="flex:1.1;"><h3>Favicon sizes</h3>
      <div class="center">{fav_html}</div>
      <div class="note">Below 48 px the small-size cut opens the curl's counter so the hook stays open.</div>
    </div>
    <div class="card" style="flex:1;"><h3>In the app — header</h3>
      <div class="app">
        <div class="tile">{SYM_W}</div>
        <div><div class="brandname">Lhla9</div><div class="tagline">ESPACE PRO</div></div>
        <div class="tile lav" style="margin-left:22px">{SYM}</div>
        <div><div class="brandname">Lhla9</div><div class="tagline">ESPACE CLIENT</div></div>
      </div>
      <div class="note">Drop-in PNGs are in <code>kit-boucle/assets/</code>; the main.dart snippet is in the kit README.</div>
    </div>
  </div>
</body></html>
"""

print(html)
