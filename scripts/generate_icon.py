#!/usr/bin/env python3
"""Draw the Mac icon, three candidates, and Dock and Finder mocks.

No external art. Run: python3 scripts/generate_icon.py
The paper candidate is the one copied into AppIcon.appiconset.
"""

from __future__ import annotations

import json
import math
import struct
import zlib
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SET = ROOT / "App" / "Assets.xcassets" / "AppIcon.appiconset"
CANDIDATES = ROOT / "docs" / "icon-candidates"

# body is about 824px on a 1024 grid, per the macOS icon grid.
BODY = 824 / 1024


def write_png(path: Path, width: int, height: int, pixels: bytes) -> None:
    raw = bytearray()
    stride = width * 4
    for y in range(height):
        raw.append(0)
        raw.extend(pixels[y * stride : (y + 1) * stride])

    def chunk(tag: bytes, data: bytes) -> bytes:
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)

    ihdr = struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0)
    png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", zlib.compress(bytes(raw), 9)) + chunk(b"IEND", b"")
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(png)


def mix(a: tuple[int, int, int, int], b: tuple[int, int, int, int], t: float) -> tuple[int, int, int, int]:
    t = max(0.0, min(1.0, t))
    return tuple(max(0, min(255, int(a[i] + (b[i] - a[i]) * t))) for i in range(4))  # type: ignore[return-value]


def over(dst: bytearray, i: int, src: tuple[int, int, int, int]) -> None:
    sa = src[3] / 255
    if sa <= 0:
        return
    da = dst[i + 3] / 255
    out_a = sa + da * (1 - sa)
    if out_a <= 0:
        return
    for c in range(3):
        dst[i + c] = max(0, min(255, int((src[c] * sa + dst[i + c] * da * (1 - sa)) / out_a)))
    dst[i + 3] = max(0, min(255, int(out_a * 255)))


STYLES = {
    "paper": {
        "top": (255, 248, 236, 255),
        "bottom": (232, 214, 188, 255),
        "arc": (42, 36, 32, 255),
        "face": (255, 252, 246, 255),
        "needle": (176, 42, 36, 255),
        "tip": (255, 255, 255, 255),
    },
    "ink": {
        "top": (28, 64, 72, 255),
        "bottom": (12, 24, 32, 255),
        "arc": (232, 196, 120, 255),
        "face": (18, 40, 48, 255),
        "needle": (214, 64, 48, 255),
        "tip": (255, 244, 220, 255),
    },
    "signal": {
        "top": (250, 250, 252, 255),
        "bottom": (226, 228, 232, 255),
        "arc": (24, 24, 28, 255),
        "face": (255, 255, 255, 255),
        "needle": (196, 32, 28, 255),
        "tip": (255, 255, 255, 255),
    },
}


def draw_icon(size: int, style: str) -> bytes:
    colors = STYLES[style]
    pixels = bytearray(size * size * 4)
    margin = (1 - BODY) / 2 * size
    left = margin
    top = margin
    right = size - margin
    bottom = size - margin
    body = right - left
    corner = body * 0.223
    # Pivot sits low so the arc reads as a dial, not a full circle.
    pivot_x = size / 2
    pivot_y = top + body * 0.72
    radius = body * 0.34
    # At 16px the needle has to stay at least a couple of pixels.
    if size <= 32:
        needle_width = max(2.6, body * 0.11)
        arc_width = max(3.4, body * 0.16)
    else:
        needle_width = max(1.6, body * 0.018)
        arc_width = max(1.8, body * 0.03)
    # About 18 degrees to the right of straight up.
    direction_x = 0.31
    direction_y = 0.95
    tip_radius = max(2.4, body * 0.09) if size <= 32 else max(4.0, body * 0.055)

    def squircle(x: float, y: float, ox: float, oy: float) -> float:
        px = x - ox
        py = y - oy
        if px < left or py < top or px > right or py > bottom:
            return 0
        dx = 0.0
        if px < left + corner:
            dx = left + corner - px
        elif px > right - corner:
            dx = px - (right - corner)
        dy = 0.0
        if py < top + corner:
            dy = top + corner - py
        elif py > bottom - corner:
            dy = py - (bottom - corner)
        if dx == 0 and dy == 0:
            return 1
        dist = math.hypot(dx, dy)
        if dist >= corner:
            return 0
        edge = corner - dist
        return 1 if edge > 1.2 else max(0.0, edge)

    for y in range(size):
        for x in range(size):
            fx = x + 0.5
            fy = y + 0.5
            shadow = squircle(fx, fy, 0, size * 0.02)
            if shadow > 0:
                over(pixels, (y * size + x) * 4, (0, 0, 0, int(70 * shadow)))
            cover = squircle(fx, fy, 0, 0)
            if cover <= 0:
                continue
            t = (fy - top) / body
            bg = mix(colors["top"], colors["bottom"], t)
            # Soft highlight along the top edge.
            if fy < top + body * 0.18:
                bg = mix(bg, (255, 255, 255, 255), 0.18 * (1 - (fy - top) / (body * 0.18)))
            dx = fx - pivot_x
            dy = pivot_y - fy
            dist = math.hypot(dx, dy)
            color = bg
            if dy >= -arc_width and abs(dist - radius) <= arc_width / 2 and dy >= 0:
                color = colors["arc"]
            elif dy > arc_width and dist < radius - arc_width / 2:
                color = mix(bg, colors["face"], 0.55)
            proj = dx * direction_x + dy * direction_y
            if 0 <= proj <= radius * 0.92 and dy > -needle_width:
                off = math.hypot(dx - direction_x * proj, dy - direction_y * proj)
                if off <= needle_width / 2:
                    color = colors["needle"]
            tip_x = pivot_x + direction_x * radius * 0.9
            tip_y = pivot_y - direction_y * radius * 0.9
            tip_dist = math.hypot(fx - tip_x, fy - tip_y)
            ring = max(1.2, tip_radius * 0.34)
            if tip_dist <= tip_radius:
                color = colors["needle"] if tip_dist >= tip_radius - ring else colors["tip"]
            if math.hypot(fx - pivot_x, fy - pivot_y) <= max(2.0, body * 0.035):
                color = colors["needle"]
            blended = mix((0, 0, 0, 0), color, cover)
            over(pixels, (y * size + x) * 4, blended)
    return bytes(pixels)


# 5x7 glyphs for the Finder caption.
GLYPHS = {
    " ": ["00000"] * 7,
    "O": ["01110", "10001", "10001", "10001", "10001", "10001", "01110"],
    "n": ["00000", "00000", "01110", "10001", "10001", "10001", "10001"],
    "t": ["00100", "00100", "01110", "00100", "00100", "00100", "00010"],
    "h": ["10000", "10000", "11100", "10010", "10010", "10010", "10010"],
    "e": ["00000", "00000", "01110", "10101", "11111", "10000", "01110"],
    "D": ["11100", "10010", "10001", "10001", "10001", "10010", "11100"],
    "i": ["00100", "00000", "00100", "00100", "00100", "00100", "00100"],
    "a": ["00000", "00000", "01110", "00001", "01111", "10001", "01111"],
    "l": ["00100", "00100", "00100", "00100", "00100", "00100", "00010"],
}


def blit(canvas: bytearray, cw: int, icon: bytes, size: int, ox: int, oy: int) -> None:
    for y in range(size):
        for x in range(size):
            sx = ox + x
            sy = oy + y
            if sx < 0 or sy < 0 or sx >= cw or sy >= len(canvas) // (cw * 4):
                continue
            si = (y * size + x) * 4
            di = (sy * cw + sx) * 4
            over(canvas, di, (icon[si], icon[si + 1], icon[si + 2], icon[si + 3]))


def caption(canvas: bytearray, cw: int, text: str, ox: int, oy: int, scale: int, ink: tuple[int, int, int, int]) -> None:
    cursor = ox
    for ch in text:
        rows = GLYPHS.get(ch, GLYPHS[" "])
        for y, row in enumerate(rows):
            for x, bit in enumerate(row):
                if bit != "1":
                    continue
                for dy in range(scale):
                    for dx in range(scale):
                        px = cursor + x * scale + dx
                        py = oy + y * scale + dy
                        if 0 <= px < cw:
                            over(canvas, (py * cw + px) * 4, ink)
        cursor += 6 * scale


def mock(icon: bytes, icon_size: int, dark: bool, kind: str) -> bytes:
    if kind == "dock":
        width, height = 860, 220
        bar = (44, 44, 48, 230) if dark else (236, 236, 240, 235)
        canvas = bytearray(width * height * 4)
        for y in range(height):
            for x in range(width):
                # rounded dock slab
                if 40 < y < 180 and 30 < x < 830:
                    dx = 0
                    if x < 70:
                        dx = 70 - x
                    elif x > 790:
                        dx = x - 790
                    dy = 0
                    if y < 70:
                        dy = 70 - y
                    elif y > 150:
                        dy = y - 150
                    if dx * dx + dy * dy <= 30 * 30 or (dx == 0 and dy == 0):
                        canvas[(y * width + x) * 4 : (y * width + x) * 4 + 4] = bytes(bar)
        blit(canvas, width, icon, icon_size, 70, 46)
        return bytes(canvas)
    width, height = 640, 96
    bg = (28, 28, 30, 255) if dark else (246, 246, 248, 255)
    ink = (236, 236, 238, 255) if dark else (28, 28, 30, 255)
    canvas = bytearray(width * height * 4)
    for i in range(0, len(canvas), 4):
        canvas[i : i + 4] = bytes(bg)
    blit(canvas, width, icon, icon_size, 24, 32)
    caption(canvas, width, "On the Dial", 24 + icon_size + 16, 40, 3, ink)
    return bytes(canvas)


def main() -> None:
    recommended = "paper"
    for name in STYLES:
        folder = CANDIDATES / name
        for pixels in (1024, 128, 32):
            drawn = draw_icon(pixels, name)
            write_png(folder / f"icon-{pixels}.png", pixels, pixels, drawn)
            print(f"{name} {pixels}")
        icon128 = draw_icon(128, name)
        icon32 = draw_icon(32, name)
        for dark, label in ((False, "light"), (True, "dark")):
            dock = mock(icon128, 128, dark, "dock")
            finder = mock(icon32, 32, dark, "finder")
            write_png(folder / f"dock-{label}.png", 860, 220, dock)
            write_png(folder / f"finder-{label}.png", 640, 96, finder)

    specs = [
        ("icon_16x16.png", 16, "16x16", "1x"),
        ("icon_16x16@2x.png", 32, "16x16", "2x"),
        ("icon_32x32.png", 32, "32x32", "1x"),
        ("icon_32x32@2x.png", 64, "32x32", "2x"),
        ("icon_128x128.png", 128, "128x128", "1x"),
        ("icon_128x128@2x.png", 256, "128x128", "2x"),
        ("icon_256x256.png", 256, "256x256", "1x"),
        ("icon_256x256@2x.png", 512, "256x256", "2x"),
        ("icon_512x512.png", 512, "512x512", "1x"),
        ("icon_512x512@2x.png", 1024, "512x512", "2x"),
    ]
    images = []
    SET.mkdir(parents=True, exist_ok=True)
    for filename, pixels, size, scale in specs:
        write_png(SET / filename, pixels, pixels, draw_icon(pixels, recommended))
        images.append({"size": size, "idiom": "mac", "filename": filename, "scale": scale})
        print(filename)
    contents = {"images": images, "info": {"version": 1, "author": "onthedial"}}
    (SET / "Contents.json").write_text(json.dumps(contents, indent=2) + "\n")


if __name__ == "__main__":
    main()
