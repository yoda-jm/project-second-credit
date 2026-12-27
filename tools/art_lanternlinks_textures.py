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
