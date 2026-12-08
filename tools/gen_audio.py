#!/usr/bin/env python3
"""Generuje dźwięki i muzykę gry (bez zewnętrznych sampli) -> assets/audio/.

Uruchom:  python3 tools/gen_audio.py   (wymaga numpy oraz ffmpeg z libvorbis do muzyki)
"""
import os
import subprocess
import wave

import numpy as np

SR = 44100
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "audio")
rng = np.random.default_rng(7)


def t_axis(dur):
    return np.arange(int(dur * SR)) / SR


def env(n, attack=0.005, decay=None, sustain_curve=4.0):
    e = np.ones(n)
    a = max(1, int(attack * SR))
    e[:a] = np.linspace(0, 1, a)
    if decay is None:
        e[a:] = np.exp(-np.linspace(0, sustain_curve, n - a))
    return e


def bell(freq, dur, bright=1.0):
    t = t_axis(dur)
    s = (np.sin(2 * np.pi * freq * t)
         + 0.5 * bright * np.sin(2 * np.pi * freq * 2.0 * t) * np.exp(-t * 9)
         + 0.25 * bright * np.sin(2 * np.pi * freq * 3.01 * t) * np.exp(-t * 14))
    return s * env(len(t), 0.002, sustain_curve=6)


def pluck(freq, dur, damp=0.996, bright=0.5):
    """Karplus-Strong – szarpnięta struna (mandolina / gitara)."""
    n = int(dur * SR)
    period = max(2, int(SR / freq))
    buf = rng.uniform(-1, 1, period)
    # przyciemnienie początkowego szumu
    for _ in range(int((1 - bright) * 3)):
        buf = 0.5 * (buf + np.roll(buf, 1))
    out = np.zeros(n)
    for i in range(n):
        j = i % period
        out[i] = buf[j]
        buf[j] = damp * 0.5 * (buf[j] + buf[(j + 1) % period])
    return out * env(n, 0.001, sustain_curve=2.0)


def noise(dur, hp=True):
    s = rng.uniform(-1, 1, int(dur * SR))
    if hp:
        s = s - np.convolve(s, np.ones(8) / 8, mode="same")
    return s


def sweep(f0, f1, dur, shape="sine"):
    t = t_axis(dur)
    f = np.geomspace(f0, f1, len(t))
    ph = 2 * np.pi * np.cumsum(f) / SR
    s = np.sin(ph) if shape == "sine" else np.sign(np.sin(ph)) * 0.6
    return s


def place(dst, src, at):
    i = int(at * SR)
    end = min(len(dst), i + len(src))
    dst[i:end] += src[: end - i]


def reverb(x, mix=0.18):
    out = x.copy()
    for d, g in [(0.029, 0.5), (0.037, 0.45), (0.043, 0.4), (0.061, 0.3), (0.089, 0.25)]:
        k = int(d * SR)
        y = np.zeros_like(x)
        y[k:] = x[:-k] * g
        for _ in range(3):
            y[k:] += y[:-k] * g * 0.6
        out += y * mix
    return out


def write_wav(name, x, gain=0.8):
    x = x / (np.max(np.abs(x)) + 1e-9) * gain
    data = (np.clip(x, -1, 1) * 32767).astype(np.int16)
    path = os.path.join(OUT, name)
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data.tobytes())
    return path


def midi(n):
    return 440.0 * 2 ** ((n - 69) / 12)


# ---------------------------------------------------------------- efekty

def sfx():
    # cięcie nożycami: dwa metaliczne kliknięcia
    s = np.zeros(int(0.12 * SR))
    for at, f in [(0.0, 5200), (0.045, 4300)]:
        c = noise(0.03) * env(int(0.03 * SR), 0.0005, sustain_curve=9)
        c += 0.5 * bell(f, 0.03, 0.3)
        place(s, c, at)
    write_wav("snip.wav", s, 0.7)

    # rozkwit: dzwoneczki w górę
    s = np.zeros(int(0.8 * SR))
    for i, n in enumerate([84, 88, 91, 96]):
        place(s, bell(midi(n), 0.6) * (0.9 - i * 0.1), i * 0.06)
    write_wav("bloom.wav", reverb(s, 0.25), 0.7)

    # zatwierdzenie idealnej rośliny: „pop” z poślizgiem w górę
    t = t_axis(0.16)
    s = sweep(500, 1100, 0.16) * env(len(t), 0.002, sustain_curve=5)
    write_wav("perfect.wav", s, 0.6)

    # błąd: „bonk” w dół
    t = t_axis(0.3)
    s = (sweep(320, 140, 0.3) + 0.3 * sweep(640, 280, 0.3)) * env(len(t), 0.003, sustain_curve=4)
    write_wav("error.wav", s, 0.65)

    # przycięcie za mocno: zgrzyt + opadanie
    t = t_axis(0.35)
    s = sweep(700, 160, 0.35, "square") * env(len(t), 0.002, sustain_curve=4) * 0.6
    s += noise(0.35) * env(len(t), 0.001, sustain_curve=10) * 0.4
    write_wav("damage.wav", s, 0.6)

    # combo: szybkie arpeggio
    s = np.zeros(int(0.7 * SR))
    for i, n in enumerate([72, 76, 79, 84, 88]):
        place(s, bell(midi(n), 0.4), i * 0.055)
    write_wav("combo.wav", reverb(s, 0.2), 0.75)

    # skok i lądowanie
    t = t_axis(0.22)
    write_wav("jump.wav", sweep(260, 720, 0.22) * env(len(t), 0.003, sustain_curve=3), 0.45)
    t = t_axis(0.1)
    thud = sweep(160, 60, 0.1) * env(len(t), 0.001, sustain_curve=6) + noise(0.1, False) * env(len(t), 0.001, sustain_curve=12) * 0.3
    write_wav("land.wav", thud, 0.5)
    # drabina: drewniane stuknięcie
    t = t_axis(0.06)
    write_wav("climb.wav", bell(900, 0.06, 0.2) * env(len(t), 0.0005, sustain_curve=10) + noise(0.06) * 0.2 * env(len(t), 0.0005, sustain_curve=14), 0.4)

    # wygrana / przegrana
    s = np.zeros(int(1.6 * SR))
    for at, n in [(0, 72), (0.12, 76), (0.24, 79), (0.36, 84), (0.6, 79), (0.72, 84)]:
        place(s, pluck(midi(n), 0.8, bright=0.8), at)
        place(s, 0.4 * bell(midi(n + 12), 0.5), at)
    write_wav("win.wav", reverb(s, 0.25), 0.75)
    s = np.zeros(int(1.2 * SR))
    for at, n in [(0, 67), (0.22, 63), (0.44, 60)]:
        place(s, pluck(midi(n), 0.7, bright=0.4), at)
    write_wav("lose.wav", reverb(s, 0.2), 0.7)

    # klik interfejsu
    t = t_axis(0.05)
    write_wav("click.wav", bell(1800, 0.05, 0.2) * env(len(t), 0.0005, sustain_curve=10), 0.4)


# ---------------------------------------------------------------- muzyka

def accordion(freqs, dur, vol=1.0):
    """Akordeon „musette”: trzy lekko rozstrojone stroiki dają typowe włoskie drżenie."""
    t = t_axis(dur)
    out = np.zeros(len(t))
    for f in freqs:
        for det in (1.0, 1.0055, 0.9947):
            for k in range(1, 7):
                out += np.sin(2 * np.pi * f * det * k * t + k) / (k ** 1.3)
    e = np.minimum(1.0, t / 0.12) * np.minimum(1.0, (dur - t) / 0.15)
    swell = 0.85 + 0.15 * np.sin(np.pi * t / dur)
    return out * e * swell * vol / max(1, len(freqs))


def mandolin(freq, dur, vol=1.0):
    """Mandolina: podwójna struna (dwie lekko rozstrojone), szarpnięcie kostką."""
    a = pluck(freq, dur, 0.994, 0.85)
    b = pluck(freq * 1.003, dur, 0.994, 0.85)
    return (a + b) * 0.5 * vol


# Walc w a-moll w duchu neapolitańskiej serenady (własna kompozycja).
CH = {
    "Am": [57, 60, 64], "Dm": [62, 65, 57], "E7": [56, 59, 62, 64], "G7": [55, 59, 62, 65],
    "C": [55, 60, 64], "F": [57, 60, 65], "A7": [57, 61, 64, 67],
}
BASS = {"Am": 45, "Dm": 38, "E7": 40, "G7": 43, "C": 36, "F": 41, "A7": 45}
SONG = [
    ("Am", [(76, 2), (77, .5), (76, .5)]), ("Am", [(72, 3)]), ("Dm", [(74, 1), (77, 1), (81, 1)]), ("Am", [(76, 3)]),
    ("E7", [(76, 1), (74, 1), (71, 1)]), ("E7", [(68, 1), (71, 1), (74, 1)]), ("Am", [(72, 2), (71, .5), (69, .5)]), ("Am", [(69, 3)]),
    ("Am", [(76, 2), (77, .5), (76, .5)]), ("Am", [(81, 3)]), ("Dm", [(81, 1), (79, .5), (77, .5), (74, 1)]), ("Am", [(76, 2), (72, 1)]),
    ("Dm", [(74, 1), (77, 1), (74, 1)]), ("E7", [(71, 1), (68, 1), (71, 1)]), ("Am", [(69, 3)]), ("A7", [(73, 1), (76, 1), (79, 1)]),
    ("Dm", [(77, 2), (76, .5), (74, .5)]), ("Dm", [(74, 3)]), ("G7", [(74, 1), (71, 1), (67, 1)]), ("C", [(72, 3)]),
    ("F", [(72, 1), (77, 1), (81, 1)]), ("E7", [(80, 2), (76, 1)]), ("Am", [(76, 1), (72, 1), (69, 1)]), ("E7", [(71, 3)]),
    ("Dm", [(77, 2), (76, .5), (74, .5)]), ("Dm", [(81, 3)]), ("G7", [(79, 1), (77, 1), (74, 1)]), ("C", [(76, 3)]),
    ("F", [(77, 1), (76, 1), (74, 1)]), ("E7", [(74, 1), (71, 1), (68, 1)]), ("Am", [(69, 3)]), ("E7", [(68, 1), (71, 1), (74, 1)]),
]


def music():
    bpm = 104
    beat = 60.0 / bpm
    bar_len = 3 * beat
    total = len(SONG) * bar_len
    mix = np.zeros(int((total + 3.0) * SR))
    for bar, (ch, mel) in enumerate(SONG):
        t0 = bar * bar_len
        tones = CH[ch]
        # gitara: bas na „raz”, akord na „dwa, trzy”
        root = BASS[ch]
        place(mix, pluck(midi(root if bar % 2 == 0 else root + 7 - (12 if root + 7 > 47 else 0)), beat * 1.8, 0.996, 0.25) * 0.75, t0)
        for b in (1, 2):
            for k, n in enumerate(tones[:3]):
                place(mix, pluck(midi(n - 12 if n > 60 else n), beat * 0.8, 0.99, 0.35) * 0.16, t0 + b * beat + k * 0.018)
        # akordeon: miękka plama akordu przez cały takt (co drugi takt w drugiej połowie – oddech)
        if bar >= 8 or bar % 2 == 0:
            place(mix, accordion([midi(n) for n in tones[:3]], bar_len * (1.0 if bar >= 8 else 2.0) - 0.05, 0.09), t0)
        # mandolina: długie nuty tremolo, krótkie – pojedyncze szarpnięcia
        at = t0
        for n, d in mel:
            dur = d * beat
            if d >= 2:
                r = 0.0
                step = 1.0 / 13.0
                i = 0
                while r < dur - 0.05:
                    v = 0.32 + 0.06 * np.sin(i * 1.7) + (0.12 if i == 0 else 0.0)
                    place(mix, mandolin(midi(n), 0.2, v), at + r)
                    r += step
                    i += 1
            else:
                place(mix, mandolin(midi(n), min(dur + 0.25, 0.9), 0.5), at)
            at += dur
    mix = reverb(mix, 0.28)
    # płynna pętla: ogon dodany na początek
    n = int(total * SR)
    loop = mix[:n].copy()
    tail = mix[n:]
    loop[: len(tail)] += tail
    wav = write_wav("music_rome.wav", loop, 0.6)
    ogg = os.path.join(OUT, "music_rome.ogg")
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", wav, "-c:a", "libvorbis", "-q:a", "4", ogg], check=True)
    os.remove(wav)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    import sys
    if "--music-only" not in sys.argv:
        sfx()
    music()
    print("ok:", sorted(os.listdir(OUT)))
