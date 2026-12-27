#!/usr/bin/env python3
"""Bastion Coast's photographic textures: packs CC0 scans (Poly Haven) into godot/games/bastion/art/textures/ and takes the
surfaces it shares with the other photographic games from their folders. Deterministic.
Usage: tools/art_bastion_textures.py <Poly Haven downloads>. List and sources: the textures' README.
"""
import glob, os, shutil, sys
import numpy as np
from PIL import Image

PH = sys.argv[1]
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "godot", "games")
OUT = os.path.join(ROOT, "bastion/art/textures")
os.makedirs(OUT, exist_ok=True)


def save(im, name, size=None, q=90):
    im = im.convert("RGB")
    if size and im.size != (size, size):
        im = im.resize((size, size), Image.LANCZOS)
    im.save(os.path.join(OUT, name), quality=q, subsampling=0)


def upright(im):
    a = np.asarray(im.convert("RGB"), np.float32)
    a[..., :2] -= a[..., :2].mean((0, 1)) - 127.5
    return Image.fromarray(a.clip(0, 255).astype("uint8"))


for name, asset, size in (("grass", "aerial_grass_rock", 2048), ("rock", "aerial_rocks_02", 2048), ("sand", "coast_sand_01", 1024),
                          ("court", "monastery_stone_floor", 1024), ("ashlar", "medieval_blocks_05", 1024), ("stone", "worn_rock_natural_01", 1024),
                          ("table", "wood_table_worn", 2048)):
    f = lambda m: Image.open(os.path.join(PH, "%s_%s.jpg" % (asset, m)))
    d = f("diff").convert("RGB")
    save(d, name + "_col.jpg", size)
    save(upright(f("nor_gl")), name + "_nrm.jpg", 1024)
    save(f("rough").convert("L"), name + "_rgh.jpg", 512)
    print(name, (np.asarray(d.resize((64, 64)), np.float32).mean((0, 1)) / 255).round(3))

T = "tinplate/art/textures/"
for f in ["%s_%s.jpg" % (s, m) for s in ("plank", "iron", "burlap", "paint") for m in ("col", "nrm", "rgh")] + [
        "detail.jpg", "paint_chip.jpg", "cloud.jpg", "workshop.hdr", "leaf_tree_broad.png", "leaf_tree_fir.png", "bark_col.jpg", "bark_nrm.jpg",
        "scan_boulder_a_col.jpg", "scan_boulder_a_nrm.jpg", "scan_boulder_b_col.jpg", "scan_boulder_b_nrm.jpg"]:
    shutil.copy(os.path.join(ROOT, T, f), OUT)
Image.open(os.path.join(ROOT, "..", "core/art/textures/water/normal.png")).convert("RGB").save(os.path.join(OUT, "waves_nrm.jpg"), quality=93)  # as a mipmapped texture
for f in ("tree_broad", "tree_fir", "boulder_a", "boulder_b"):
    shutil.copy(os.path.join(ROOT, "tinplate/art/models", f + ".glb"), os.path.join(ROOT, "bastion/art/models"))
