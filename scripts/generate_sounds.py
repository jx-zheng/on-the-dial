#!/usr/bin/env python3
"""Synthesize the short game sounds. No external samples."""

from __future__ import annotations

import math
import random
import struct
import wave
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "App" / "Resources" / "Sounds"
RATE = 44100


def env(n: int, attack: float, release: float) -> list[float]:
    a = max(1, int(attack * RATE))
    r = max(1, int(release * RATE))
    values = []
    for i in range(n):
        if i < a:
            amp = i / a
        elif i > n - r:
            amp = max(0.0, (n - i) / r)
        else:
            amp = 1.0
        values.append(amp)
    return values


def tone(freq: float, seconds: float, volume: float = 0.35, attack: float = 0.01, release: float = 0.08) -> list[float]:
    n = int(RATE * seconds)
    curve = env(n, attack, release)
    return [math.sin(2 * math.pi * freq * i / RATE) * volume * curve[i] for i in range(n)]


def mix(*tracks: list[float]) -> list[float]:
    length = max(len(track) for track in tracks)
    out = [0.0] * length
    for track in tracks:
        for i, sample in enumerate(track):
            out[i] += sample
    peak = max(1e-6, max(abs(s) for s in out))
    if peak > 0.95:
        scale = 0.95 / peak
        out = [s * scale for s in out]
    return out


def silence(seconds: float) -> list[float]:
    return [0.0] * int(RATE * seconds)


def concat(*tracks: list[float]) -> list[float]:
    out: list[float] = []
    for track in tracks:
        out.extend(track)
    return out


def noise(seconds: float, volume: float, seed: int) -> list[float]:
    rng = random.Random(seed)
    n = int(RATE * seconds)
    curve = env(n, 0.02, seconds * 0.45)
    low = 0.0
    samples = []
    for i in range(n):
        white = rng.uniform(-1, 1)
        low = low * 0.86 + white * 0.14
        samples.append(low * volume * curve[i])
    return samples


def write(name: str, samples: list[float]) -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    path = OUT / f"{name}.wav"
    with wave.open(str(path), "w") as handle:
        handle.setnchannels(1)
        handle.setsampwidth(2)
        handle.setframerate(RATE)
        frames = b"".join(
            struct.pack("<h", max(-32767, min(32767, int(sample * 32767))))
            for sample in samples
        )
        handle.writeframes(frames)
    print(f"{name}: {len(samples) / RATE:.2f}s")


def main() -> None:
    tick = tone(1680, 0.035, volume=0.22, attack=0.001, release=0.028)
    whoosh = noise(0.42, 0.55, seed=7)
    chime = mix(
        tone(523.25, 0.55, 0.22, 0.01, 0.28),
        tone(659.25, 0.55, 0.16, 0.015, 0.3),
        tone(783.99, 0.5, 0.1, 0.02, 0.26),
    )
    score = concat(
        tone(523.25, 0.12, 0.28, 0.005, 0.04),
        tone(659.25, 0.16, 0.28, 0.005, 0.08),
    )
    bull = concat(
        tone(523.25, 0.1, 0.26, 0.004, 0.03),
        tone(659.25, 0.1, 0.26, 0.004, 0.03),
        tone(783.99, 0.1, 0.26, 0.004, 0.03),
        tone(1046.5, 0.28, 0.3, 0.004, 0.16),
    )
    win = concat(
        tone(523.25, 0.16, 0.26, 0.005, 0.04),
        tone(659.25, 0.16, 0.26, 0.005, 0.04),
        tone(783.99, 0.16, 0.26, 0.005, 0.04),
        tone(1046.5, 0.34, 0.3, 0.005, 0.18),
        silence(0.05),
        mix(tone(783.99, 0.4, 0.18, 0.01, 0.2), tone(1046.5, 0.45, 0.16, 0.01, 0.24)),
    )
    write("tick", tick)
    write("whoosh", whoosh)
    write("chime", chime)
    write("score", score)
    write("bullseye", bull)
    write("win", win)


if __name__ == "__main__":
    main()
