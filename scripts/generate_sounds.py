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


def glide(
    f0: float,
    f1: float,
    seconds: float,
    volume: float = 0.25,
    attack: float = 0.015,
    release: float = 0.08,
) -> list[float]:
    n = int(RATE * seconds)
    curve = env(n, attack, release)
    phase = 0.0
    samples = []
    for i in range(n):
        t = i / max(1, n - 1)
        freq = f0 + (f1 - f0) * t
        phase += 2 * math.pi * freq / RATE
        samples.append(math.sin(phase) * volume * curve[i])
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


GAIN = 2.5  # ~+8.0 dB vs baseline (+2.85 dB vs 1.8), preserving relative balance


def main() -> None:
    tick = tone(880, 0.045, volume=0.07 * GAIN, attack=0.004, release=0.036)
    whoosh = mix(
        tone(196, 0.22, volume=0.04 * GAIN, attack=0.04, release=0.12),
        tone(247, 0.22, volume=0.02 * GAIN, attack=0.05, release=0.12),
    )
    chime = mix(
        tone(349.23, 0.24, volume=0.04 * GAIN, attack=0.03, release=0.14),
        tone(440, 0.24, volume=0.028 * GAIN, attack=0.04, release=0.14),
    )
    miss = concat(
        mix(
            glide(311.13, 277.18, 0.14, volume=0.052 * GAIN, attack=0.015, release=0.05),
            glide(622.25, 554.37, 0.14, volume=0.012 * GAIN, attack=0.015, release=0.05),
        ),
        mix(
            glide(261.63, 174.61, 0.28, volume=0.056 * GAIN, attack=0.015, release=0.16),
            glide(523.25, 349.23, 0.28, volume=0.012 * GAIN, attack=0.015, release=0.16),
        ),
    )
    score = concat(
        tone(262, 0.11, volume=0.05 * GAIN, attack=0.02, release=0.06),
        tone(330, 0.12, volume=0.055 * GAIN, attack=0.02, release=0.07),
    )
    score3 = concat(
        mix(
            tone(329.63, 0.085, volume=0.046 * GAIN, attack=0.015, release=0.04),
            tone(659.25, 0.085, volume=0.014 * GAIN, attack=0.015, release=0.04),
        ),
        mix(
            tone(392.00, 0.085, volume=0.048 * GAIN, attack=0.015, release=0.04),
            tone(783.99, 0.085, volume=0.015 * GAIN, attack=0.015, release=0.04),
        ),
        mix(
            tone(523.25, 0.14, volume=0.054 * GAIN, attack=0.015, release=0.08),
            tone(1046.50, 0.14, volume=0.018 * GAIN, attack=0.015, release=0.08),
        ),
    )
    bull = concat(
        tone(392.00, 0.07, volume=0.048 * GAIN, attack=0.012, release=0.03),
        tone(523.25, 0.07, volume=0.052 * GAIN, attack=0.012, release=0.03),
        tone(659.25, 0.07, volume=0.055 * GAIN, attack=0.012, release=0.03),
        mix(
            tone(783.99, 0.18, volume=0.048 * GAIN, attack=0.012, release=0.11),
            tone(523.25, 0.18, volume=0.026 * GAIN, attack=0.012, release=0.11),
            tone(1046.50, 0.18, volume=0.020 * GAIN, attack=0.012, release=0.11),
        ),
    )
    win = concat(
        mix(
            tone(523.25, 0.10, volume=0.040 * GAIN, attack=0.012, release=0.04),
            tone(392.00, 0.10, volume=0.024 * GAIN, attack=0.012, release=0.04),
        ),
        mix(
            tone(659.25, 0.10, volume=0.042 * GAIN, attack=0.012, release=0.04),
            tone(523.25, 0.10, volume=0.024 * GAIN, attack=0.012, release=0.04),
        ),
        mix(
            tone(783.99, 0.28, volume=0.038 * GAIN, attack=0.015, release=0.18),
            tone(523.25, 0.28, volume=0.024 * GAIN, attack=0.015, release=0.18),
            tone(1046.50, 0.28, volume=0.020 * GAIN, attack=0.015, release=0.18),
        ),
    )
    whistle = glide(420.0, 980.0, 0.13, volume=0.032 * GAIN, attack=0.015, release=0.04)
    pop = mix(
        glide(170.0, 62.0, 0.16, volume=0.052 * GAIN, attack=0.004, release=0.12),
        noise(0.24, volume=0.060 * GAIN, seed=42),
        concat(silence(0.03), tone(1318.5, 0.12, volume=0.018 * GAIN, attack=0.01, release=0.08)),
        concat(silence(0.07), tone(1568.0, 0.14, volume=0.015 * GAIN, attack=0.01, release=0.10)),
    )
    firework = concat(whistle, pop)
    write("tick", tick)
    write("whoosh", whoosh)
    write("chime", chime)
    write("miss", miss)
    write("score", score)
    write("score3", score3)
    write("bullseye", bull)
    write("win", win)
    write("firework", firework)


if __name__ == "__main__":
    main()
