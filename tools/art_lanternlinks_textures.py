#!/usr/bin/env python3
"""Lantern Links' photographic textures: packs CC0 scans (Poly Haven) into godot/games/lanternlinks/art/textures/, takes
the surfaces it shares with Crate Keeper from there, and the plants' pictures with their cut-outs. Deterministic.
Usage: tools/art_lanternlinks_textures.py <Poly Haven downloads>. List and sources: the textures' README.
"""
import os, shutil, sys
import numpy as np
from PIL import Image

PH = sys.argv[1]
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "godot", "games")
OUT = os.path.join(ROOT, "lanternlinks/art/textures")
os.makedirs(OUT, exist_ok=True)
Image.MAX_IMAGE_PIXELS = None


def save(im, name, size=None, q=90):
    im = im.convert("RGB")
    if size and im.size != (size, size):
        im = im.resize((size, size), Image.LANCZOS)
    im.save(os.path.join(OUT, name), quality=q, subsampling=0)


def upright(im):
    """A normal map without its overall lean: under a low sun even a slight one shows."""
    a = np.asarray(im.convert("RGB"), np.float32)
    a[..., :2] -= a[..., :2].mean((0, 1)) - 127.5
    return Image.fromarray(a.clip(0, 255).astype("uint8"))


for name, asset, size in (("lawn", "leafy_grass", 2048), ("path", "forrest_ground_01", 1024), ("brick", "castle_brick_01", 1024),
                          ("bed", "river_small_rocks", 1024), ("plaster", "white_rough_plaster", 1024), ("stone", "rough_concrete", 1024),
                          ("roof", "clay_roof_tiles_02", 1024), ("shingle", "roof_slates_02", 1024), ("floor", "weathered_brown_planks", 1024)):
    f = lambda m: Image.open(os.path.join(PH, "%s_%s.jpg" % (asset, m)))
    d = f("diff")
    save(d, name + "_col.jpg", size)
    save(upright(f("nor_gl")), name + "_nrm.jpg", min(size, 1024))
    save(f("rough").convert("L"), name + "_rgh.jpg", 512)
    print(name, (np.asarray(d.convert("RGB").resize((64, 64)), np.float32).mean((0, 1)) / 255).round(3))

for f in ("plank", "iron", "leather", "burlap", "paint", "rust"):
    for m in ("col", "nrm", "rgh"):
        p = "%s_%s.jpg" % (f, m)
        if os.path.exists(os.path.join(ROOT, "crates/art/textures", p)):
            shutil.copy(os.path.join(ROOT, "crates/art/textures", p), os.path.join(OUT, p))
for p in ("detail.jpg", "paint_chip.jpg"):
    shutil.copy(os.path.join(ROOT, "crates/art/textures", p), os.path.join(OUT, p))

# the plants: colour with their cut-out, colour bled outwards so no rim shows
for asset, name, alpha, size in (("flower_gazania", "gazania", "Alpha", 512), ("periwinkle_plant", "periwinkle", "opacity", 512),
                                 ("leipoldtia_schultzei", "mauve", "Mask", 512), ("celandine_01", "clover", "Alpha", 512),
                                 ("grass_medium_01", "grass", "Alpha", 512)):
    d = os.path.join(PH, "models", asset)
    c = Image.open(os.path.join(d, "textures", asset + "_diff_1k.jpg")).convert("RGB").resize((size, size), Image.LANCZOS)
    a = Image.open(os.path.join(d, alpha + ".png"))
    a = Image.fromarray((np.asarray(a.convert("I"), np.float32) / 257).clip(0, 255).astype("uint8")) if a.mode.startswith("I") else a.convert("L")
    c.putalpha(a.resize((size, size), Image.LANCZOS))
    c.save(os.path.join(OUT, "leaf_%s.png" % name))
for asset, name in (("painted_wooden_bench", "bench"), ("rock_moss_set_02", "rock")):
    t = os.path.join(PH, "models", asset, "textures", asset)
    save(Image.open(t + "_diff_1k.jpg"), "scan_%s_col.jpg" % name, 1024)
    save(Image.open(t + "_nor_gl_1k.jpg"), "scan_%s_nrm.jpg" % name, 1024)
for n, src, m in (("bark_col", "jacaranda_tree_trunk", "diff"), ("bark_nrm", "jacaranda_tree_trunk", "nor_gl")):
    save(Image.open(os.path.join(PH, "models/jacaranda_tree/textures/%s_%s_1k.jpg" % (src, m))), n + ".jpg", 512)

# the park at dusk all round, and what lights the garden
sky = Image.open(os.path.join(PH, "dusk.jpg")).convert("RGB").resize((4096, 2048), Image.LANCZOS)
sky.save(os.path.join(OUT, "dusk_sky.jpg"), quality=92, subsampling=0)
shutil.copy(os.path.join(PH, "dusk.hdr"), os.path.join(OUT, "dusk.hdr"))

# the putting carpet: the tufts of a scanned carpet without its colours or stripes
d = np.asarray(Image.open(os.path.join(PH, "dirty_carpet_diff.jpg")).convert("RGB").resize((1024, 1024), Image.LANCZOS), np.float32) / 255
g = d[..., 2] * 0.7 + d.min(2) * 0.3                      # its yellow threads vanish in the blue
g = g / g.mean(1, keepdims=True) * g.mean()
for k in range(2):                                        # even out slow changes, wrapping round
    f = np.fft.fft2(g)
    y, x = np.meshgrid(np.fft.fftfreq(1024) * 1024, np.fft.fftfreq(1024) * 1024, indexing="ij")
    low = np.exp(-(x * x + y * y) / (2 * 5.0 ** 2)); low[0, 0] = 0
    g = np.real(np.fft.ifft2(f * (1 - low)))
g = (g / g.mean() * 0.5).clip(0.04, 1)
save(Image.fromarray((g * 255).clip(0, 255).astype("uint8")), "turf_col.jpg")
save(upright(Image.open(os.path.join(PH, "dirty_carpet_nor_gl.jpg"))), "turf_nrm.jpg", 1024)

# a golf ball's dimples as a normal map over a sphere's longitude and latitude: 332 of them on a golden spiral
W, HH, N = 2048, 1024, 332
u, v = np.meshgrid((np.arange(W) + 0.5) / W, (np.arange(HH) + 0.5) / HH)
th, ph = v * np.pi, u * 2 * np.pi
P = np.stack([np.sin(th) * np.sin(ph), np.cos(th), np.sin(th) * np.cos(ph)], -1)
E = np.stack([np.cos(ph), 0 * ph, -np.sin(ph)], -1)       # towards +u
S = np.stack([-np.cos(th) * np.sin(ph), np.sin(th), -np.cos(th) * np.cos(ph)], -1)   # towards -v
k = np.arange(N) + 0.5
y = 1 - 2 * k / N
a = k * np.pi * (3 - 5 ** 0.5)
C = np.stack([np.sqrt(1 - y * y) * np.sin(a), y, np.sqrt(1 - y * y) * np.cos(a)], -1)
from_ = np.zeros((HH, W, 3), np.float32); best = np.full((HH, W), -2.0)
for c in C:
    dd = P @ c
    m = dd > best
    best[m] = dd[m]; from_[m] = c
ang = np.arccos(best.clip(-1, 1)); R = 0.094
t = (ang / R).clip(0, 1)
slope = 0.42 * t * (1 - np.clip((t - 0.8) / 0.2, 0, 1) ** 2 * (3 - 2 * np.clip((t - 0.8) / 0.2, 0, 1)))   # a shallow bowl, its lip rounded
out = P * best[..., None] - from_; out = P - from_ * 1.0
out -= P * (out * P).sum(-1, keepdims=True)
out /= np.linalg.norm(out, axis=-1, keepdims=True) + 1e-9
nx = -(out * E).sum(-1) * slope; ny = -(out * S).sum(-1) * slope
nz = np.ones_like(nx); L = np.sqrt(nx * nx + ny * ny + 1)
n = np.stack([nx / L, ny / L, nz / L], -1) * 0.5 + 0.5
save(Image.fromarray((n * 255).clip(0, 255).astype("uint8")).resize((1024, 512), Image.LANCZOS), "ball_nrm.jpg", q=95)

# a water lily's pad: veins fanning out from the notch, old edges, a hole or two (made here from noise)
rng = np.random.default_rng(7)
def noise(n, size=512):
    im = Image.fromarray((rng.random((n, n)) * 255).astype("uint8")).resize((size, size), Image.BICUBIC)
    return np.asarray(im, np.float32) / 255
y, x = np.meshgrid(np.linspace(-1, 1, 512), np.linspace(-1, 1, 512), indexing="ij")
r, an = np.hypot(x, y), np.arctan2(y, x)
blot = noise(6) * 0.5 + noise(17) * 0.3 + noise(60) * 0.2
wav = an * 9 / np.pi + 0.35 * (noise(9) - 0.5)
vein = np.exp(-(np.abs((wav + 0.5) % 1 - 0.5) * (r + 0.05) * 26) ** 2) * (r < 0.95)
fork = np.exp(-(np.abs((wav * 2 + 0.5) % 1 - 0.5) * (r + 0.05) * 20) ** 2) * (r > 0.55)
c = np.array([0.075, 0.15, 0.035]) * (0.65 + 0.8 * blot)[..., None]
c = c * (1 - 0.55 * np.maximum(vein, fork * 0.6)[..., None]) + np.array([0.16, 0.2, 0.07]) * 0.55 * np.maximum(vein, fork * 0.6)[..., None]
old = np.clip((r + 0.5 * (blot - 0.5) - 0.86) / 0.12, 0, 1)[..., None]
c = c * (1 - old) + np.array([0.24, 0.13, 0.045]) * old
spot = np.clip((noise(40) - 0.78) / 0.1, 0, 1)[..., None] * 0.7
c = c * (1 - spot) + np.array([0.17, 0.12, 0.03]) * spot
srgb = np.where(c < 0.0031, c * 12.92, 1.055 * np.maximum(c, 1e-6) ** (1 / 2.4) - 0.055)
save(Image.fromarray((srgb * 255).clip(0, 255).astype("uint8")), "pad_col.jpg")

# clouds: seamless noise with as much at every size, for wear, damp and drifts of colour
N = 512
g = np.random.default_rng(3).standard_normal((N, N))
y, x = np.meshgrid(np.fft.fftfreq(N) * N, np.fft.fftfreq(N) * N, indexing="ij")
r = np.hypot(x, y); r[0, 0] = 1
g = np.real(np.fft.ifft2(np.fft.fft2(g) * np.where(r < 2, 0, r ** -1.35)))
g = (g - g.mean()) / g.std()
save(Image.fromarray(((0.5 + g * 0.17).clip(0, 1) * 255).astype("uint8")), "cloud.jpg", q=93)
