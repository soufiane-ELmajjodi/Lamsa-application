#!/usr/bin/env python3
"""Generate Flutter launcher icons for Lhla9 into kit/app-icons/ (nothing is copied into the app yet).

- ios/AppIcon.appiconset/*.png         full-bleed ink tile + white chair (no alpha), iOS naming
- android-res/mipmap-*/ic_launcher.png legacy square icons at 5 densities
- android-adaptive/                    adaptive-icon foreground layers (108dp) + mipmap-anydpi-v26 xml

Design: ink #242331 tile, white chair at ~65 % of the tile height (mark padding 8 %).
"""
import pathlib
import shutil
import subprocess
import sys

BASE = pathlib.Path(__file__).resolve().parent.parent
SKILL = pathlib.Path("/Users/soufiane_elmajjodi/.claude/plugins/cache/logo-design-skill/logo-design/1.4.4/skills/logo-design")
RENDER = SKILL / "scripts" / "render_png.py"
# usage: make_app_icons.py [white-symbol.svg] [out-dir]
WHITE = sys.argv[1] if len(sys.argv) > 1 else str(BASE / "kit" / "masters" / "lhla9-symbol-white.svg")
OUT = pathlib.Path(sys.argv[2]) if len(sys.argv) > 2 else BASE / "kit" / "app-icons"

# iOS appiconset: (file name, pixels)
IOS = [
    ("Icon-App-20x20@1x.png", 20), ("Icon-App-20x20@2x.png", 40), ("Icon-App-20x20@3x.png", 60),
    ("Icon-App-29x29@1x.png", 29), ("Icon-App-29x29@2x.png", 58), ("Icon-App-29x29@3x.png", 87),
    ("Icon-App-40x40@1x.png", 40), ("Icon-App-40x40@2x.png", 80), ("Icon-App-40x40@3x.png", 120),
    ("Icon-App-60x60@2x.png", 120), ("Icon-App-60x60@3x.png", 180),
    ("Icon-App-76x76@1x.png", 76), ("Icon-App-76x76@2x.png", 152),
    ("Icon-App-83.5x83.5@2x.png", 167), ("Icon-App-1024x1024@1x.png", 1024),
]
ANDROID = [("mdpi", 48), ("hdpi", 72), ("xhdpi", 96), ("xxhdpi", 144), ("xxxhdpi", 192)]
ADAPTIVE = [("mdpi", 108), ("hdpi", 162), ("xhdpi", 216), ("xxhdpi", 324), ("xxxhdpi", 432)]


def render(size, out, bg=None, padding=0.08):
    cmd = ["python3", str(RENDER), WHITE, "-o", str(out), "--size", str(size)]
    if bg:
        cmd += ["--bg", bg]
    cmd += ["--padding", str(padding)]
    subprocess.run(cmd, check=True, capture_output=True)


for name, px in IOS:
    d = OUT / "ios" / "AppIcon.appiconset"
    d.mkdir(parents=True, exist_ok=True)
    render(px, d / name, bg="#242331")

for density, px in ANDROID:
    d = OUT / "android-res" / f"mipmap-{density}"
    d.mkdir(parents=True, exist_ok=True)
    render(px, d / "ic_launcher.png", bg="#242331")

for density, px in ADAPTIVE:
    d = OUT / "android-adaptive" / f"mipmap-{density}"
    d.mkdir(parents=True, exist_ok=True)
    # adaptive foreground: transparent, chair inside the 66 % safe zone (padding 7.5 %)
    render(px, d / "ic_launcher_foreground.png", padding=0.075)

# adaptive xml + colour resource for the project (copy by hand)
xml = OUT / "android-adaptive" / "mipmap-anydpi-v26"
xml.mkdir(parents=True, exist_ok=True)
(xml / "ic_launcher.xml").write_text(
    '<?xml version="1.0" encoding="utf-8"?>\n'
    '<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n'
    '    <background android:drawable="@color/ic_launcher_background" />\n'
    '    <foreground android:drawable="@mipmap/ic_launcher_foreground" />\n'
    '</adaptive-icon>\n', encoding="utf-8")
(OUT / "android-adaptive" / "values").mkdir(parents=True, exist_ok=True)
(OUT / "android-adaptive" / "values" / "ic_launcher_background.xml").write_text(
    '<?xml version="1.0" encoding="utf-8"?>\n<resources>\n'
    '    <color name="ic_launcher_background">#242331</color>\n</resources>\n', encoding="utf-8")

print("wrote iOS appiconset, Android legacy mipmaps and adaptive layers into", OUT)
