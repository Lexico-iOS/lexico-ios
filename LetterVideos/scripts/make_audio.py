"""Makes every sound the letter videos use, on this Mac, with no downloads.

  • Narration: the built-in macOS voice (placeholder until a real voice is recorded).
  • Sound effects: pop, boing, sparkle, whoosh and a soft "drawing" shimmer, synthesised here.
  • Music: a gentle plucked-string loop (Karplus-Strong synthesis), kept quiet under the voice.

Writes WAV files to public/audio/ and the length of each voice line to src/letterD/lines.json,
so the video can time every scene to the real speech.

Run:  python3 -I scripts/make_audio.py
"""

import json
import math
import random
import struct
import subprocess
import tempfile
import wave
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
AUDIO = ROOT / "public" / "audio"
RATE = 44100
VOICE = "Samantha"   # placeholder narrator; swap for recorded files later
SPEED = 140          # words per minute (slow and clear for young children)

# Letter D: short lines only. "d1", "d2" and "dogword" are separate so the letters can bounce on each one.
LINES_D = {
    "hello": "Hello! This is Danny.",
    "isdog": "Danny is a dog.",
    "bigD": "This is big D.",
    "littleD": "And this is little d.",
    "starts": "Dog starts with D.",
    "d1": "D.",
    "d2": "D.",
    "dogword": "Dog!",
    "bye": "Bye bye, Danny!",
    "play": "Now, let's play!",
}


def write_wav(path, samples, peak=0.8):
    top = max(1e-9, max(abs(s) for s in samples))
    gain = peak / top
    with wave.open(str(path), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(b"".join(struct.pack("<h", int(max(-1, min(1, s * gain)) * 32767)) for s in samples))


def wav_seconds(path):
    with wave.open(str(path), "rb") as w:
        return w.getnframes() / w.getframerate()


def narrate(lines, prefix):
    lengths = {}
    with tempfile.TemporaryDirectory() as tmp:
        for key, text in lines.items():
            aiff = Path(tmp) / f"{key}.aiff"
            out = AUDIO / f"{prefix}-{key}.wav"
            subprocess.run(["say", "-v", VOICE, "-r", str(SPEED), "-o", str(aiff), text], check=True)
            subprocess.run(["afconvert", "-f", "WAVE", "-d", f"LEI16@{RATE}", str(aiff), str(out)], check=True)
            lengths[key] = round(wav_seconds(out), 3)
    return lengths


# ---------- sound effects ----------

def env_exp(t, tau):
    return math.exp(-t / tau)


def pop():
    n = int(0.16 * RATE)
    out = []
    phase = 0.0
    for i in range(n):
        t = i / RATE
        f = 380 + 900 * math.exp(-t / 0.018)
        phase += 2 * math.pi * f / RATE
        out.append(math.sin(phase) * env_exp(t, 0.035) * min(1, t / 0.002))
    return out


def boing():
    n = int(0.55 * RATE)
    out = []
    phase = 0.0
    for i in range(n):
        t = i / RATE
        f = 240 + 300 * math.exp(-t / 0.09) + 18 * math.sin(2 * math.pi * 16 * t) * math.exp(-t / 0.25)
        phase += 2 * math.pi * f / RATE
        a = env_exp(t, 0.16) * min(1, t / 0.004)
        out.append(a * (math.sin(phase) + 0.25 * math.sin(2 * phase)))
    return out


def bell(freq, length, decay):
    n = int(length * RATE)
    partials = [(1.0, 1.0), (2.76, 0.35), (5.40, 0.12)]
    return [sum(a * math.sin(2 * math.pi * freq * r * i / RATE) for r, a in partials)
            * math.exp(-(i / RATE) * decay) * min(1, i / (0.002 * RATE)) for i in range(n)]


def mix_into(dst, src, start, gain=1.0):
    s = int(start * RATE)
    if len(dst) < s + len(src):
        dst.extend([0.0] * (s + len(src) - len(dst)))
    for i, v in enumerate(src):
        dst[s + i] += v * gain


def echo(samples, delay=0.09, feedback=0.32, tail=0.5):
    d = int(delay * RATE)
    out = samples + [0.0] * int(tail * RATE)
    for i in range(d, len(out)):
        out[i] += out[i - d] * feedback
    return out


def sparkle():
    out = []
    for k, f in enumerate([1568.0, 2093.0, 2637.0, 3136.0]):   # G6 C7 E7 G7
        mix_into(out, bell(f, 0.9, 7.0), k * 0.075, 0.8 - k * 0.1)
    return echo(out)


def whoosh():
    rnd = random.Random(4)
    n = int(0.5 * RATE)
    out, lp, hp_prev, lp_prev = [], 0.0, 0.0, 0.0
    for i in range(n):
        t = i / n
        cutoff = 0.02 + 0.25 * math.sin(math.pi * t)          # filter opens then closes
        lp += cutoff * (rnd.uniform(-1, 1) - lp)
        hp = lp - lp_prev + 0.97 * hp_prev                     # remove rumble
        lp_prev, hp_prev = lp, hp
        out.append(hp * math.sin(math.pi * t) ** 1.5)
    return out


def shimmer(length=1.2):
    """Soft rising sparkle that plays while a letter draws itself."""
    out = []
    n = int(length * RATE)
    phase = 0.0
    for i in range(n):
        t = i / RATE
        f = 520 * (2 ** (t / length))                          # one octave up over the stroke
        phase += 2 * math.pi * f / RATE
        a = math.sin(math.pi * min(1, t / length)) * (0.75 + 0.25 * math.sin(2 * math.pi * 9 * t))
        out.append(a * (math.sin(phase) + 0.3 * math.sin(2 * phase) + 0.12 * math.sin(3 * phase)))
    return echo(out, 0.07, 0.25, 0.3)


# ---------- music ----------

def pluck(freq, length, rnd, decay=0.996):
    period = max(2, int(RATE / freq))
    buf = [rnd.uniform(-1, 1) for _ in range(period)]
    for i in range(1, period):                                  # softer attack
        buf[i] = 0.5 * (buf[i] + buf[i - 1])
    out = []
    idx = 0
    for _ in range(int(length * RATE)):
        nxt = (idx + 1) % period
        v = decay * 0.5 * (buf[idx] + buf[nxt])
        out.append(buf[idx])
        buf[idx] = v
        idx = nxt
    return out


def note(name):
    names = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}
    midi = 12 * (int(name[-1]) + 1) + names[name[0]]
    return 440 * 2 ** ((midi - 69) / 12)


def music(seconds):
    rnd = random.Random(7)
    bpm = 92
    eighth = 60 / bpm / 2
    chords = [("C3", ["C4", "E4", "G4", "C5"]), ("G2", ["B3", "D4", "G4", "B4"]),
              ("A2", ["C4", "E4", "A4", "C5"]), ("F2", ["A3", "C4", "F4", "A4"])]
    pattern = [0, 1, 2, 3, 2, 1, 2, 1]
    out = [0.0] * int(seconds * RATE)
    t, bar = 0.0, 0
    while t < seconds - 1:
        bass, tones = chords[bar % 4]
        mix_into(out, pluck(note(bass), 2.2, rnd, 0.997), t, 0.55)
        for k, p in enumerate(pattern):
            start = t + k * eighth
            if start < seconds - 0.5:
                mix_into(out, pluck(note(tones[p]), 1.4, rnd), start, 0.32 if k % 2 else 0.4)
        t += 8 * eighth
        bar += 1
    out = out[: int(seconds * RATE)]
    fade_in, fade_out = int(1.0 * RATE), int(2.5 * RATE)
    for i in range(fade_in):
        out[i] *= i / fade_in
    for i in range(fade_out):
        out[-1 - i] *= i / fade_out
    return out


def main():
    AUDIO.mkdir(parents=True, exist_ok=True)
    lengths = narrate(LINES_D, "d")
    (ROOT / "src" / "letterD").mkdir(parents=True, exist_ok=True)
    (ROOT / "src" / "letterD" / "lines.json").write_text(json.dumps(lengths, indent=2) + "\n")

    write_wav(AUDIO / "sfx-pop.wav", pop(), 0.6)
    write_wav(AUDIO / "sfx-boing.wav", boing(), 0.55)
    write_wav(AUDIO / "sfx-sparkle.wav", sparkle(), 0.5)
    write_wav(AUDIO / "sfx-whoosh.wav", whoosh(), 0.45)
    write_wav(AUDIO / "sfx-shimmer.wav", shimmer(), 0.3)
    write_wav(AUDIO / "music-gentle.wav", music(40), 0.5)
    print("voice line lengths (s):", lengths)


if __name__ == "__main__":
    main()
