#!/usr/bin/env python3
"""Makes the game's sound effects and loops from maths, so we own every sound.

Run from the project folder:  python3 tools/make_sounds.py
It writes WAV files into sounds/. Only the Python standard library is used.

A sound file is a long list of numbers ("samples"), each one the speaker's position at one
instant. We use 22050 samples per second, mono, 16-bit. Each function below returns a list of
floats between -1 and 1; save() scales them to 16-bit integers and writes the file.
"""

import math
import os
import random
import struct
import wave

RATE = 22050  # samples per second
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "sounds")

random.seed(7)  # the same "random" noise every run, so files only change when the code does


def sine(freq, t):
    """The plain tone at freq hertz, at time t seconds."""
    return math.sin(2 * math.pi * freq * t)


def noise_lowpassed(n, smooth):
    """n samples of random noise, softened. smooth near 1 keeps only the low rumble."""
    out, last = [], 0.0
    for _ in range(n):
        last = smooth * last + (1 - smooth) * random.uniform(-1, 1)
        out.append(last)
    peak = max(abs(x) for x in out) or 1.0
    return [x / peak for x in out]


def loop_fade(samples, seconds=0.05):
    """Crossfades the end into the start, so a looping sound has no click at the seam."""
    n = int(seconds * RATE)
    head, body = samples[:n], samples[n:]
    for i in range(n):
        k = i / n
        body[-n + i] = body[-n + i] * (1 - k) + head[i] * k
    return body


def hum(seconds=4.0):
    """The interrogation room: a mains hum from the lamp, with a little air noise."""
    n = int(seconds * RATE)
    air = noise_lowpassed(n, 0.995)
    out = []
    for i in range(n):
        t = i / RATE
        # 50 Hz mains and its overtones (loop_fade below hides the seam when it loops).
        tone = 0.5 * sine(50, t) + 0.25 * sine(100, t) + 0.12 * sine(150, t) + 0.05 * sine(250, t)
        out.append(0.22 * tone + 0.10 * air[i])
    return loop_fade(out)


def drone(seconds=8.0):
    """The city and the opening: two low notes slightly out of tune, slowly beating."""
    n = int(seconds * RATE)
    rumble = noise_lowpassed(n, 0.998)
    out = []
    for i in range(n):
        t = i / RATE
        swell = 0.75 + 0.25 * sine(1 / seconds, t)  # one slow rise and fall per loop
        tone = sine(55, t) + 0.8 * sine(55.5, t) + 0.35 * sine(82.5, t)
        out.append(swell * (0.16 * tone + 0.08 * rumble[i]))
    return loop_fade(out)


def heartbeat(seconds=1.2):
    """One heartbeat ("lub-dub") per loop: 50 beats a minute, slow and heavy."""
    n = int(seconds * RATE)
    out = [0.0] * n
    for start, strength in ((0.0, 1.0), (0.28, 0.7)):
        first = int(start * RATE)
        for i in range(int(0.18 * RATE)):
            t = i / RATE
            thump = sine(48 - 60 * t, t) * math.exp(-t * 22)  # a falling low note that dies away
            out[first + i] += 0.75 * strength * thump
    return out


def scare(seconds=1.1):
    """The jump scare: a sudden loud hit of noise and clashing high notes, then a fast fade."""
    n = int(seconds * RATE)
    hiss = noise_lowpassed(n, 0.3)
    out = []
    for i in range(n):
        t = i / RATE
        fade = math.exp(-t * 4.5)
        clash = sine(740, t) + sine(784, t) + sine(1046, t) + 0.6 * sine(92 - 40 * t, t)
        out.append(fade * (0.28 * clash + 0.45 * hiss[i]))
    return out


def tick(seconds=0.03):
    """The soft tick when a new line of text appears."""
    n = int(seconds * RATE)
    return [0.25 * sine(1800, i / RATE) * math.exp(-i / RATE * 180) for i in range(n)]


def click(seconds=0.06):
    """The click when the player picks an answer: lower and firmer than the tick."""
    n = int(seconds * RATE)
    return [0.45 * sine(420 - 2000 * (i / RATE), i / RATE) * math.exp(-i / RATE * 70) for i in range(n)]


def music_box():
    """The good ending: a slow, simple tune, like a child's music box."""
    # (note in hertz, length in beats). A minor key that ends on a hopeful major chord note.
    a4, c5, e5, d5, b4, g4, cs5 = 440.0, 523.25, 659.25, 587.33, 493.88, 392.0, 554.37
    tune = [(a4, 1), (c5, 1), (e5, 2), (d5, 1), (c5, 1), (b4, 2),
            (g4, 1), (b4, 1), (d5, 2), (c5, 1), (b4, 1), (a4, 2),
            (a4, 1), (c5, 1), (e5, 2), (d5, 1), (e5, 1), (cs5, 4)]
    beat = 0.42
    total = sum(length for _, length in tune) * beat + 2.0
    out = [0.0] * int(total * RATE)
    start = 0.0
    for freq, length in tune:
        first = int(start * RATE)
        for i in range(int(2.0 * RATE)):  # each note rings for 2 s, overlapping the next
            if first + i >= len(out):
                break
            t = i / RATE
            # A bright pluck: the note plus a quiet octave above, dying away.
            out[first + i] += 0.3 * (sine(freq, t) + 0.3 * sine(2 * freq, t)) * math.exp(-t * 2.2)
        start += length * beat
    return out


def save(name, samples):
    """Writes samples (floats from -1 to 1) as sounds/<name>.wav."""
    os.makedirs(OUT, exist_ok=True)
    path = os.path.join(OUT, name + ".wav")
    with wave.open(path, "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)  # 2 bytes = 16 bits per sample
        f.setframerate(RATE)
        clipped = (max(-1.0, min(1.0, s)) for s in samples)
        f.writeframes(b"".join(struct.pack("<h", int(s * 32767)) for s in clipped))
    print(f"{path}  {len(samples) / RATE:.2f} s")


if __name__ == "__main__":
    save("hum", hum())
    save("drone", drone())
    save("heartbeat", heartbeat())
    save("scare", scare())
    save("tick", tick())
    save("click", click())
    save("music_box", music_box())
