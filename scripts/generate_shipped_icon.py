#!/usr/bin/env python3
"""Ship the glyph dial as the Mac app icon.

The plate is Apple's continuous-corner rounded square (radius 185.4 on the
824 art box, corner smoothing 0.7), not an n=5 superellipse. 16, 32, and 64
are a separate master with no ticks. Larger sizes are drawn from the detail
master at that pixel size.
"""

from __future__ import annotations

import math
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "docs" / "icon-candidates"
SET = ROOT / "App" / "Assets.xcassets" / "AppIcon.appiconset"
RED = "#C72E29"
CREAM = "#F6F1E6"


def continuous_corners(side: float = 824, radius: float = 185.4, smoothing: float = 0.7, x: float = 100, y: float = 100) -> str:
    """Figma-style continuous corner: a short arc flanked by cubics."""
    r, s = radius, smoothing
    p = (1 + s) * r
    arc_measure = 90 * (1 - s)
    arc = math.sin(math.radians(arc_measure / 2)) * r * math.sqrt(2)
    angle_alpha = (90 - arc_measure) / 2
    angle_beta = 45 * s
    c = r * math.tan(math.radians(angle_alpha / 2)) * math.cos(math.radians(angle_beta))
    d = c * math.tan(math.radians(angle_beta))
    b = (p - arc - c - d) / 3
    a = 2 * b

    def n(v: float) -> str:
        return f"{v:.2f}"

    return " ".join([
        f"M {n(x + side - p)} {n(y)}",
        f"c {n(a)} 0 {n(a + b)} 0 {n(a + b + c)} {n(d)}",
        f"a {n(r)} {n(r)} 0 0 1 {n(arc)} {n(arc)}",
        f"c {n(d)} {n(c)} {n(d)} {n(b + c)} {n(d)} {n(a + b + c)}",
        f"L {n(x + side)} {n(y + side - p)}",
        f"c 0 {n(a)} 0 {n(a + b)} {n(-d)} {n(a + b + c)}",
        f"a {n(r)} {n(r)} 0 0 1 {n(-arc)} {n(arc)}",
        f"c {n(-c)} {n(d)} {n(-(b + c))} {n(d)} {n(-(a + b + c))} {n(d)}",
        f"L {n(x + p)} {n(y + side)}",
        f"c {n(-a)} 0 {n(-(a + b))} 0 {n(-(a + b + c))} {n(-d)}",
        f"a {n(r)} {n(r)} 0 0 1 {n(-arc)} {n(-arc)}",
        f"c {n(-d)} {n(-c)} {n(-d)} {n(-(b + c))} {n(-d)} {n(-(a + b + c))}",
        f"L {n(x)} {n(y + p)}",
        f"c 0 {n(-a)} 0 {n(-(a + b))} {n(d)} {n(-(a + b + c))}",
        f"a {n(r)} {n(r)} 0 0 1 {n(arc)} {n(-arc)}",
        f"c {n(c)} {n(-d)} {n(b + c)} {n(-d)} {n(a + b + c)} {n(-d)}",
        "Z",
    ])


PLATE = continuous_corners()


def ticks(cx: float, cy: float, radius: float) -> str:
    parts = []
    for i in range(5):
        ang = math.radians(180 - i * 36)
        x1 = cx + math.cos(ang) * (radius - 18)
        y1 = cy - math.sin(ang) * (radius - 18)
        x2 = cx + math.cos(ang) * (radius + 18)
        y2 = cy - math.sin(ang) * (radius + 18)
        parts.append(
            f'<line x1="{x1:.1f}" y1="{y1:.1f}" x2="{x2:.1f}" y2="{y2:.1f}" '
            f'stroke="{CREAM}" stroke-opacity="0.9" stroke-width="12" stroke-linecap="round"/>'
        )
    return "\n".join(parts)


def icon_svg(detail: bool) -> str:
    # Pivot sits low. The arch is a stroke around that pivot. The needle
    # starts under the pivot disc and stops short of the arch, so there is
    # a gap and no tail past the pivot.
    cx, cy = 512, 690
    if detail:
        arc_r, arc_w = 268, 92
        needle_len, needle_w = 168, 54
        pivot = 58
        tick = ticks(cx, cy, arc_r - arc_w / 2 - 24)
    else:
        arc_r, arc_w = 250, 150
        needle_len, needle_w = 150, 96
        pivot = 78
        tick = ""
    ang = math.radians(58)
    # Stop well inside the arch's inner edge.
    inner = arc_r - arc_w / 2
    gap = 48 if detail else 84
    length = min(needle_len, inner - gap)
    x2 = cx + math.cos(ang) * length
    y2 = cy - math.sin(ang) * length
    return f"""<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" viewBox="0 0 1024 1024">
  <defs>
    <linearGradient id="indigo" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0" stop-color="#4A62D6"/>
      <stop offset="0.45" stop-color="#2A3C9E"/>
      <stop offset="1" stop-color="#17245F"/>
    </linearGradient>
    <linearGradient id="sheen" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0" stop-color="#FFFFFF" stop-opacity="0.28"/>
      <stop offset="0.42" stop-color="#FFFFFF" stop-opacity="0"/>
    </linearGradient>
    <filter id="shadow" x="-20%" y="-20%" width="140%" height="150%">
      <feDropShadow dx="0" dy="6" stdDeviation="8" flood-color="#000000" flood-opacity="0.26"/>
    </filter>
    <clipPath id="plate"><path d="{PLATE}"/></clipPath>
  </defs>
  <path d="{PLATE}" fill="#000000" filter="url(#shadow)"/>
  <g clip-path="url(#plate)">
    <path d="{PLATE}" fill="url(#indigo)"/>
    <path d="{PLATE}" fill="url(#sheen)"/>
    <path d="M {cx - arc_r:.1f} {cy:.1f} A {arc_r:.1f} {arc_r:.1f} 0 0 1 {cx + arc_r:.1f} {cy:.1f}"
          fill="none" stroke="{CREAM}" stroke-width="{arc_w}" stroke-linecap="round"/>
    {tick}
    <line x1="{cx:.1f}" y1="{cy:.1f}" x2="{x2:.1f}" y2="{y2:.1f}"
          stroke="{RED}" stroke-width="{needle_w}" stroke-linecap="round"/>
    <circle cx="{cx:.1f}" cy="{cy:.1f}" r="{pivot}" fill="{RED}"/>
    <circle cx="{cx - pivot * 0.22:.1f}" cy="{cy - pivot * 0.28:.1f}" r="{pivot * 0.28:.1f}" fill="#F4B4AE"/>
  </g>
</svg>
"""


def raster(svg: Path, png: Path, size: int) -> None:
    subprocess.check_call(["rsvg-convert", "-w", str(size), "-h", str(size), str(svg), "-o", str(png)])


def sheet(detail_1024: Path, detail_128: Path, small_32: Path, small_16: Path) -> None:
    width, height = 1680, 980
    body = f"""<svg xmlns="http://www.w3.org/2000/svg" width="{width}" height="{height}" viewBox="0 0 {width} {height}">
      <rect width="100%" height="100%" fill="#E6E2DC"/>
      <image href="{detail_1024.name}" x="40" y="40" width="1024" height="1024"/>
      <text x="552" y="40" font-family="Helvetica, sans-serif" font-size="0" fill="#000"> </text>
      <g>
        <rect x="1100" y="40" width="540" height="250" rx="20" fill="url(#light)"/>
        <rect x="1220" y="78" width="300" height="150" rx="28" fill="rgba(255,255,255,0.78)"/>
        <image href="{detail_128.name}" x="1306" y="90" width="128" height="128"/>
        <text x="1370" y="268" text-anchor="middle" font-family="Helvetica, sans-serif" font-size="16" fill="#1C1A17">128</text>
        <rect x="1100" y="310" width="540" height="250" rx="20" fill="url(#dark)"/>
        <rect x="1220" y="348" width="300" height="150" rx="28" fill="rgba(20,20,22,0.72)"/>
        <image href="{detail_128.name}" x="1306" y="360" width="128" height="128"/>
        <text x="1370" y="538" text-anchor="middle" font-family="Helvetica, sans-serif" font-size="16" fill="#F4F4F6">128</text>
        <rect x="1100" y="580" width="540" height="160" rx="16" fill="#F2F2F4"/>
        <image href="{small_32.name}" x="1160" y="620" width="32" height="32"/>
        <text x="1204" y="642" font-family="Helvetica, sans-serif" font-size="15" fill="#1C1A17">32</text>
        <image href="{small_16.name}" x="1400" y="628" width="16" height="16"/>
        <text x="1428" y="642" font-family="Helvetica, sans-serif" font-size="15" fill="#1C1A17">16</text>
        <rect x="1100" y="760" width="540" height="160" rx="16" fill="#1C1C1E"/>
        <image href="{small_32.name}" x="1160" y="800" width="32" height="32"/>
        <text x="1204" y="822" font-family="Helvetica, sans-serif" font-size="15" fill="#F4F4F6">32</text>
        <image href="{small_16.name}" x="1400" y="808" width="16" height="16"/>
        <text x="1428" y="822" font-family="Helvetica, sans-serif" font-size="15" fill="#F4F4F6">16</text>
      </g>
      <defs>
        <linearGradient id="light" x1="0" y1="0" x2="1" y2="1">
          <stop offset="0" stop-color="#D5E3F0"/>
          <stop offset="1" stop-color="#F3E4D0"/>
        </linearGradient>
        <linearGradient id="dark" x1="0" y1="0" x2="1" y2="1">
          <stop offset="0" stop-color="#1B2838"/>
          <stop offset="1" stop-color="#3A2A32"/>
        </linearGradient>
      </defs>
    </svg>"""
    # The 1024 image is 1024 tall and the canvas is 980. Put the large icon
    # scaled only if needed. The user wants 1024 shown. Make the canvas taller.
    svg = OUT / "final-d-sheet.svg"
    # Rewrite with a canvas that fits 1024.
    width, height = 1760, 1120
    body = f"""<svg xmlns="http://www.w3.org/2000/svg" width="{width}" height="{height}" viewBox="0 0 {width} {height}">
      <rect width="100%" height="100%" fill="#E6E2DC"/>
      <image href="{detail_1024.name}" x="36" y="48" width="1024" height="1024"/>
      <rect x="1100" y="48" width="620" height="280" rx="22" fill="url(#light)"/>
      <rect x="1240" y="90" width="340" height="168" rx="32" fill="rgba(255,255,255,0.8)"/>
      <image href="{detail_128.name}" x="1346" y="110" width="128" height="128"/>
      <text x="1410" y="300" text-anchor="middle" font-family="Helvetica, sans-serif" font-size="18" fill="#1C1A17">128 on a light Dock</text>
      <rect x="1100" y="348" width="620" height="280" rx="22" fill="url(#dark)"/>
      <rect x="1240" y="390" width="340" height="168" rx="32" fill="rgba(18,18,20,0.72)"/>
      <image href="{detail_128.name}" x="1346" y="410" width="128" height="128"/>
      <text x="1410" y="600" text-anchor="middle" font-family="Helvetica, sans-serif" font-size="18" fill="#F4F4F6">128 on a dark Dock</text>
      <rect x="1100" y="648" width="620" height="180" rx="16" fill="#F4F4F6"/>
      <image href="{small_32.name}" x="1180" y="700" width="32" height="32"/>
      <text x="1228" y="722" font-family="Helvetica, sans-serif" font-size="16" fill="#1C1A17">32 light</text>
      <image href="{small_16.name}" x="1460" y="708" width="16" height="16"/>
      <text x="1490" y="722" font-family="Helvetica, sans-serif" font-size="16" fill="#1C1A17">16 light</text>
      <rect x="1100" y="848" width="620" height="180" rx="16" fill="#1C1C1E"/>
      <image href="{small_32.name}" x="1180" y="900" width="32" height="32"/>
      <text x="1228" y="922" font-family="Helvetica, sans-serif" font-size="16" fill="#F4F4F6">32 dark</text>
      <image href="{small_16.name}" x="1460" y="908" width="16" height="16"/>
      <text x="1490" y="922" font-family="Helvetica, sans-serif" font-size="16" fill="#F4F4F6">16 dark</text>
      <defs>
        <linearGradient id="light" x1="0" y1="0" x2="1" y2="1">
          <stop offset="0" stop-color="#D5E3F0"/><stop offset="1" stop-color="#F3E4D0"/>
        </linearGradient>
        <linearGradient id="dark" x1="0" y1="0" x2="1" y2="1">
          <stop offset="0" stop-color="#1B2838"/><stop offset="1" stop-color="#3A2A32"/>
        </linearGradient>
      </defs>
    </svg>"""
    svg.write_text(body)
    png = OUT / "final-d-sheet.png"
    subprocess.check_call(["rsvg-convert", "-w", str(width), "-h", str(height), str(svg), "-o", str(png)])
    print(png)


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    SET.mkdir(parents=True, exist_ok=True)
    detail = OUT / "concept-d-glyph-dial.svg"
    small = OUT / "concept-d-glyph-dial-small.svg"
    detail.write_text(icon_svg(True))
    small.write_text(icon_svg(False))
    sizes = {
        1024: detail, 512: detail, 256: detail, 128: detail,
        64: small, 32: small, 16: small,
    }
    written = {}
    for size, svg in sizes.items():
        png = OUT / f"concept-d-glyph-dial-{size}.png"
        raster(svg, png, size)
        written[size] = png
        print(png.name)
    mapping = {
        "icon_16x16.png": 16,
        "icon_16x16@2x.png": 32,
        "icon_32x32.png": 32,
        "icon_32x32@2x.png": 64,
        "icon_128x128.png": 128,
        "icon_128x128@2x.png": 256,
        "icon_256x256.png": 256,
        "icon_256x256@2x.png": 512,
        "icon_512x512.png": 512,
        "icon_512x512@2x.png": 1024,
    }
    for name, size in mapping.items():
        dest = SET / name
        dest.write_bytes(written[size].read_bytes())
        print(name, size)
    sheet(written[1024], written[128], written[32], written[16])


if __name__ == "__main__":
    main()
