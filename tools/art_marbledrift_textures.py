#!/usr/bin/env python3
"""Marble Drift's photographic textures: packs CC0 scans (Poly Haven, ambientCG) into godot/games/marbledrift/art/textures/:
the veneers of the course, cork, the ground of each place, and the photographed surroundings (HDR, 1k). Deterministic.
Prints where the brightest light of each place stands, for view3d/drift_place.gd. Sources: the textures' README.
Usage: tools/art_marbledrift_textures.py <downloads: a folder per asset with col.jpg nrm.jpg rgh.jpg or <name>.hdr>
"""
import glob, os, shutil, sys
import numpy as np
from PIL import Image

SRC = sys.argv[1]
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "godot", "games")
OUT = os.path.join(ROOT, "marbledrift/art/textures")
os.makedirs(OUT, exist_ok=True)

SCANS = {"maple": ("white_maple_veneer", 1024), "walnut": ("natural_walnut_veneer", 1024), "oak": ("oak_veneer_01", 1024), "cork": ("Cork003", 1024),
         "bench": ("wood_floor_worn", 2048), "parquet": ("herringbone_parquet", 2048), "stone": ("stone_floor", 2048), "bar": ("wood_table_001", 1024),
         "plate": ("metal_plate_02", 2048), "snow": ("snow_02", 2048), "felt": ("velour_velvet", 512)}
HDRS = {"workshop": "carpentry_shop_01", "salon": "lythwood_room", "garden": "garden_nook", "bar": "warm_bar", "foundry": "machine_shop_02", "winter": "snowy_park_01"}


def save(im, name, q=90):
    im.convert("RGB").save(os.path.join(OUT, name), quality=q, subsampling=0)


for name, (asset, size) in SCANS.items():
    for ext in ("col", "nrm", "rgh"):
        p = os.path.join(SRC, asset, ext + ".jpg")
        im = Image.open(p)
        if im.mode.startswith("I"):
            im = Image.fromarray((np.asarray(im, np.float32) / 257).astype("uint8"))
        s = size if ext != "rgh" else size // 2
        im = im.convert("RGB").resize((s, s), Image.LANCZOS)
        save(im, "%s_%s.jpg" % (name, ext), 88)
        if ext == "col":
            m = (np.asarray(im, np.float32) / 255).mean((0, 1))
            print("%-8s mean Color(%.3f, %.3f, %.3f)" % (name, *m))


def read_hdr(f):
    b = open(f, "rb").read()
    i = b.index(b"\n\n") + 2
    j = b.index(b"\n", i)
    d = b[i:j].split()
    h, w = int(d[1]), int(d[3])
    p, q = b[j + 1:], 0
    out = np.zeros((h, w, 4), np.uint8)
    for y in range(h):
        q += 4
        for c in range(4):
            x = 0
            while x < w:
                n = p[q]
                q += 1
                if n > 128:
                    out[y, x:x + n - 128, c] = p[q]
                    q += 1
                    x += n - 128
                else:
                    out[y, x:x + n, c] = np.frombuffer(p[q:q + n], np.uint8)
                    q += n
                    x += n
    return out[..., :3] * np.ldexp(1.0, out[..., 3].astype(int) - 136)[..., None]


def write_hdr(a, f):
    h, w = a.shape[:2]
    m = a.max(2)
    e = np.where(m > 1e-9, np.ceil(np.log2(np.maximum(m, 1e-9))), -128).astype(int)
    v = np.clip(a * np.ldexp(256.0, -e)[..., None], 0, 255).astype(np.uint8)
    px = np.dstack([v, np.where(m > 1e-9, e + 128, 0).astype(np.uint8)])
    with open(f, "wb") as o:
        o.write(b"#?RADIANCE\nFORMAT=32-bit_rle_rgbe\n\n-Y %d +X %d\n" % (h, w))
        for y in range(h):
            o.write(bytes((2, 2, w >> 8, w & 255)))
            for c in range(4):
                row = px[y, :, c]
                for x in range(0, w, 128):
                    s = row[x:x + 128]
                    o.write(bytes((len(s),)) + s.tobytes())


for name, asset in HDRS.items():
    a = read_hdr(os.path.join(SRC, asset, asset + ".hdr"))
    k = a.shape[0] // 512
    a = a[:512 * k, :1024 * k].reshape(512, k, 1024, k, 3).mean((1, 3))
    if name == "bar":                                          # the camera's white balance, half way to neutral
        a = a * 0.45 + (a @ np.array([0.3, 0.55, 0.15]))[..., None] * np.array([1.1, 0.95, 0.8]) * 0.55
    lum = a @ np.array([0.3, 0.55, 0.15])
    top = lum[:250]
    y, x = np.unravel_index(np.argmax(top + np.random.RandomState(0).rand(*top.shape) * 1e-6), top.shape)
    lat = np.cos((np.arange(512) + 0.5) / 512 * np.pi - np.pi / 2)[:, None]
    mean = (a * lat[..., None]).sum((0, 1)) / (lat.sum() * 1024)
    print("%-9s brightest %.0f at azimuth %.0f, elevation %.0f; mean light (%.2f, %.2f, %.2f)" % (name, lum.max(), x / 1024 * 360, 90 - y / 512 * 180, *mean))
    write_hdr(np.minimum(a, 60.0), os.path.join(OUT, name + ".hdr"))     # the lights of the scene bring the rest

for n in ("detail.jpg", "paint_chip.jpg"):
    shutil.copy(os.path.join(ROOT, "tinplate/art/textures", n), OUT)
for k in ("col", "nrm", "rgh"):                            # brushed metal: Tinplate Turbo's iron
    shutil.copy(os.path.join(ROOT, "tinplate/art/textures/iron_%s.jpg" % k), OUT)
for p in glob.glob(os.path.join(OUT, "scan_*.jpg")) + glob.glob(os.path.join(OUT, "mask_*.jpg")):      # Blender's JPEGs are written in a way Godot does not read
    Image.open(p).convert("RGB").save(p, quality=88, subsampling=0)
