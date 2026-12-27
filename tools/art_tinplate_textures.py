#!/usr/bin/env python3
"""Tinplate Turbo's photographic textures: packs CC0 scans (Poly Haven) into godot/games/tinplate/art/textures/ and takes
the surfaces it shares with Crate Keeper and Lantern Links from there. Deterministic.
Usage: tools/art_tinplate_textures.py <Poly Haven downloads>. List and sources: the textures' README.
"""
import os, shutil, sys
import numpy as np
from PIL import Image

PH = sys.argv[1]
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "godot", "games")
OUT = os.path.join(ROOT, "tinplate/art/textures")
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


for name, asset, size in (("grass", "leafy_grass", 2048), ("sand", "red_sand", 1024), ("snow", "snow_02", 1024), ("pier", "weathered_brown_planks", 2048),
                          ("cobble", "cobblestone_floor_04", 2048), ("leaves", "forest_leaves_02", 2048), ("road", "asphalt_02", 2048),
                          ("gravel", "gravel_floor_02", 1024), ("table", "wood_table_worn", 2048)):
    f = lambda m: Image.open(os.path.join(PH, "%s_%s.jpg" % (asset, m)))
    d = f("diff").convert("RGB")
    if name == "snow":                                   # its dirty marks would be the size of the cars
        a = np.asarray(d, np.float32)
        m = a.mean((0, 1))
        d = Image.fromarray((np.maximum(a, m * 0.9) * 0.5 + m * 0.5).clip(0, 255).astype("uint8"))
    save(d, name + "_col.jpg", size)
    save(upright(f("nor_gl")), name + "_nrm.jpg", 1024)
    save(f("rough").convert("L"), name + "_rgh.jpg", 512)
    print(name, (np.asarray(d.resize((64, 64)), np.float32).mean((0, 1)) / 255).round(3))

for f in ("plank", "iron", "leather", "burlap", "paint", "rust"):
    for m in ("col", "nrm", "rgh"):
        shutil.copy(os.path.join(ROOT, "crates/art/textures", "%s_%s.jpg" % (f, m)), OUT)
for p in ("crates/art/textures/detail.jpg", "crates/art/textures/paint_chip.jpg", "lanternlinks/art/textures/cloud.jpg"):
    shutil.copy(os.path.join(ROOT, p), OUT)
shutil.copy(os.path.join(PH, "artist_workshop.hdr"), os.path.join(OUT, "workshop.hdr"))
for asset, name in (("rock_09", "boulder_a"), ("namaqualand_boulder_02", "boulder_b")):
    t = os.path.join(PH, "models", asset, "textures", asset)
    save(Image.open(t + "_diff_1k.jpg"), "scan_%s_col.jpg" % name, 512)
    save(Image.open(t + "_nor_gl_1k.jpg"), "scan_%s_nrm.jpg" % name, 512)
for asset, name in (("island_tree_02", "bark"),):
    t = os.path.join(ROOT, "lanternlinks/art/textures/bark")
    shutil.copy(t + "_col.jpg", OUT); shutil.copy(t + "_nrm.jpg", OUT)

# racing numbers, stencilled in black and worn (Kenney Future Narrow, CC0, from core/fonts)
from PIL import ImageDraw, ImageFont
font = ImageFont.truetype(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "godot/core/fonts/kenney_future_narrow.ttf"), 210)
chip = np.asarray(Image.open(os.path.join(OUT, "paint_chip.jpg")).convert("L").resize((512, 512)), np.float32)[:256, :256]
for k in "1234":
    a = Image.new("L", (256, 256), 0)
    ImageDraw.Draw(a).text((128, 128), k, font=font, fill=255, anchor="mm")
    a = np.asarray(a, np.float32) * (chip < np.percentile(chip, 97))
    im = np.zeros((256, 256, 4), "uint8"); im[..., :3] = 14; im[..., 3] = (a * 0.93).astype("uint8")
    Image.fromarray(im).save(os.path.join(OUT, "number_%s.png" % k))
