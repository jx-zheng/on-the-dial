#!/usr/bin/env python3
"""Write the bundled spectrum packs.

The pairs below are original. Run this script to regenerate the JSON
resources consumed by the app and the unit tests.
"""

from __future__ import annotations

import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "Sources" / "OnTheDialCore" / "Resources"


def parse(block: str) -> list[tuple[str, str]]:
    pairs = []
    for raw in block.splitlines():
        line = raw.strip()
        if not line or line.startswith("#"):
            continue
        if "|" not in line:
            raise SystemExit(f"missing separator: {line}")
        left, right = (part.strip() for part in line.split("|", 1))
        pairs.append((left, right))
    return pairs


def normalize(text: str) -> str:
    return " ".join(text.split()).lower()


def key(left: str, right: str) -> tuple[str, str]:
    a, b = normalize(left), normalize(right)
    return (a, b) if a <= b else (b, a)


def write_pack(name: str, pack: str, pairs: list[tuple[str, str]], prefix: str) -> None:
    seen: set[tuple[str, str]] = set()
    cards = []
    for index, (left, right) in enumerate(pairs, start=1):
        if not left or not right:
            raise SystemExit(f"empty end in {pack}")
        if "\n" in left or "\n" in right:
            raise SystemExit(f"newline in {pack}")
        if max(len(left), len(right)) > 48:
            raise SystemExit(f"too long in {pack}: {left} / {right}")
        if normalize(left) == normalize(right):
            raise SystemExit(f"identical ends in {pack}: {left}")
        if "wavelength" in normalize(left) or "wavelength" in normalize(right):
            raise SystemExit(f"banned word in {pack}: {left} / {right}")
        token = key(left, right)
        if token in seen:
            raise SystemExit(f"duplicate in {pack}: {left} / {right}")
        seen.add(token)
        cards.append({"id": f"{prefix}{index:04d}", "left": left, "right": right})
    path = OUT / name
    path.write_text(
        json.dumps({"pack": pack, "cards": cards}, indent=2, ensure_ascii=False) + "\n",
        encoding="utf-8",
    )
    print(f"{pack}: {len(cards)} -> {path.relative_to(ROOT)}")


def load(path: Path) -> list[tuple[str, str]]:
    return parse(path.read_text(encoding="utf-8"))


def main() -> None:
    family = load(ROOT / "scripts" / "data" / "family_pairs.txt")
    spicy = load(ROOT / "scripts" / "data" / "spicy_pairs.txt")
    if len(family) < 186:
        raise SystemExit(f"family pack is short: {len(family)}")
    if len(spicy) < 122:
        raise SystemExit(f"spicy pack is short: {len(spicy)}")
    overlap = {key(a, b) for a, b in family} & {key(a, b) for a, b in spicy}
    if overlap:
        raise SystemExit(f"packs overlap: {len(overlap)}")
    OUT.mkdir(parents=True, exist_ok=True)
    write_pack("family-cards.json", "family", family, "f")
    write_pack("spicy-cards.json", "spicy", spicy, "s")


if __name__ == "__main__":
    main()
