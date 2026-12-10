"""Generates public/music.wav: a 29 s synthwave track at 120 bpm (one bar = 2 s = 60 frames),
built to the promo's scene grid. Original audio, no samples. Needs numpy.

Bars 1-2: pad + arpeggio with a riser.  Bars 3-14: full beat (kick, clap, hats, bass, arp, pad).
A crash on each scene change (bar 1, 3, 5... see HITS) and a final hit at the end card.
"""
import pathlib
import wave

import numpy as np

SR = 44100
BPM = 120
BEAT = 60 / BPM
BAR = 4 * BEAT
SECONDS = 29.0
N = int(SECONDS * SR)
OUT = pathlib.Path(__file__).resolve().parent.parent / "public" / "music.wav"
# Scene starts in seconds (promo/src/Promo.tsx).
HITS = [4.0, 12.0, 15.0, 25.0]

rng = np.random.default_rng(7)
t = np.arange(N) / SR
L = np.zeros(N)
R = np.zeros(N)


def midi(m: float) -> float:
    return 440.0 * 2 ** ((m - 69) / 12)


def add(sig: np.ndarray, start: float, pan: float = 0.0, gain: float = 1.0) -> None:
    s = int(start * SR)
    if s >= N:
        return
    e = min(N, s + len(sig))
    sig = sig[: e - s] * gain
    L[s:e] += sig * (1 - max(0, pan))
    R[s:e] += sig * (1 + min(0, pan))


def env(n: int, a: float, d: float) -> np.ndarray:
    x = np.arange(n) / SR
    return np.minimum(1, x / max(a, 1e-4)) * np.exp(-x / d)


def saw(f: float, dur: float, detune: float = 0.0) -> np.ndarray:
    x = np.arange(int(dur * SR)) / SR
    out = np.zeros_like(x)
    for dd in (-detune, 0, detune):
        ph = (x * f * (1 + dd)) % 1.0
        out += 2 * ph - 1
    return out / 3


def lowpass(x: np.ndarray, cutoff: float) -> np.ndarray:
    a = np.exp(-2 * np.pi * cutoff / SR)
    y = np.zeros_like(x)
    acc = 0.0
    for i in range(len(x)):
        acc = (1 - a) * x[i] + a * acc
        y[i] = acc
    return y


# Am - F - C - G
CHORDS = [[57, 60, 64], [53, 57, 60], [48, 52, 55], [55, 59, 62]]
BASS = [45, 41, 36, 43]

bars = int(SECONDS / BAR) + 1
for b in range(bars):
    start = b * BAR
    ch = CHORDS[b % 4]
    full = b >= 2 and start < 26
    # Pad: detuned saws, low-passed, slow attack.
    pad = sum(saw(midi(m), BAR, 0.004) for m in ch) / 3
    pad = lowpass(pad, 1400 if full else 900) * env(len(pad), 0.4, 6.0)
    add(pad, start, gain=0.16)
    # Arp: sixteenths over the chord, up an octave.
    notes = [ch[0] + 12, ch[1] + 12, ch[2] + 12, ch[1] + 24]
    for i in range(16):
        f = midi(notes[i % 4])
        x = np.arange(int(BEAT / 4 * 0.9 * SR)) / SR
        sq = np.sign(np.sin(2 * np.pi * f * x)) * 0.6 + np.sin(2 * np.pi * f * 2 * x) * 0.4
        add(sq * env(len(x), 0.003, 0.09), start + i * BEAT / 4, pan=0.4 if i % 2 else -0.4, gain=0.06 if full else 0.045)
    if not full:
        continue
    # Bass: eighth-note pulse.
    for i in range(8):
        x = np.arange(int(BEAT / 2 * 0.85 * SR)) / SR
        f = midi(BASS[b % 4])
        bs = np.tanh(2.5 * (np.sin(2 * np.pi * f * x) + 0.3 * np.sin(2 * np.pi * 2 * f * x)))
        add(bs * env(len(x), 0.004, 0.18), start + i * BEAT / 2, gain=0.2)
    for i in range(4):
        # Kick.
        x = np.arange(int(0.35 * SR)) / SR
        k = np.sin(2 * np.pi * (48 * x + 140 * (1 - np.exp(-x * 28)) / 28)) * np.exp(-x * 9)
        add(k, start + i * BEAT, gain=0.85)
        # Clap on 2 and 4.
        if i % 2 == 1:
            x = np.arange(int(0.2 * SR)) / SR
            c = rng.standard_normal(len(x)) * np.exp(-x * 25)
            add(lowpass(c, 3000) - lowpass(c, 700), start + i * BEAT, gain=0.5)
        # Hats on off-beats.
        x = np.arange(int(0.05 * SR)) / SR
        h = rng.standard_normal(len(x)) * np.exp(-x * 90)
        add(h - lowpass(h, 6000), start + (i + 0.5) * BEAT, pan=0.3, gain=0.18)

# Riser into the drop (bars 1-2) and before the end card.
for rs, dur in ((0.0, 4.0), (23.0, 2.0)):
    x = np.arange(int(dur * SR)) / SR
    noise = rng.standard_normal(len(x))
    sweep = lowpass(noise, 2000) * (x / dur) ** 2
    add(sweep, rs, gain=0.22)

# Crash/impact on scene changes.
for h in HITS:
    x = np.arange(int(1.6 * SR)) / SR
    crash = (rng.standard_normal(len(x)) - lowpass(rng.standard_normal(len(x)), 4000)) * np.exp(-x * 2.6)
    boom = np.sin(2 * np.pi * (40 * x + 80 * (1 - np.exp(-x * 12)) / 12)) * np.exp(-x * 3)
    add(crash * 0.35 + boom * 0.7, h, gain=0.6)

mix = np.stack([L, R], axis=1)
fade = np.minimum(1, np.minimum(t / 0.3, (SECONDS - t) / 2.5))[:, None]
mix = np.tanh(mix * 1.1) * fade
mix /= np.max(np.abs(mix)) * 1.12
data = (mix * 32767).astype(np.int16)
with wave.open(str(OUT), "wb") as w:
    w.setnchannels(2)
    w.setsampwidth(2)
    w.setframerate(SR)
    w.writeframes(data.tobytes())
print(f"wrote {OUT}")
