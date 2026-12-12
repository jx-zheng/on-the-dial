#!/usr/bin/env python3
"""Rasterise four icon concepts from SVG. Does not touch the app icon."""

from __future__ import annotations

import math
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "docs" / "icon-candidates"
SIZES = (1024, 128, 32, 16)


def squircle(cx: float, cy: float, radius: float, n: float = 5.0, steps: int = 96) -> str:
    pts = []
    for i in range(steps):
        t = 2 * math.pi * i / steps
        c, s = math.cos(t), math.sin(t)
        x = cx + radius * math.copysign(abs(c) ** (2 / n), c)
        y = cy + radius * math.copysign(abs(s) ** (2 / n), s)
        pts.append(f"{x:.2f},{y:.2f}")
    return "M " + " L ".join(pts) + " Z"


BODY = squircle(512, 512, 412)


def svg_wrap(body: str) -> str:
    return f"""<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" viewBox="0 0 1024 1024">
  <defs>
    <filter id="soft" x="-30%" y="-30%" width="160%" height="160%">
      <feDropShadow dx="0" dy="16" stdDeviation="14" flood-color="#000000" flood-opacity="0.22"/>
    </filter>
    <clipPath id="body"><path d="{BODY}"/></clipPath>
  </defs>
  <path d="{BODY}" fill="#000" filter="url(#soft)"/>
  <g clip-path="url(#body)">
    {body}
  </g>
</svg>
"""


def concept_a() -> str:
    ticks = []
    for i in range(9):
        ang = math.radians(200 - i * 25)
        x1 = 512 + math.cos(ang) * 248
        y1 = 548 - math.sin(ang) * 248
        x2 = 512 + math.cos(ang) * 286
        y2 = 548 - math.sin(ang) * 286
        ticks.append(
            f'<line x1="{x1:.1f}" y1="{y1:.1f}" x2="{x2:.1f}" y2="{y2:.1f}" stroke="#2C3440" stroke-width="16" stroke-linecap="round"/>'
        )
    return svg_wrap(f"""
    <path d="{BODY}" fill="url(#metal)"/>
    <defs>
      <linearGradient id="metal" x1="0" y1="0" x2="0" y2="1">
        <stop offset="0" stop-color="#F7F8FA"/>
        <stop offset="0.45" stop-color="#C5CED8"/>
        <stop offset="1" stop-color="#3A4654"/>
      </linearGradient>
      <radialGradient id="bezel" cx="50%" cy="42%" r="60%">
        <stop offset="0.72" stop-color="#F3F5F7"/>
        <stop offset="0.84" stop-color="#8B97A6"/>
        <stop offset="1" stop-color="#2E3844"/>
      </radialGradient>
      <radialGradient id="face" cx="50%" cy="38%" r="70%">
        <stop offset="0" stop-color="#FFFDF8"/>
        <stop offset="1" stop-color="#E4DDD0"/>
      </radialGradient>
      <linearGradient id="glass" x1="0" y1="0" x2="0" y2="1">
        <stop offset="0" stop-color="#FFFFFF" stop-opacity="0.72"/>
        <stop offset="1" stop-color="#FFFFFF" stop-opacity="0"/>
      </linearGradient>
    </defs>
    <circle cx="512" cy="548" r="330" fill="url(#bezel)"/>
    <circle cx="512" cy="548" r="292" fill="url(#face)"/>
    {''.join(ticks)}
    <line x1="512" y1="548" x2="690" y2="392" stroke="#C42722" stroke-width="48" stroke-linecap="round"/>
    <circle cx="690" cy="392" r="34" fill="#C42722"/>
    <circle cx="690" cy="392" r="12" fill="#FFF8F2"/>
    <circle cx="512" cy="548" r="46" fill="#3A4450"/>
    <circle cx="500" cy="534" r="16" fill="#D5DCE3"/>
    <ellipse cx="512" cy="430" rx="210" ry="78" fill="url(#glass)"/>
    """)


def concept_b() -> str:
    return svg_wrap(f"""
    <defs>
      <linearGradient id="field" x1="0" y1="0" x2="1" y2="1">
        <stop offset="0" stop-color="#24145C"/>
        <stop offset="0.55" stop-color="#A12B62"/>
        <stop offset="1" stop-color="#F0A202"/>
      </linearGradient>
      <linearGradient id="spectrum" x1="0" y1="0" x2="1" y2="0">
        <stop offset="0" stop-color="#2EC4B6"/>
        <stop offset="0.5" stop-color="#F4D35E"/>
        <stop offset="1" stop-color="#E94F37"/>
      </linearGradient>
    </defs>
    <path d="{BODY}" fill="url(#field)"/>
    <path d="M 210 690 A 302 302 0 0 1 814 690" fill="none" stroke="url(#spectrum)" stroke-width="128" stroke-linecap="round"/>
    <line x1="512" y1="690" x2="676" y2="470" stroke="#3D0908" stroke-width="56" stroke-linecap="round"/>
    <circle cx="512" cy="690" r="42" fill="#3D0908"/>
    """)


def concept_c() -> str:
    return svg_wrap(f"""
    <defs>
      <linearGradient id="felt" x1="0" y1="0" x2="0" y2="1">
        <stop offset="0" stop-color="#2F9A62"/>
        <stop offset="1" stop-color="#0E5A34"/>
      </linearGradient>
    </defs>
    <path d="{BODY}" fill="url(#felt)"/>
    <g transform="rotate(-12 512 520)">
      <rect x="292" y="196" width="440" height="620" rx="48" fill="#000" opacity="0.18" transform="translate(0 18)"/>
      <rect x="292" y="196" width="440" height="620" rx="48" fill="#F7F1E6" stroke="#1C1A17" stroke-width="10"/>
      <circle cx="360" cy="268" r="22" fill="#C42722"/>
      <path d="M 360 600 A 190 190 0 0 1 664 600" fill="none" stroke="#1C1A17" stroke-width="46" stroke-linecap="round"/>
      <line x1="512" y1="600" x2="630" y2="430" stroke="#C42722" stroke-width="36" stroke-linecap="round"/>
      <circle cx="512" cy="600" r="24" fill="#1C1A17"/>
    </g>
    """)


def concept_d() -> str:
    return svg_wrap(f"""
    <path d="{BODY}" fill="#2C4094"/>
    <path d="M 250 700 A 262 262 0 0 1 774 700" fill="none" stroke="#F4EFE4" stroke-width="108" stroke-linecap="round"/>
    <line x1="512" y1="700" x2="650" y2="500" stroke="#F4EFE4" stroke-width="72" stroke-linecap="round"/>
    <circle cx="512" cy="700" r="40" fill="#F4EFE4"/>
    """)


CONCEPTS = {
    "a-glossy-gauge": concept_a,
    "b-spectrum-arc": concept_b,
    "c-tilted-card": concept_c,
    "d-glyph-dial": concept_d,
}


def raster(svg: Path, png: Path, size: int) -> None:
    subprocess.check_call(
        ["rsvg-convert", "-w", str(size), "-h", str(size), str(svg), "-o", str(png)]
    )


def comparison() -> None:
    captions = [
        ("a-glossy-gauge", "Glossy gauge"),
        ("b-spectrum-arc", "Spectrum arc"),
        ("c-tilted-card", "Tilted card"),
        ("d-glyph-dial", "Glyph dial"),
    ]
    width = 80 + 4 * 1024 + 3 * 36 + 80
    top = 48
    label_y = top + 1024 + 36
    dock_top = label_y + 28
    dock_h = 250
    finder_y = dock_top + dock_h * 2 + 48
    height = finder_y + 210
    parts = [f'<rect width="100%" height="100%" fill="#E4E1DC"/>']
    x = 80
    for slug, label in captions:
        parts.append(
            f'<image href="concept-{slug}-1024.png" x="{x}" y="{top}" width="1024" height="1024"/>'
        )
        parts.append(
            f'<text x="{x + 512}" y="{label_y}" text-anchor="middle" font-family="Helvetica, sans-serif" font-size="28" fill="#1C1A17">{label}</text>'
        )
        x += 1024 + 36

    def dock(y: int, dark: bool) -> None:
        wall2 = "#3A2C28" if dark else "#F6E7D2"
        bar = "rgba(20,20,22,0.72)" if dark else "rgba(255,255,255,0.78)"
        ink = "#F4F4F6" if dark else "#1C1A17"
        icon = 128
        gap = 28
        pad = 22
        bar_w = pad * 2 + 4 * icon + 3 * gap
        bar_x = (width - bar_w) / 2
        bar_y = y + 36
        parts.append(
            f'<rect x="80" y="{y}" width="{width - 160}" height="{dock_h}" rx="24" fill="url(#{"darkwall" if dark else "lightwall"})"/>'
        )
        parts.append(
            f'<circle cx="{width - 280}" cy="{y + 48}" r="90" fill="{wall2}" opacity="0.4"/>'
        )
        parts.append(
            f'<rect x="{bar_x}" y="{bar_y}" width="{bar_w}" height="{icon + pad * 2}" rx="32" fill="{bar}"/>'
        )
        ix = bar_x + pad
        for slug, label in captions:
            parts.append(
                f'<image href="concept-{slug}-128.png" x="{ix}" y="{bar_y + pad}" width="{icon}" height="{icon}"/>'
            )
            parts.append(
                f'<text x="{ix + icon / 2}" y="{y + dock_h - 16}" text-anchor="middle" font-family="Helvetica, sans-serif" font-size="18" fill="{ink}">{label}</text>'
            )
            ix += icon + gap

    dock(dock_top, False)
    dock(dock_top + dock_h + 16, True)

    finder_w = 980
    finder_x = (width - finder_w) / 2
    parts.append(f'<rect x="{finder_x}" y="{finder_y}" width="{finder_w}" height="180" rx="12" fill="#F2F2F4"/>')
    parts.append(f'<rect x="{finder_x}" y="{finder_y}" width="168" height="180" rx="12" fill="#E4E4E8"/>')
    parts.append(
        f'<text x="{finder_x + 20}" y="{finder_y + 36}" font-family="Helvetica, sans-serif" font-size="15" fill="#3A3A3C">Favorites</text>'
    )
    row_y = finder_y + 28
    for index, (slug, label) in enumerate(captions):
        yy = row_y + index * 36
        parts.append(
            f'<image href="concept-{slug}-32.png" x="{finder_x + 190}" y="{yy}" width="32" height="32"/>'
        )
        parts.append(
            f'<text x="{finder_x + 232}" y="{yy + 22}" font-family="Helvetica, sans-serif" font-size="16" fill="#1C1A17">{label}</text>'
        )
        parts.append(
            f'<image href="concept-{slug}-16.png" x="{finder_x + 520}" y="{yy + 8}" width="16" height="16"/>'
        )
        parts.append(
            f'<text x="{finder_x + 546}" y="{yy + 22}" font-family="Helvetica, sans-serif" font-size="15" fill="#1C1A17">{label}</text>'
        )

    sheet = f"""<svg xmlns="http://www.w3.org/2000/svg" width="{width}" height="{height}" viewBox="0 0 {width} {height}">
      <defs>
        <linearGradient id="lightwall" x1="0" y1="0" x2="1" y2="1">
          <stop offset="0" stop-color="#D5E3F0"/>
          <stop offset="1" stop-color="#F3E4D0"/>
        </linearGradient>
        <linearGradient id="darkwall" x1="0" y1="0" x2="1" y2="1">
          <stop offset="0" stop-color="#1B2838"/>
          <stop offset="1" stop-color="#3A2A32"/>
        </linearGradient>
      </defs>
      {''.join(parts)}
    </svg>"""
    svg = OUT / "icon-comparison.svg"
    png = OUT / "icon-comparison.png"
    svg.write_text(sheet)
    subprocess.check_call(["rsvg-convert", "-w", str(width), "-h", str(height), str(svg), "-o", str(png)])
    print(png, width, height)


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    for slug, builder in CONCEPTS.items():
        svg = OUT / f"concept-{slug}.svg"
        svg.write_text(builder())
        for size in SIZES:
            png = OUT / f"concept-{slug}-{size}.png"
            raster(svg, png, size)
            print(png.name)
    comparison()


if __name__ == "__main__":
    main()
