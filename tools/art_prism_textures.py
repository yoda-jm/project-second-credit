#!/usr/bin/env python3
"""Prism Breaker's photographic textures: packs CC0 scans (Poly Haven, ambientCG) into godot/games/prism/art/textures/: three
stones for the field, the bench it stands on, walnut for the tray, brushed metal, and the room (HDR, 1k). Deterministic.
Also saves again the pictures Blender wrote, which Godot cannot read. Sources: the textures' README.
Usage: tools/art_prism_textures.py <downloads>
"""
import glob, os, shutil, sys
import numpy as np
from PIL import Image

SRC = sys.argv[1]
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "godot", "games")
OUT = os.path.join(ROOT, "prism/art/textures")
os.makedirs(OUT, exist_ok=True)
STONE = {"carrara": "Marble001", "rose": "Marble020", "travertine": "Travertine009"}
SCANS = {"bench": ("wood_table_worn", 2048), "walnut": ("natural_walnut_veneer", 1024)}


def put(path, name, size):
    im = Image.open(path)
    if im.mode.startswith("I"):
        im = Image.fromarray((np.asarray(im, np.float32) / 257).astype("uint8"))
    im = im.convert("RGB").resize((size, size), Image.LANCZOS)
    im.save(os.path.join(OUT, name), quality=90, subsampling=0)
    print("%-20s mean Color(%.3f, %.3f, %.3f)" % (name, *(np.asarray(im, np.float32) / 255).mean((0, 1))))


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


a = read_hdr(os.path.join(SRC, "artist_workshop", "artist_workshop.hdr"))
k = a.shape[0] // 512
a = a[:512 * k, :1024 * k].reshape(512, k, 1024, k, 3).mean((1, 3))
low = np.clip((np.arange(512) - 262) / 60.0, 0, 1)[:, None, None]      # under the horizon: the sunlit bench, not the workshop's floor
a = a * (1 - low) + np.array([0.62, 0.52, 0.42]) * low
write_hdr(np.minimum(a, 40.0), os.path.join(OUT, "room.hdr"))
print("room: mean light", a.mean((0, 1)), "brightest at", np.unravel_index(np.argmax(a.sum(2)), a.shape[:2]))
for name, a in STONE.items():
    put(os.path.join(SRC, a, a + "_2K-JPG_Color.jpg"), name + "_col.jpg", 2048)
    put(os.path.join(SRC, a, a + "_2K-JPG_Roughness.jpg"), name + "_rgh.jpg", 1024)
for name, (a, size) in SCANS.items():
    for ext in ("col", "nrm", "rgh"):
        put(os.path.join(SRC, a, ext + ".jpg"), "%s_%s.jpg" % (name, ext), size if ext != "rgh" else size // 2)
shutil.copy(os.path.join(ROOT, "nightbite/art/textures/detail.jpg"), OUT)
shutil.copy(os.path.join(ROOT, "tinplate/art/textures/paint_chip.jpg"), OUT)
for k in ("col", "nrm", "rgh"):
    shutil.copy(os.path.join(ROOT, "tinplate/art/textures/iron_%s.jpg" % k), OUT)
for f in glob.glob(os.path.join(OUT, "scan_*.jpg")) + glob.glob(os.path.join(OUT, "mask_*.jpg")):
    im = Image.open(f)
    im.load()
    im.convert("RGB").save(f, quality=90, subsampling=0)
