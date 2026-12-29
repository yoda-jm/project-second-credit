#!/usr/bin/env python3
"""The recorded sounds of game 5 (Frostpeak Games): the ski jump (skis in the in-run's track, the suit flapping in the
air, take-off, landing, the skidding stop, leaving the bar) and the crowd, cut and layered from CC0 recordings on
Freesound. Output CC BY-SA 4.0. Run after frostpeak_sfx.py (it replaces the synthesised crowd, cheer, takeoff and land).
Needs SND_SRC, a folder with the recordings as <id>.mp3 (the site's own previews), all CC0:
  592379 "Ski passby" (cribbler), 379331 "skyiing.wav" (13FPanska_Marval_Lukas), 788587 "lofer_ski_001" (monosfera),
  701647 "Fabric Flapping" (IENBA), 457528 "Avalanche Hit" (Breviceps), 378358 "Locking in skiing shoes"
  (13GPanska_Lakota_Jan), 397434 "Crowd Cheer" (FoolBoyMedia), 320796 "Cow_bell_1" (AnimeRPG)
Usage: SND_SRC=<folder> python3 tools/audio/frostpeak_recorded.py [out_dir]   (needs ffmpeg)"""
import os, subprocess, sys
import numpy as np
sys.path.insert(0, os.path.dirname(__file__))
from synth import Synth, SR

s = Synth(sys.argv[1] if len(sys.argv) > 1 else "godot/games/frostpeak/audio/sfx", seed=120)
SRC = os.environ["SND_SRC"]


def rec(id, a, b, pitch=1.0):
    """Seconds a to b of a recording, mono, its peak at 1; pitch > 1 plays it faster."""
    raw = subprocess.run(["ffmpeg", "-v", "error", "-ss", str(a), "-t", str(b - a), "-i", f"{SRC}/{id}.mp3", "-ac", "1",
                          "-ar", str(SR), "-f", "f32le", "-"], capture_output=True).stdout
    x = np.frombuffer(raw, np.float32).astype(float)
    if pitch != 1.0:
        x = np.interp(np.arange(0, len(x) - 1, pitch), np.arange(len(x)), x)
    return x / (np.abs(x).max() + 1e-9)


def band(x, lo, hi):
    """Keeps lo..hi hertz, with soft shoulders."""
    f = np.fft.rfftfreq(len(x), 1 / SR)
    g = 1 / (1 + (lo / np.maximum(f, 1e-3)) ** 6) / (1 + (f / hi) ** 6)
    return np.fft.irfft(np.fft.rfft(x) * g, len(x))


def shape(x, attack, release):
    n, a, r = len(x), int(attack * SR), int(release * SR)
    e = np.ones(n)
    e[:a] = np.linspace(0, 1, a)
    e[n - r:] *= np.linspace(1, 0, r) ** 2
    return x * e


def level(x, secs=0.6):
    """Evens out slow swells, so a loop does not pump."""
    k = int(secs * SR)
    r = np.sqrt(np.convolve(np.pad(x * x, k, mode="reflect"), np.ones(k) / k, "same")[k:-k]) + 1e-4
    return x * r.mean() / r


def loop(x, secs=0.5):
    """The end crossfaded into the start (equal power)."""
    n = int(secs * SR)
    u = np.linspace(0, np.pi / 2, n)
    y = x[:-n].copy()
    y[:n] = y[:n] * np.sin(u) + x[-n:] * np.cos(u)
    return y


def put(x, at, b, gain=1.0):
    i = int(at * SR)
    b = b[:max(0, len(x) - i)]
    x[i:i + len(b)] += gain * b


def soft(x, drive=1.0):
    return np.tanh(x * drive) / np.tanh(drive)


def limit(x, peak=3.2):
    """Rounds off the odd click (a knock on the microphone), so a quiet loop keeps its body."""
    return soft(x / (x.std() * peak))


def slap(secs=0.09, lo=300, hi=3800):
    """A ski's flat base smacking the snow."""
    n = int(secs * SR)
    return shape(band(s.noise(secs)[:n], lo, hi) * np.exp(-np.arange(n) / SR / (secs * 0.22)), 0.0005, 0.01)


# skis in the ice track: a steady stretch of real gliding, with the rumble of the track under it
glide = level(band(rec(788587, 5.5, 14.5), 90, 9000), 0.35)
n = len(glide)
rumble = band(s.noise(n / SR + 0.1)[:n], 45, 190)
chatter = 0.75 + 0.25 * np.abs(np.sin(2 * np.pi * 11 * np.arange(n) / SR + 2 * np.sin(np.arange(n) / SR * 3)))
glide = glide / glide.std() + 0.8 * rumble / rumble.std() * chatter
s.save("ski_glide", loop(limit(glide)), 0.5)

# the air: a gale past the ears, the suit fluttering in it
flap = level(band(rec(701647, 0.2, 12.6), 70, 7000), 1.2)
n = len(flap)
tm = np.arange(n) / SR
gust = 0.8 + 0.2 * np.sin(2 * np.pi * 0.23 * tm + 1) * np.sin(2 * np.pi * 0.61 * tm)
gale = band(s.noise(n / SR + 0.1)[:n], 120, 900) * gust
hiss = band(s.noise(n / SR + 0.1)[:n], 1200, 5200) * gust ** 3
air = 0.85 * gale / gale.std() + 0.22 * hiss / hiss.std() + 0.75 * flap / flap.std()
s.save("ski_air", loop(soft(air / 4)), 0.6)

# take-off: the legs snap straight, the skis leave the track with a clap, and the air takes over
x = np.zeros(int(0.9 * SR))
put(x, 0.0, shape(rec(592379, 0.35, 0.85, 1.25), 0.12, 0.25), 0.55)
put(x, 0.13, slap(0.07, 500, 5000), 0.8)
put(x, 0.155, slap(0.05, 700, 6000), 0.45)
put(x, 0.12, shape(band(rec(457528, 0.0, 0.5, 1.5), 40, 400), 0.002, 0.2), 0.45)
put(x, 0.15, shape(band(rec(701647, 9.0, 9.7, 1.2), 100, 6000), 0.1, 0.3), 0.5)
s.save("takeoff", shape(x, 0.005, 0.2), 0.6)

# landing: both skis slap down, one a hair after the other, the thud of the body behind them, then the spray
x = np.zeros(int(1.7 * SR))
put(x, 0.0, slap(0.13, 220, 4200), 1.0)
put(x, 0.045, slap(0.11, 260, 3600), 0.8)
put(x, 0.0, shape(band(rec(457528, 0.0, 0.9), 35, 700), 0.001, 0.5), 0.8)
put(x, 0.05, shape(rec(592379, 0.5, 2.0), 0.03, 1.0), 0.6)
s.save("land", shape(soft(x, 1.4), 0.0005, 0.3), 0.85)

# the stop in the run-out: the skis thrown sideways, a long scrape of snow
x = shape(rec(379331, 1.1, 1.98, 0.8), 0.12, 0.45)
y = np.zeros(int(1.6 * SR))
put(y, 0.0, x, 0.9)
put(y, 0.45, shape(rec(592379, 0.6, 1.7, 0.9), 0.25, 0.8), 0.6)
s.save("ski_stop", y, 0.6)

# off the bar: a knock of boots and beam
r = rec(378358, 0.0, 9.0)
i = int(np.abs(r).argmax())
r = r[max(0, i - int(0.02 * SR)):i + int(0.3 * SR)]
s.save("ski_gate", shape(band(r, 150, 5000), 0.003, 0.2), 0.5)

# the crowd: a stadium's murmur (loops), and a roar with whistles and cowbells
s.save("crowd", loop(limit(level(band(rec(397434, 7.5, 18.0), 120, 3200), 1.0)), 1.0), 0.5)
x = band(rec(397434, 0.4, 4.9), 110, 9000)
x = level(x, 1.5)
bell = rec(320796, 0.0, 4.5)
i = int(np.argmax(np.abs(bell) > 0.2))
bell = shape(bell[i:i + int(0.5 * SR)], 0.001, 0.3)
for k in range(16):
    put(x, 0.35 + k * 0.23 + s.rng.uniform(-0.03, 0.03), np.interp(np.arange(0, len(bell) - 1, [1.0, 1.26, 0.84][k % 3]), np.arange(len(bell)), bell), 0.16)
s.save("cheer", shape(x, 0.35, 2.2), 0.75)
