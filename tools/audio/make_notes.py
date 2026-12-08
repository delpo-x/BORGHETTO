"""One original note per instrument (D-176), made from maths only.

Run from the project folder: python tools/audio/make_notes.py
Writes assets/audio/<instrument>.wav, 22050 Hz mono 16 bit.
The pitch of each note must match BASE in scripts/audio/music_box.gd.
"""
import os
import wave

import numpy as np

SR = 22050
rng = np.random.default_rng(7)


def hz(midi):
    return 440.0 * 2 ** ((midi - 69) / 12)


def env(n, attack, release, decay=0.0):
    t = np.arange(n) / SR
    e = np.minimum(1, t / attack) * np.minimum(1, (n / SR - t) / release)
    return e * np.exp(-decay * t)


def tone(freq, seconds, partials, vibrato=0.0):
    t = np.arange(int(SR * seconds)) / SR
    depth = vibrato * np.minimum(1, t / 0.3)
    phase = 2 * np.pi * np.cumsum(freq * (1 + depth * np.sin(2 * np.pi * 5.5 * t))) / SR
    return sum(a * np.sin((k + 1) * phase) for k, a in enumerate(partials))


def guitar():
    n = int(SR * 1.3)
    period = SR / hz(55)
    size = int(period)
    buf = rng.uniform(-1, 1, size)
    buf = (buf + np.roll(buf, 1)) / 2
    out = np.empty(n)
    for i in range(n):
        out[i] = buf[i % size]
        buf[i % size] = 0.996 * 0.5 * (buf[i % size] + buf[(i + 1) % size])
    # the string has a whole number of samples: bring it exactly in tune
    x = np.arange(n) * (size - 0.5) / period
    return np.interp(x, np.arange(n), out, right=0) * env(n, 0.002, 0.2)


def violin():
    s = tone(hz(69), 0.9, [1 / (k + 1) * (1.4 if k in (2, 3) else 1) for k in range(12)], 0.006)
    return s * env(len(s), 0.07, 0.2)


def trumpet():
    s = tone(hz(69), 0.7, [0.6, 1, 0.9, 0.6, 0.45, 0.3, 0.2, 0.1], 0.002)
    return s * env(len(s), 0.03, 0.12)


def accordion():
    reed = [1, 0.5, 0.7, 0.35, 0.45, 0.2, 0.25, 0.1, 0.1]
    s = tone(hz(64), 0.8, reed) + tone(hz(64) * 1.006, 0.8, reed)
    return s * env(len(s), 0.04, 0.12)


def flute():
    s = tone(hz(76), 0.8, [1, 0.25, 0.08], 0.004)
    breath = np.convolve(rng.normal(0, 1, len(s)), np.ones(6) / 6, "same") * 0.06
    return (s + breath) * env(len(s), 0.06, 0.15)


def keyboard():
    s = tone(hz(64), 1.2, [1, 0.45, 0.25, 0.12, 0.06, 0.03])
    return s * env(len(s), 0.004, 0.2, 3.5)


def drum():
    t = np.arange(int(SR * 0.4)) / SR
    body = np.sin(2 * np.pi * (95 * t + 2.2 * (1 - np.exp(-t * 35)))) * np.exp(-t * 11)
    return (body + rng.normal(0, 0.35, len(t)) * np.exp(-t * 60)) * env(len(t), 0.001, 0.05)


os.makedirs("assets/audio", exist_ok=True)
for make in (guitar, violin, trumpet, accordion, flute, keyboard, drum):
    s = make()
    s = s / np.max(np.abs(s)) * 0.6
    with wave.open(f"assets/audio/{make.__name__}.wav", "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(SR)
        f.writeframes((s * 32767).astype("<i2").tobytes())
    spec = np.abs(np.fft.rfft(s, SR * 8))
    print(make.__name__, round(len(s) / SR, 2), "s, strongest", round(np.argmax(spec) / 8, 1), "Hz")
