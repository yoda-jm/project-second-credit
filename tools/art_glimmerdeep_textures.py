#!/usr/bin/env python3
"""Glimmerdeep's photographic textures: packs CC0 scans (Poly Haven, ambientCG) into godot/games/glimmerdeep/art/textures/.
The bricks are cut one by one out of a scanned wall and laid in an atlas (4 x 8), so every brick of the game wears the
photograph of a real one. Deterministic. List and sources: the textures' README.
Run it after tools/blender/glimmerdeep_scans.py: it also writes that script's pictures again, in a form Godot reads.
Usage: tools/art_glimmerdeep_textures.py <Poly Haven downloads: folder per asset> <the folder of the brick wall red_brick_03>
"""
import glob, os, shutil, sys
import numpy as np
from PIL import Image, ImageFilter

PH, WALL = sys.argv[1:3]
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "godot", "games")
OUT = os.path.join(ROOT, "glimmerdeep/art/textures")
os.makedirs(OUT, exist_ok=True)


def save(im, name, q=90, size=None):
    im = im.convert("RGB")
    if size and im.size != (size, size):
        im = im.resize((size, size), Image.LANCZOS)
    im.save(os.path.join(OUT, name), quality=q, subsampling=0)


def upright(im):
    """A normal map without its overall lean."""
    a = np.asarray(im.convert("RGB"), np.float32) / 127.5 - 1
    a[:, :, :2] -= a[:, :, :2].mean((0, 1))
    a /= np.linalg.norm(a, axis=2, keepdims=True)
    return Image.fromarray(((a + 1) * 127.5).clip(0, 255).astype("uint8"))


def even(im, r):
    """Takes the broad light and dark patches out of a scan: they would show where it repeats."""
    a = np.asarray(im.convert("RGB"), np.float32)
    w = np.asarray(Image.fromarray(np.tile(a, (3, 3, 1)).astype("uint8")).resize((768, 768)).filter(ImageFilter.GaussianBlur(r)), np.float32)[256:512, 256:512]
    w = np.asarray(Image.fromarray(w.astype("uint8")).resize(im.size, Image.BICUBIC), np.float32)
    return Image.fromarray((a - (w - a.mean((0, 1))) * 0.8).clip(0, 255).astype("uint8"))


for name, asset, size in (("soil", "red_mud_stones", 2048), ("grit", "brown_mud_rocks_01", 1024), ("rock", "rock_face_03", 2048),
                          ("rust", "rusty_metal_04", 1024)):
    for ext in ("col", "nrm", "rgh"):
        im = Image.open(os.path.join(PH, asset, ext + ".jpg"))
        im = upright(im) if ext == "nrm" else even(im, 40) if ext == "col" else im
        save(im, f"{name}_{ext}.jpg", 88, size if ext != "rgh" else 1024)

# the bricks: what the wall's occlusion map shows as raised, one patch each
wall = {k: Image.open(os.path.join(WALL, k + ".jpg")).convert("RGB") for k in ("col", "nrm", "rgh", "ao")}
N = 512
ao = np.asarray(wall["ao"].convert("L").resize((N, N), Image.LANCZOS), np.float32)
raised = np.asarray(Image.fromarray(((ao > 196) * 255).astype("uint8")).filter(ImageFilter.MedianFilter(5)).filter(ImageFilter.MinFilter(3))) > 128
seen = np.zeros((N, N), bool)
found = []
for y0 in range(N):
    for x0 in range(N):
        if not raised[y0, x0] or seen[y0, x0]:
            continue
        stack, pts = [(y0, x0)], []
        seen[y0, x0] = True
        while stack:
            y, x = stack.pop()
            pts.append((y, x))
            for b, a in ((y + 1, x), (y - 1, x), (y, x + 1), (y, x - 1)):
                if 0 <= a < N and 0 <= b < N and raised[b, a] and not seen[b, a]:
                    seen[b, a] = True
                    stack.append((b, a))
        p = np.array(pts)
        lo, hi = np.percentile(p, 3, axis=0), np.percentile(p, 97, axis=0)
        h, w = hi - lo
        if 78 < w < 125 and 17 < h < 36 and lo.min() > 4 and hi.max() < N - 5:
            found.append((len(pts) / (w * h), lo[1], lo[0], hi[1], hi[0]))
found.sort(reverse=True)
print(len(found), "whole bricks")
k = wall["col"].size[0] / N
for ext in ("col", "nrm", "rgh"):
    sheet = Image.new("RGB", (1024, 1024))
    for i in range(32):
        _, x0, y0, x1, y1 = found[i % len(found)]
        cell = wall[ext].crop((int((x0 + 1) * k), int((y0 + 1) * k), int((x1 - 1) * k), int((y1 - 1) * k))).resize((256, 128), Image.LANCZOS)
        sheet.paste(cell, (i % 4 * 256, i // 4 * 128))
    save(sheet, f"brick_{ext}.jpg", 92)

for n in ("detail.jpg",):
    shutil.copy(os.path.join(ROOT, "relic/art/textures", n), OUT)
shutil.copy(os.path.join(ROOT, "tinplate/art/textures/cloud.jpg"), OUT)
for k in ("col", "nrm", "rgh"):                            # timber: Relic Run's planks
    shutil.copy(os.path.join(ROOT, "relic/art/textures/plank_%s.jpg" % k), OUT)
for p in glob.glob(os.path.join(OUT, "scan_*.jpg")):      # Blender's JPEGs are written in a way Godot does not read
    Image.open(p).convert("RGB").save(p, quality=90, subsampling=0)

# what the miner wears (Poly Haven, CC0) and his face (MakeHuman, CC0): <cloth folder> <skins folder>
if len(sys.argv) > 4:
    CLOTH, SKINS = sys.argv[3:5]
    for name, src in (("denim", "denim_fabric"), ("linen", "rough_linen"), ("leather", "brown_leather")):
        for kind, tail in (("col", "diff"), ("nrm", "nor_gl")):
            Image.open(os.path.join(CLOTH, f"{src}_{tail}.jpg")).convert("RGB").resize((512, 512), Image.LANCZOS).save(os.path.join(OUT, f"cloth_{name}_{kind}.jpg"), quality=92)
    Image.open(os.path.join(SKINS, "middleage_caucasian_male", "middleage_lightskinned_male_diffuse.png")).convert("RGB").resize((1024, 1024), Image.LANCZOS).save(os.path.join(OUT, "skin.jpg"), quality=92)
