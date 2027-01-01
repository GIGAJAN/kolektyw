#!/usr/bin/env python3
"""Footsteps on gravel, metal and dirt (#1242), as godot/places/common/sounds/step<Kind>0-2.wav.

Ported from the archive's recipes (src/raid/sounds/raidSounds.js footstep / footstepOn), in the format of stepConcrete
(22050 Hz, 16 bit mono) and levelled to its peak. Seeded: running it again gives the same files.
Run: python godot/tools/make_step_sounds.py, then godot --headless --path godot --import
"""
import math
import pathlib
import random
import struct
import wave

SR = 22050
TAU = math.tau
OUT = pathlib.Path(__file__).resolve().parent.parent / "places" / "common" / "sounds"


def lowpass(hz):
    a = 1 - math.exp(-TAU * hz / SR)
    y = 0.0

    def step(x):
        nonlocal y
        y += a * (x - y)
        return y
    return step


def highpass(hz):
    lp = lowpass(hz)
    return lambda x: x - lp(x)


def env(t, attack, decay):  # the same shape as env() in src/audio/audio.js
    return t / attack if t < attack else math.exp(-(t - attack) / decay)


def gravel(r):
    """Crunchy small stones under the boot, some still shifting after the heel is down."""
    dust, grit, dull = lowpass(3200), highpass(1200), lowpass(3600)
    stones = [(r.uniform(0, 0.14), r.uniform(0.4, 1)) for _ in range(12)]
    stones += [(r.uniform(0.14, 0.27), r.uniform(0.15, 0.45)) for _ in range(7)]

    def at(t):
        noise = r.uniform(-1, 1)
        s = dust(noise) * env(t, 0.002, 0.04) * 0.5 + math.sin(TAU * 85 * t) * env(t, 0.002, 0.04) * 0.3
        g = dull(grit(noise))  # stones, not a hiss
        for when, amp in stones:
            d = t - when
            if 0 < d < 0.06:
                s += g * math.exp(-d / 0.01) * amp * 0.8
        return s
    return 0.4, at


def metal(r):
    """A boot on a grated walkway: a hard knock, then a short rough ring (loose bars, not a bell)."""
    dust, edge = lowpass(3000), highpass(1500)
    partials = [r.uniform(280, 360), r.uniform(690, 820), r.uniform(1350, 1600), r.uniform(2100, 2500)]
    rattle = r.uniform(0.022, 0.032)  # the loose grate lands once more

    def ring(t):
        return sum(math.sin(TAU * f * t) * math.exp(-t / (0.14 / (1 + i * 0.3))) for i, f in enumerate(partials)) / len(partials)

    def at(t):
        noise = r.uniform(-1, 1)
        s = dust(noise) * env(t, 0.002, 0.02) * 0.35 + math.sin(TAU * 80 * t) * env(t, 0.002, 0.04) * 0.35
        s += ring(t) * 1.3 + edge(noise) * math.exp(-t / 0.004) * 0.6
        if t > rattle:
            s += ring(t - rattle) * 0.5
        return s
    return 0.36, at


def dirt(r):
    """A soft dull pat on packed earth: almost no high end."""
    soft, body = lowpass(r.uniform(420, 520)), lowpass(900)

    def at(t):
        noise = r.uniform(-1, 1)
        return body(soft(noise)) * env(t, 0.008, 0.045) * 1.6 + math.sin(TAU * 70 * t) * env(t, 0.006, 0.05) * 0.5
    return 0.28, at


def main():
    for kind, recipe in (("Gravel", gravel), ("Metal", metal), ("Dirt", dirt)):
        for i in range(3):
            seconds, at = recipe(random.Random("%s%d" % (kind, i)))
            n = int(seconds * SR)
            data = [at(k / SR) for k in range(n)]
            fade = int(0.01 * SR)
            for k in range(fade):  # no click where the file ends
                data[n - 1 - k] *= k / fade
            gain = 0.97 / max(abs(v) for v in data)  # stepConcrete peaks at full scale
            with wave.open(str(OUT / ("step%s%d.wav" % (kind, i))), "wb") as w:
                w.setnchannels(1)
                w.setsampwidth(2)
                w.setframerate(SR)
                w.writeframes(b"".join(struct.pack("<h", round(v * gain * 32767)) for v in data))


if __name__ == "__main__":
    main()
