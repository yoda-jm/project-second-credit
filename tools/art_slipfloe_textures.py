#!/usr/bin/env python3
"""Slipfloe's photographic textures: packs CC0 scans (Poly Haven, ambientCG) into godot/games/slipfloe/art/textures/: lake ice, two
snows, pine for the handles, and the winter lake that lights it all (HDR). Deterministic. Also saves again the pictures Blender
wrote, which Godot cannot read. Sources: the textures' README.
Usage: tools/art_slipfloe_textures.py <downloads>
"""
import glob, os, shutil, sys
import numpy as np
from PIL import Image

SRC = sys.argv[1]
HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, "..", "godot", "games")
OUT = os.path.join(ROOT, "slipfloe/art/textures")
os.makedirs(OUT, exist_ok=True)
text = open(os.path.join(HERE, "art_prism_textures.py")).read()      # its readers of HDR pictures, not its pictures
exec(text[text.index("def read_hdr"):text.index("\na = read_hdr")])


def put(path, name, size):
    im = Image.open(path)
    if im.mode.startswith("I"):
        im = Image.fromarray((np.asarray(im, np.float32) / 257).astype("uint8"))
    im = im.convert("RGB").resize((size, size), Image.LANCZOS)
    im.save(os.path.join(OUT, name), quality=90, subsampling=0)
    print("%-20s mean Color(%.3f, %.3f, %.3f)" % (name, *(np.asarray(im, np.float32) / 255).mean((0, 1))))


a = read_hdr(os.path.join(SRC, "winter_lake_01", "winter_lake_01.hdr"))
k = a.shape[0] // 512
a = a[:512 * k, :1024 * k].reshape(512, k, 1024, k, 3).mean((1, 3))
at = np.unravel_index(np.argmax(a.sum(2)), a.shape[:2])
print("sky: mean light", a[:250].mean((0, 1)), "ground", a[262:].mean((0, 1)), "brightest at row %d column %d" % at, a[at])
write_hdr(np.minimum(a, 30.0), os.path.join(OUT, "lake.hdr"))
put(os.path.join(SRC, "Ice003", "Ice003_2K-JPG_Color.jpg"), "ice_col.jpg", 2048)
put(os.path.join(SRC, "Ice003", "Ice003_2K-JPG_NormalGL.jpg"), "ice_nrm.jpg", 1024)
put(os.path.join(SRC, "Snow010A", "Snow010A_2K-JPG_NormalGL.jpg"), "snow_nrm.jpg", 1024)
put(os.path.join(SRC, "snow_02", "nrm.jpg"), "snow_worn_nrm.jpg", 1024)
for ext in ("col", "nrm", "rgh"):
    put(os.path.join(SRC, "coated_pine", ext + ".jpg"), "pine_%s.jpg" % ext, 512)
    shutil.copy(os.path.join(ROOT, "tinplate/art/textures/iron_%s.jpg" % ext), OUT)
shutil.copy(os.path.join(ROOT, "nightbite/art/textures/detail.jpg"), OUT)
# clouds for the shaders, evenly spread from 0 to 1: grain, middling, large
rng, N = np.random.default_rng(17), 1024
fx, fy = np.meshgrid(np.fft.fftfreq(N) * N, np.fft.fftfreq(N) * N)
fr = np.hypot(fx, fy)
fr[0, 0] = 1
layers = []
for lo, slope in ((60, 1.0), (7, 1.55), (2.5, 1.75)):
    a = np.fft.ifft2(np.fft.fft2(rng.standard_normal((N, N))) * np.where(fr < lo, (fr / lo) ** 3, 1) * np.maximum(fr, lo) ** -slope).real
    rank = np.empty(N * N)
    rank[np.argsort(a.ravel())] = np.linspace(0, 1, N * N)
    layers.append(rank.reshape(N, N))
Image.fromarray((np.dstack(layers) * 255).astype("uint8")).save(os.path.join(OUT, "clouds.png"))
shutil.copy(os.path.join(ROOT, "whisker/art/textures/strands.png"), OUT)
for f in ("boughs_col.webp", "boughs_nrm.jpg", "bark_col.jpg"):
    shutil.copy(os.path.join(ROOT, "frostpeak/art/textures", f), OUT)
for f in "abcd":
    shutil.copy(os.path.join(ROOT, "frostpeak/art/models/spruce_%s.glb" % f), os.path.join(OUT, "../models"))
for f in glob.glob(os.path.join(OUT, "scan_*.jpg")) + glob.glob(os.path.join(OUT, "crab_*.jpg")):
    im = Image.open(f)
    im.load()
    im.convert("RGB").save(f, quality=90, subsampling=0)
