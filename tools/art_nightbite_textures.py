#!/usr/bin/env python3
"""Nightbite's photographic textures: packs CC0 scans (Poly Haven) into godot/games/nightbite/art/textures/: the brick wall, the
painted sheet of the sign (its colour taken out, the rust kept, so that each maze can have its own paint), and the street at
night that stands behind the player (HDR, 1k). Also saves again the pictures Blender wrote, which Godot cannot read.
Deterministic. Sources: the textures' README.   Usage: tools/art_nightbite_textures.py <downloads>
"""
import glob, os, shutil, sys
import numpy as np
from PIL import Image, ImageFilter

SRC = sys.argv[1]
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "godot", "games")
OUT = os.path.join(ROOT, "nightbite/art/textures")
os.makedirs(OUT, exist_ok=True)

for name, asset in {"brick": "red_brick_03", "sheet": "green_metal_rust"}.items():
    for ext in ("col", "nrm") if name == "sheet" else ("col", "nrm", "rgh"):
        im = Image.open(os.path.join(SRC, asset, ext + ".jpg"))
        if im.mode.startswith("I"):
            im = Image.fromarray((np.asarray(im, np.float32) / 257).astype("uint8"))
        im = im.convert("RGB").resize((1024 if ext == "rgh" else 2048,) * 2, Image.LANCZOS)
        if name == "sheet" and ext == "col":                # paint: a grey around 0.5; rust: how far it leaves the paint's green
            a = np.asarray(im, np.float32) / 255
            lum = a @ np.array([0.3, 0.55, 0.15])
            soft = np.asarray(im.filter(ImageFilter.GaussianBlur(5)), np.float32) / 255          # the scan's colour is coarse: smooth it, keep the brightness fine
            a = soft * (a.mean(2) / soft.mean(2).clip(0.02))[..., None]
            warm = np.clip((a[..., 0] - a[..., 1] * 0.86) / 0.12, 0, 1)
            grey = np.clip(lum / np.median(lum) * 0.5, 0, 1)
            im = Image.fromarray((np.dstack([grey, warm, np.clip(a[..., 0], 0, 1)]) * 255).astype(np.uint8))
        im.save(os.path.join(OUT, "%s_%s.jpg" % (name, ext)), quality=90, subsampling=0)
shutil.copy(os.path.join(SRC, "cobblestone_street_night", "cobblestone_street_night.hdr"), os.path.join(OUT, "street.hdr"))
for k in ("iron_col.jpg", "iron_nrm.jpg", "iron_rgh.jpg", "detail.jpg"):
    shutil.copy(os.path.join(ROOT, "tinplate/art/textures", k), OUT)
for f in glob.glob(os.path.join(OUT, "scan_*.jpg")) + glob.glob(os.path.join(OUT, "mask_*.jpg")):
    im = Image.open(f)
    im.load()
    im.convert("RGB").save(f, quality=90, subsampling=0)
