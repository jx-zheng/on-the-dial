#!/usr/bin/env python3
"""Turn CI window captures into one README crop: same padding, shadow, and width.

Reads artifacts/screenshots/{light,dark}-*.png and writes docs/screenshots/.
"""

from __future__ import annotations

import struct
import sys
import zlib
from pathlib import Path


def read_png(path: Path) -> tuple[int, int, bytearray]:
    data = path.read_bytes()
    if data[:8] != b"\x89PNG\r\n\x1a\n":
        raise SystemExit(f"{path} is not a png")
    pos = 8
    width = height = 0
    color = 0
    depth = 0
    interlace = 0
    idat = bytearray()
    while pos < len(data):
        length = struct.unpack(">I", data[pos : pos + 4])[0]
        tag = data[pos + 4 : pos + 8]
        chunk = data[pos + 8 : pos + 8 + length]
        pos += 12 + length
        if tag == b"IHDR":
            width, height, depth, color, _, _, interlace = struct.unpack(">IIBBBBB", chunk)
        elif tag == b"IDAT":
            idat.extend(chunk)
        elif tag == b"IEND":
            break
    if depth != 8 or interlace != 0 or color not in (2, 6):
        raise SystemExit(f"{path} is {width}x{height} depth {depth} color {color}")
    channels = 3 if color == 2 else 4
    raw = zlib.decompress(bytes(idat))
    stride = width * channels
    rows = bytearray(height * width * 4)
    i = 0
    prev = bytearray(stride)
    for y in range(height):
        filter_type = raw[i]
        i += 1
        row = bytearray(raw[i : i + stride])
        i += stride
        if filter_type == 1:
            for x in range(channels, stride):
                row[x] = (row[x] + row[x - channels]) & 255
        elif filter_type == 2:
            for x in range(stride):
                row[x] = (row[x] + prev[x]) & 255
        elif filter_type == 3:
            for x in range(stride):
                left = row[x - channels] if x >= channels else 0
                row[x] = (row[x] + ((left + prev[x]) // 2)) & 255
        elif filter_type == 4:
            for x in range(stride):
                left = row[x - channels] if x >= channels else 0
                up = prev[x]
                ul = prev[x - channels] if x >= channels else 0
                row[x] = (row[x] + paeth(left, up, ul)) & 255
        elif filter_type != 0:
            raise SystemExit(f"filter {filter_type} in {path}")
        prev = row
        for x in range(width):
            src = x * channels
            dst = (y * width + x) * 4
            rows[dst] = row[src]
            rows[dst + 1] = row[src + 1]
            rows[dst + 2] = row[src + 2]
            rows[dst + 3] = 255 if channels == 3 else row[src + 3]
    return width, height, rows


def paeth(a: int, b: int, c: int) -> int:
    p = a + b - c
    pa, pb, pc = abs(p - a), abs(p - b), abs(p - c)
    if pa <= pb and pa <= pc:
        return a
    if pb <= pc:
        return b
    return c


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


def scale_to(pixels: bytearray, width: int, height: int, target: int) -> tuple[int, int, bytearray]:
    if width == target:
        return width, height, pixels
    new_h = max(1, round(height * target / width))
    out = bytearray(target * new_h * 4)
    for y in range(new_h):
        sy = min(height - 1, int(y * height / new_h))
        for x in range(target):
            sx = min(width - 1, int(x * width / target))
            src = (sy * width + sx) * 4
            dst = (y * target + x) * 4
            out[dst : dst + 4] = pixels[src : src + 4]
    return target, new_h, out


def frame(pixels: bytearray, width: int, height: int, pad: int = 72) -> tuple[int, int, bytes]:
    """Neutral ground that reads in light mode, with one soft window shadow."""
    out_w = width + pad * 2
    out_h = height + pad * 2
    canvas = bytearray(out_w * out_h * 4)
    # Warm grey, dark enough that a white window still has an edge.
    bg = (214, 211, 206, 255)
    for i in range(0, len(canvas), 4):
        canvas[i : i + 4] = bytes(bg)
    shadow = bytearray(out_w * out_h)
    ox, oy = 0, 14
    for y in range(height):
        row = (y + pad + oy) * out_w
        for x in range(width):
            sx = x + pad + ox
            sy = y + pad + oy
            if 0 <= sx < out_w and 0 <= sy < out_h:
                shadow[row + sx] = 180
    blur(shadow, out_w, out_h, radius=18)
    for y in range(out_h):
        for x in range(out_w):
            alpha = shadow[y * out_w + x] / 255
            if alpha <= 0:
                continue
            i = (y * out_w + x) * 4
            for c in range(3):
                canvas[i + c] = int(canvas[i + c] * (1 - alpha * 0.45))
    for y in range(height):
        for x in range(width):
            src = (y * width + x) * 4
            dst = ((y + pad) * out_w + (x + pad)) * 4
            canvas[dst : dst + 4] = pixels[src : src + 4]
    return out_w, out_h, bytes(canvas)


def blur(alpha: bytearray, width: int, height: int, radius: int) -> None:
    if radius <= 0:
        return
    tmp = bytearray(width * height)
    span = radius * 2 + 1
    for y in range(height):
        run = 0
        for x in range(-radius, width):
            add = x + radius
            sub = x - radius - 1
            if add < width:
                run += alpha[y * width + add]
            if sub >= 0:
                run -= alpha[y * width + sub]
            if x >= 0:
                tmp[y * width + x] = run // span
    for x in range(width):
        run = 0
        for y in range(-radius, height):
            add = y + radius
            sub = y - radius - 1
            if add < height:
                run += tmp[add * width + x]
            if sub >= 0:
                run -= tmp[sub * width + x]
            if y >= 0:
                alpha[y * width + x] = run // span


SHOTS = {
    "hero": ("light", "team-guessing"),
    "clue-light": ("light", "psychic-reveal"),
    "clue-dark": ("dark", "psychic-reveal"),
    "guess-light": ("light", "team-guessing"),
    "guess-dark": ("dark", "team-guessing"),
    "call-light": ("light", "opponent-call"),
    "call-dark": ("dark", "opponent-call"),
    "reveal-light": ("light", "reveal-score"),
    "reveal-dark": ("dark", "reveal-score"),
    "edge-light": ("light", "edge-reveal"),
    "edge-dark": ("dark", "edge-reveal"),
}


def main() -> None:
    source = Path(sys.argv[1] if len(sys.argv) > 1 else "artifacts/screenshots")
    dest = Path(sys.argv[2] if len(sys.argv) > 2 else "docs/screenshots")
    loaded = {}
    widths = []
    for _name, (appearance, shot) in SHOTS.items():
        path = source / f"{appearance}-{shot}.png"
        if not path.is_file():
            if shot == "edge-reveal":
                continue
            raise SystemExit(f"missing {path}")
        width, height, pixels = read_png(path)
        loaded[(appearance, shot)] = (width, height, pixels)
        widths.append(width)
    target = max(widths)
    for name, key in SHOTS.items():
        if key not in loaded:
            continue
        width, height, pixels = loaded[key]
        width, height, pixels = scale_to(pixels, width, height, target)
        out_w, out_h, framed = frame(pixels, width, height)
        write_png(dest / f"{name}.png", out_w, out_h, framed)
        print(f"{name}.png {out_w}x{out_h}")


if __name__ == "__main__":
    main()
