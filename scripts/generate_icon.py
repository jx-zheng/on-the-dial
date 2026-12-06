#!/usr/bin/env python3
"""Draw the app icon as PNGs and an iconset. Standard library only."""

from __future__ import annotations

import json
import struct
import zlib
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SET = ROOT / "App" / "Assets.xcassets" / "AppIcon.appiconset"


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
    path.write_bytes(png)


def mix(a: tuple[int, int, int, int], b: tuple[int, int, int, int], t: float) -> tuple[int, int, int, int]:
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(4))  # type: ignore[return-value]


def draw(size: int) -> bytes:
    pixels = bytearray(size * size * 4)
    teal = (18, 64, 62, 255)
    deep = (10, 28, 36, 255)
    cream = (245, 236, 214, 255)
    gold = (232, 168, 54, 255)
    needle = (176, 42, 36, 255)
    radius = size * 0.46
    cx = size / 2
    cy = size * 0.78
    corner = size * 0.22

    def inside_squircle(x: float, y: float) -> float:
        # Rounded-rect coverage, roughly a squircle.
        inset = size * 0.04
        left, top = inset, inset
        right, bottom = size - inset, size - inset
        if x < left or y < top or x > right or y > bottom:
            return 0
        dx = 0.0
        if x < left + corner:
            dx = left + corner - x
        elif x > right - corner:
            dx = x - (right - corner)
        dy = 0.0
        if y < top + corner:
            dy = top + corner - y
        elif y > bottom - corner:
            dy = y - (bottom - corner)
        if dx == 0 and dy == 0:
            return 1
        dist = (dx * dx + dy * dy) ** 0.5
        if dist >= corner:
            return 0
        return max(0.0, min(1.0, corner - dist))

    for y in range(size):
        for x in range(size):
            cover = inside_squircle(x + 0.5, y + 0.5)
            if cover <= 0:
                continue
            t = (x + y) / (2 * size)
            bg = mix(deep, teal, t)
            dx = (x + 0.5) - cx
            dy = cy - (y + 0.5)
            dist = (dx * dx + dy * dy) ** 0.5
            color = bg
            if dy >= -1 and abs(dist - radius) < size * 0.035 and dy >= 0:
                color = gold
            elif dy >= 0 and dist < radius - size * 0.02:
                color = mix(cream, (255, 248, 230, 255), 0.35)
            # Needle from pivot toward the upper right, about 20 degrees off vertical.
            angle_x = dx
            angle_y = dy
            # Line from pivot along direction (-0.28, 0.96) in math space (left of straight up? right).
            direction_x = 0.34
            direction_y = 0.94
            # Distance from point to the needle segment.
            proj = angle_x * direction_x + angle_y * direction_y
            if 0 <= proj <= radius * 0.82 and dy > 0:
                closest_x = direction_x * proj
                closest_y = direction_y * proj
                off = ((angle_x - closest_x) ** 2 + (angle_y - closest_y) ** 2) ** 0.5
                if off < max(1.4, size * 0.018):
                    color = needle
            if dx * dx + (dy) * (dy) < (size * 0.035) ** 2 and dy > -size * 0.02:
                color = needle
            blended = mix((0, 0, 0, 0), color, cover)
            offset = (y * size + x) * 4
            pixels[offset : offset + 4] = bytes(blended)
    return bytes(pixels)


def main() -> None:
    SET.mkdir(parents=True, exist_ok=True)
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
    for filename, pixels, size, scale in specs:
        write_png(SET / filename, pixels, pixels, draw(pixels))
        images.append({"size": size, "idiom": "mac", "filename": filename, "scale": scale})
        print(filename)
    contents = {"images": images, "info": {"version": 1, "author": "onthedial"}}
    (SET / "Contents.json").write_text(json.dumps(contents, indent=2) + "\n")
    (ROOT / "App" / "Assets.xcassets" / "Contents.json").write_text(
        json.dumps({"info": {"version": 1, "author": "onthedial"}}, indent=2) + "\n"
    )


if __name__ == "__main__":
    main()
