#!/usr/bin/env python3
"""Makes the sounds of the dice from scratch: the roll, a natural twenty and a natural one.

Usage: python3 tools/make_sounds.py      Output: assets/sounds/*.wav
"""
import math, random, struct, wave
from pathlib import Path

OUT = Path(__file__).resolve().parent.parent / "assets/sounds"
RATE = 32000


def save(name, samples, volume):
    top = max(abs(s) for s in samples) or 1
    with wave.open(str(OUT / f"{name}.wav"), "wb") as out:
        out.setnchannels(1)
        out.setsampwidth(2)
        out.setframerate(RATE)
        out.writeframes(b"".join(struct.pack("<h", int(s / top * volume * 32000)) for s in samples))


def add(samples, start, length, wave_at):
    first = int(start * RATE)
    for index in range(int(length * RATE)):
        if first + index < len(samples):
            samples[first + index] += wave_at(index / RATE)


def knock(samples, start, strength, pitch, rng):
    """One bounce on wood: a short click and the body of the table answering."""
    tones = [(pitch * k, rng.uniform(.5, 1) / k) for k in (1, 1.7, 2.9)]
    add(samples, start, .11, lambda t: strength * math.exp(-t * 62) * (sum(a * math.sin(6.283 * f * t) for f, a in tones) + rng.uniform(-1, 1) * math.exp(-t * 260) * 1.6))


def roll():
    rng, samples = random.Random(20), [0.0] * int(RATE * 2.15)
    # The bounces come closer together and weaker as the dice stop, and one last tap decides it.
    when, step = .05, .30
    while when < 1.75:
        far = when / 1.8
        knock(samples, when, (1 - far) ** 1.1 + .12, rng.uniform(330, 520), rng)
        knock(samples, when + rng.uniform(.02, .05), ((1 - far) ** 1.1 + .1) * .5, rng.uniform(560, 800), rng)
        when += step
        step = max(.075, step * .84)
    knock(samples, 1.9, .3, 300, rng)
    return samples


def twenty():
    samples = [0.0] * int(RATE * 1.7)
    for index, pitch in enumerate((523.25, 659.25, 783.99, 1046.5, 1318.5)):
        length = 1.5 if index > 2 else .7
        add(samples, index * .085, length, lambda t, f=pitch: math.exp(-t * 3.2) * min(1, t * 200) * (math.sin(6.283 * f * t) + .35 * math.sin(12.566 * f * t) * math.exp(-t * 5) + .15 * math.sin(18.9 * f * t) * math.exp(-t * 9)))
    return samples


def one():
    rng, samples = random.Random(1), [0.0] * int(RATE * 1.1)
    add(samples, 0, .5, lambda t: math.exp(-t * 9) * math.sin(6.283 * (78 * t - 26 * t * t)) * 1.3 + rng.uniform(-1, 1) * math.exp(-t * 45) * .4)
    for index, pitch in enumerate((196.0, 185.0, 146.8)):
        add(samples, .12 + index * .16, .7, lambda t, f=pitch: .42 * math.exp(-t * 5) * min(1, t * 120) * (math.sin(6.283 * f * t) + .4 * math.sin(12.566 * f * t)))
    return samples


if __name__ == "__main__":
    save("dados", roll(), .75)
    save("veinte", twenty(), .55)
    save("uno", one(), .7)
