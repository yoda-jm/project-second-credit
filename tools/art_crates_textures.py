#!/usr/bin/env python3
"""Crate Keeper's photographic textures: packs CC0 scans (Poly Haven, ambientCG) into godot/games/crates/art/textures/
and draws our own laid rope. Deterministic. Needs Pillow and numpy.
Usage: tools/art_crates_textures.py <folder of Poly Haven downloads> <folder of unpacked ambientCG downloads>
(list and sources: the textures' README)
"""
import math, os, sys
import numpy as np
from PIL import Image, ImageChops, ImageFilter

PH, ACG = sys.argv[1:3]
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "godot", "games/crates/art/textures")
os.makedirs(OUT, exist_ok=True)


def save(im, name, q=90, size=None):
    im = im.convert("RGB")
    if size and im.size != (size, size):
        im = im.resize((size, size), Image.LANCZOS)
    im.save(os.path.join(OUT, name), quality=q, subsampling=0)


for name, asset, size in (("plank", "raw_plank_wall", 2048), ("floor", "old_wooden_floor_02", 2048), ("brick", "large_red_bricks", 1024),
                          ("cobble", "cobblestone_floor_08", 2048), ("concrete", "concrete_floor_worn_001", 1024),
                          ("burlap", "hessian_230", 1024), ("rust", "rust_coarse_01", 1024)):
    for kind, ext in (("diff", "col"), ("nor_gl", "nrm"), ("rough", "rgh")):
        save(Image.open(os.path.join(PH, f"{asset}_{kind}.jpg")), f"{name}_{ext}.jpg", 88, size if ext != "rgh" else 1024)


def acg(name, kind):
    return Image.open(os.path.join(ACG, name, f"{name}_1K-JPG_{kind}.jpg"))


for name, asset in (("iron", "Metal046A"), ("paint", "PaintedMetal002"), ("leather", "Leather030")):
    for kind, ext in (("Color", "col"), ("NormalGL", "nrm"), ("Roughness", "rgh")):
        save(acg(asset, kind), f"{name}_{ext}.jpg", 90, 1024)
save(acg("PaintedMetal002", "Metalness").convert("L"), "paint_chip.jpg", 90, 1024)
s = ImageChops.lighter(acg("Scratches003", "Opacity").convert("L"), acg("Scratches005", "Opacity").convert("L"))
f = [im.convert("L").resize((1024, 1024)) for im in (s, acg("Fingerprints002", "Roughness"), acg("Smear002", "Roughness"))]
save(Image.merge("RGB", f), "detail.jpg", 92)


def rope(n=512):
    """Three-strand laid rope: U along (one tile = one lay of a strand), V round it. Height -> normal, colour from depth."""
    rng = np.random.default_rng(3)
    v, u = np.mgrid[0:n, 0:n] / n
    ph = (u + v) * 3 % 1.0                                  # across one strand, 0..1
    h = np.sqrt(np.clip(1 - (2 * ph - 1) ** 2, 0, 1))       # round strands
    fib = np.zeros((n, n))
    for k in range(3):                                      # yarns twisted the other way inside each strand
        g = np.asarray(Image.fromarray((rng.random((n, 32 << k)) * 255).astype("uint8")).resize((n, n), Image.BICUBIC), float) / 255
        idx = ((u * n * 0.5 - ph * n * 0.34).astype(int)) % n
        fib += g[(v * n).astype(int), idx] / 3
    yarn = 0.5 + 0.5 * np.cos((u * 2 - ph * 1.1) * 2 * math.pi * 9)
    h2 = h + 0.11 * yarn * h + 0.12 * (fib - 0.5)
    dy, dx = np.gradient(h2)
    k = n * 0.03
    nn = np.dstack([-dx * k, dy * k, np.ones_like(h2)])
    nn /= np.linalg.norm(nn, axis=2, keepdims=True)
    save(Image.fromarray(((nn * 0.5 + 0.5) * 255).astype("uint8")), "rope_nrm.jpg", 93)
    a = (0.3 + 0.7 * h ** 0.8) * (0.72 + 0.35 * fib + 0.12 * yarn)
    col = np.clip(np.dstack([a * 0.70, a * 0.57, a * 0.38]), 0, 1)
    save(Image.fromarray((col * 255).astype("uint8")), "rope_col.jpg", 92)
    save(Image.fromarray((np.clip(0.95 - 0.25 * h * yarn, 0, 1) * 255).astype("uint8")), "rope_rgh.jpg", 90)


rope()
for f in sorted(os.listdir(OUT)):
    if f.endswith("_col.jpg"):
        a = np.asarray(Image.open(os.path.join(OUT, f)).convert("RGB"), float).reshape(-1, 3).mean(0) / 255
        print(f, a.round(3))
