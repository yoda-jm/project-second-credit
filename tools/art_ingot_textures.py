#!/usr/bin/env python3
"""Ingot Run's photographic textures: packs CC0 scans (Poly Haven, and what other games of the project already hold) into
godot/games/ingot/art/textures/. Also saves again the pictures Blender wrote (tools/blender/ingot_scans.py), which Godot
cannot read. Deterministic. Sources: the textures' README.
Usage: tools/art_ingot_textures.py <downloads: a folder per Poly Haven asset>
"""
import glob, os, shutil, sys
import numpy as np
from PIL import Image

SRC = sys.argv[1]
HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, "..", "godot", "games")
OUT = os.path.join(ROOT, "ingot/art/textures")
os.makedirs(OUT, exist_ok=True)
text = open(os.path.join(HERE, "art_prism_textures.py")).read()      # its readers of HDR pictures, not its pictures
exec(text[text.index("def read_hdr"):text.index("\na = read_hdr")])


def put(path, name, size):
    im = Image.open(path)
    if im.mode.startswith("I"):
        im = Image.fromarray((np.asarray(im, np.float32) / 257).astype("uint8"))
    im = im.convert("RGB").resize((size, size), Image.LANCZOS)
    im.save(os.path.join(OUT, name), quality=89, subsampling=0)
    a = (np.asarray(im, np.float32) / 255).mean((0, 1))
    print("%-20s mean Color(%.3f, %.3f, %.3f)" % (name, *a))


for name, asset, size in (("plaster", "rough_plaster_broken", 2048), ("wall", "wall_bricks_plaster", 2048), ("masonry", "factory_brick", 1024), ("concrete", "concrete_wall_006", 1024), ("timber", "weathered_planks", 1024)):
    for ext in ("col", "nrm", "rgh"):
        put(os.path.join(SRC, asset, ext + ".jpg"), "%s_%s.jpg" % (name, ext), size if ext != "rgh" else size // 2)
put(os.path.join(SRC, "fabric_pattern_05", "nrm.jpg"), "cloth_wool_nrm.jpg", 512)
a = read_hdr(os.path.join(SRC, "bank_vault", "bank_vault.hdr"))
k = a.shape[0] // 512
a = a[:512 * k, :1024 * k].reshape(512, k, 1024, k, 3).mean((1, 3))
print("vault: mean light", a.mean((0, 1)), "brightest", a.max())
write_hdr(np.minimum(a, 40.0), os.path.join(OUT, "vault.hdr"))
a = read_hdr(os.path.join(SRC, "golden_bay", "golden_bay.hdr"))      # (4k) a harbour town after sunset: the old side with its church, the blue calmed
h, w = a.shape[:2]
a = a[int(h * 0.12):int(h * 0.535), int(w * 0.632):int(w * 0.846)]
a = a / np.percentile(a, 85)
g = (a * np.array([0.3, 0.5, 0.2])).sum(2, keepdims=True)
a = (g + (a - g) * 0.62) * np.array([1.05, 0.92, 0.90]) * 0.36
a = a / (1 + a * 0.42)
Image.fromarray((np.clip(a, 0, 1) ** (1 / 2.2) * 255).astype("uint8")).resize((876, 850), Image.LANCZOS).save(os.path.join(OUT, "night.jpg"), quality=92, subsampling=0)
for game, names in (("glimmerdeep", ["brick_col.jpg", "brick_nrm.jpg", "brick_rgh.jpg", "skin.jpg"] + ["cloth_%s_%s.jpg" % (c, e) for c in ("denim", "linen", "leather") for e in ("col", "nrm")]),
                    ("brassflow", ["%s_%s.jpg" % (c, e) for c in ("brass", "steel", "paint") for e in ("col", "nrm", "rgh")] + ["paint_chip.jpg", "detail.jpg"]),
                    ("tinplate", ["iron_%s.jpg" % e for e in ("col", "nrm", "rgh")]), ("slipfloe", ["clouds.png"])):
    for n in names:
        shutil.copy(os.path.join(ROOT, game, "art/textures", n), OUT)
for f in glob.glob(os.path.join(OUT, "scan_*.jpg")):
    Image.open(f).convert("RGB").save(f, quality=89, subsampling=0)
