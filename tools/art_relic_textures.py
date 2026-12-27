#!/usr/bin/env python3
"""Relic Run's photographic textures: packs CC0 scans (Poly Haven, ambientCG) into godot/games/relic/art/textures/, with
the pictures of the scanned plants, rocks and props (leaves: colour and cut-out in one .png). Deterministic.
Usage: tools/art_relic_textures.py <Poly Haven downloads> <Crate Keeper's Poly Haven downloads> <ambientCG downloads>
Our own rope is drawn by tools/art_crates_textures.py. List and sources: the textures' README.
"""
import os, sys, shutil
import numpy as np
from PIL import Image, ImageChops, ImageFilter

PH, PH2, ACG = sys.argv[1:4]
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "godot", "games")
OUT = os.path.join(ROOT, "relic/art/textures")
os.makedirs(OUT, exist_ok=True)


def save(im, name, q=90, size=None):
    im = im.convert("RGB")
    if size and im.size != (size, size):
        im = im.resize((size, size), Image.LANCZOS)
    im.save(os.path.join(OUT, name), quality=q, subsampling=0)


def upright(im):
    """A normal map without its overall lean: under a raking light even a slight one makes a turned block dark."""
    a = np.asarray(im.convert("RGB"), np.float32) / 127.5 - 1
    a[:, :, :2] -= a[:, :, :2].mean((0, 1))
    a /= np.linalg.norm(a, axis=2, keepdims=True)
    return Image.fromarray(((a + 1) * 127.5).clip(0, 255).astype("uint8"))


for folder, name, asset, size in ((PH, "wall", "medieval_blocks_05", 2048), (PH, "stone", "sandstone_cracks", 2048), (PH, "rock", "worn_rock_natural_01", 1024),
                                  (PH, "ground", "brown_mud_leaves_01", 2048), (PH2, "plank", "raw_plank_wall", 1024),
                                  (PH2, "burlap", "hessian_230", 1024), (PH2, "rust", "rust_coarse_01", 1024)):
    for kind, ext in (("diff", "col"), ("nor_gl", "nrm"), ("rough", "rgh")):
        im = Image.open(os.path.join(folder, f"{asset}_{kind}.jpg"))
        save(upright(im) if ext == "nrm" else im, f"{name}_{ext}.jpg", 88, size if ext != "rgh" else 1024)


def acg(name, kind):
    return Image.open(os.path.join(ACG, name, f"{name}_1K-JPG_{kind}.jpg"))


for name, asset in (("iron", "Metal046A"), ("leather", "Leather030")):
    for kind, ext in (("Color", "col"), ("NormalGL", "nrm"), ("Roughness", "rgh")):
        save(acg(asset, kind), f"{name}_{ext}.jpg", 90, 512)
h = np.asarray(Image.open(os.path.join(PH, "medieval_blocks_05_disp.png")).convert("I"), np.float32)          # the wall's relief
lo, hi = np.percentile(h, 2), np.percentile(h, 98)
save(Image.fromarray(((h - lo) / (hi - lo) * 255).clip(0, 255).astype("uint8")).filter(ImageFilter.GaussianBlur(3)), "wall_height.jpg", 95, 512)
s = ImageChops.lighter(acg("Scratches003", "Opacity").convert("L"), acg("Scratches005", "Opacity").convert("L"))
f = [im.convert("L").resize((1024, 1024)) for im in (s, acg("Fingerprints002", "Roughness"), acg("Smear002", "Roughness"))]
save(Image.merge("RGB", f), "detail.jpg", 92)
for ext in ("col", "nrm", "rgh"):
    shutil.copy(os.path.join(ROOT, f"crates/art/textures/rope_{ext}.jpg"), OUT)


def part(asset, kind):
    return Image.open(os.path.join(PH, "models", asset, "textures", f"{asset}_{kind}_1k.jpg")).convert("RGB")


for asset in ("fern_02", "calathea_orbifolia_01"):                    # leaves
    n = asset.split("_")[0]
    im = part(asset, "diff")
    a = Image.open(os.path.join(PH, asset + "_alpha.png")).convert("L").resize(im.size)
    im.putalpha(a)
    im.save(os.path.join(OUT, f"leaf_{n}.png"))
    save(part(asset, "nor_gl"), f"leaf_{n}_nrm.jpg", 90, 512)
for asset, n in (("rock_moss_set_02", "mossrock"), ("ammo_box", "tin"), ("old_military_crate", "crate"), ("brass_vase_03", "vase")):
    save(part(asset, "diff"), f"scan_{n}_col.jpg", 90)
    save(part(asset, "nor_gl"), f"scan_{n}_nrm.jpg", 90)
    if n != "mossrock":
        save(part(asset, "arm"), f"scan_{n}_orm.jpg", 90, 512)
shutil.copy(os.path.join(PH, "cellar.hdr"), os.path.join(OUT, "cellar.hdr"))
for f in sorted(os.listdir(OUT)):
    if f.endswith("_col.jpg") and not f.startswith("scan_"):
        a = np.asarray(Image.open(os.path.join(OUT, f)).convert("RGB"), float).reshape(-1, 3).mean(0) / 255
        print(f, a.round(3))

# what is seen through the way out: a piece of Poly Haven's "mossy_forest" panorama
Image.MAX_IMAGE_PIXELS = None
f = Image.open(os.path.join(PH, "forest.jpg")).convert("RGB")
save(f.crop((4300, 700, 6348, 2748)), "jungle.jpg", 88, 1024)
