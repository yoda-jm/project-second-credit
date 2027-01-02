#!/usr/bin/env python3
"""Neon Knuckles' photographic textures: packs CC0 scans (Poly Haven, and what other games of the project already hold) into
godot/games/knuckles/art/textures/. Also saves again the pictures Blender wrote (tools/blender/knuckles_scans.py), which
Godot cannot read. Deterministic. Sources: the textures' README.
Usage: tools/art_knuckles_textures.py <downloads: <asset>_{col,nrm,rgh}.jpg and the .hdr beside them>
"""
import glob, os, shutil, sys
import numpy as np
from PIL import Image

SRC = sys.argv[1]
HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, "..", "godot", "games")
OUT = os.path.join(ROOT, "knuckles/art/textures")
os.makedirs(OUT, exist_ok=True)
text = open(os.path.join(HERE, "art_prism_textures.py")).read()      # its readers of HDR pictures, not its pictures
exec(text[text.index("def read_hdr"):text.index("\na = read_hdr")])
LIN = lambda a: np.where(a < 0.04045, a / 12.92, ((a + 0.055) / 1.055) ** 2.4)

for name, asset, size in (("asphalt", "asphalt_02", 2048), ("pavement", "concrete_pavement_02", 1024), ("brick", "red_brick", 1024), ("brickdark", "dark_brick_wall", 1024),
                          ("container", "container_side", 1024), ("denim", "denim_fabric", 1024), ("gravel", "tarred_gravel", 1024)):
    for ext in ("col", "nrm", "rgh"):
        s = size if ext != "rgh" else size // 2
        im = Image.open(os.path.join(SRC, "%s_%s.jpg" % (asset, ext))).convert("RGB").resize((s, s), Image.LANCZOS)
        im.save(os.path.join(OUT, "%s_%s.jpg" % (name, ext)), quality=88, subsampling=0)
        if ext == "col": print('"%s": Color(%.3f, %.3f, %.3f)' % (name, *(np.asarray(im, np.float32) / 255).mean((0, 1))))
for game, names in (("fourtorches", ["%s_%s.jpg" % (c, e) for c in ("burlap", "leather", "iron", "plank") for e in ("col", "nrm", "rgh")] + ["detail.jpg"]),
                    ("brassflow", ["paint_%s.jpg" % e for e in ("col", "nrm", "rgh")] + ["paint_chip.jpg"]), ("frostpeak", ["%s_%s.jpg" % (c, e) for c in ("concrete", "pier") for e in ("col", "nrm", "rgh")]),
                    ("ingot", ["skin.jpg", "clouds.png"])):
    for n in names:
        shutil.copy(os.path.join(ROOT, game, "art/textures", n), OUT)
a = read_hdr(os.path.join(SRC, "..", "shanghai_bund.hdr"))
print("city: mean light", a.mean((0, 1)), "brightest", a.max(), a.shape)
write_hdr(np.minimum(a, 30.0), os.path.join(OUT, "city.hdr"))
for f in glob.glob(os.path.join(OUT, "scan_*.jpg")):
    Image.open(f).convert("RGB").save(f, quality=87, subsampling=0)
a = read_hdr(os.path.join(SRC, "..", "bund4k.hdr"))                  # (4k) the lit town across the river, for the docks and the roofs
h, w = a.shape[:2]
a = a[int(h * 0.34):int(h * 0.525), int(w * 0.36):int(w * 0.84)][:325, 985:1860] * 0.9      # no landmark, nobody on the promenade
k = a[205:250, 1318 - 985:1365 - 985]; k[:] = k.mean((0, 1)) * np.array([1.0, 0.5, 0.35])       # an advertiser's sign, painted out
a = a / (1 + a * 0.30)
Image.fromarray((np.clip(a, 0, 1) ** (1 / 2.2) * 255).astype("uint8")).save(os.path.join(OUT, "skyline.jpg"), quality=92, subsampling=0)
