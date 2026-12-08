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

def music():
    bpm = 126
    beat = 60.0 / bpm
    bars = 16
    total = bars * 4 * beat
    mix = np.zeros(int((total + 2.0) * SR))
    # D – G – A – D – Bm – G – A – D (x2, druga połowa z wariacją melodii)
    prog = [(62, "M"), (67, "M"), (69, "M"), (62, "M"), (71, "m"), (67, "M"), (69, "M"), (62, "M")]

    def chord(root, q):
        return [root, root + (4 if q == "M" else 3), root + 7]

    mel_rng = np.random.default_rng(11)
    for bar in range(bars):
        root, q = prog[bar % 8]
        tones = chord(root, q)
        t0 = bar * 4 * beat
        # bas „um-pa”: bas na 1 i 3, akord na 2 i 4
        place(mix, pluck(midi(root - 24), beat * 1.6, 0.995, 0.3) * 0.9, t0)
        place(mix, pluck(midi(root - 24 + 7), beat * 1.6, 0.995, 0.3) * 0.8, t0 + 2 * beat)
        for b in (1, 3):
            for k, n in enumerate(tones):
                place(mix, pluck(midi(n - 12), beat * 0.9, 0.99, 0.6) * 0.28, t0 + b * beat + k * 0.012)
        # tamburyn na „i”
        for e in range(8):
            if e % 2 == 1:
                tam = noise(0.08) * env(int(0.08 * SR), 0.001, sustain_curve=7)
                place(mix, tam * (0.22 if e != 7 else 0.32), t0 + e * beat / 2)
        # melodia mandoliny (ósemki, czasem tremolo na długiej nucie)
        scale = [62, 64, 66, 67, 69, 71, 73, 74, 76, 78, 79, 81]
        cur = scale.index(tones[0] + 12) if tones[0] + 12 in scale else 7
        for e in range(8):
            if bar >= 8 and e % 4 == 3 and mel_rng.random() < 0.5:
                continue
            target_tones = [s for s in scale if (s % 12) in [x % 12 for x in tones]]
            if e % 2 == 0:
                cand = min(target_tones, key=lambda s: abs(scale.index(s) - cur) + mel_rng.random() * 2)
                cur = scale.index(cand)
            else:
                cur = int(np.clip(cur + mel_rng.choice([-1, 1, 1, 2, -2]), 0, len(scale) - 1))
            n = scale[cur] + (0 if bar < 8 else 0)
            at = t0 + e * beat / 2
            if e == 6 and bar % 2 == 1:
                for r in range(4):  # tremolo
                    place(mix, pluck(midi(n), beat * 0.3, 0.993, 0.9) * 0.42, at + r * beat / 4)
                break
            place(mix, pluck(midi(n), beat * 0.6, 0.993, 0.9) * 0.5, at)
    mix = reverb(mix, 0.2)
    # płynna pętla: ogon dodany na początek
    n = int(total * SR)
    loop = mix[:n].copy()
    tail = mix[n:]
    loop[: len(tail)] += tail
    wav = write_wav("music_rome.wav", loop, 0.7)
    ogg = os.path.join(OUT, "music_rome.ogg")
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", wav, "-c:a", "libvorbis", "-q:a", "4", ogg], check=True)
    os.remove(wav)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    sfx()
    music()
    print("ok:", sorted(os.listdir(OUT)))
