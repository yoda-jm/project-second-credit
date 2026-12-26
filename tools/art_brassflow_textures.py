#!/usr/bin/env python3
"""Brassflow's photographic textures: packs CC0 scans (ambientCG, Poly Haven) into godot/games/brassflow/art/textures/
and draws our own gauge dial and blueprint. Deterministic. Needs Pillow and numpy.
Usage: tools/art_brassflow_textures.py <folder with the unpacked downloads>   (list and sources: the textures' README)
"""
import math
import os
import random
import sys

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

SRC = sys.argv[1]
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "godot")
OUT = os.path.join(ROOT, "games/brassflow/art/textures")
FONT = os.path.join(ROOT, "core/fonts/kenney_future_narrow.ttf")
os.makedirs(OUT, exist_ok=True)


def acg(name, kind):
    im = Image.open(os.path.join(SRC, name, f"{name}_1K-JPG_{kind}.jpg"))
    return im if im.size == (1024, 1024) else im.resize((1024, 1024), Image.LANCZOS)


def save(im, name, q=90):
    im.convert("RGB").save(os.path.join(OUT, name), quality=q, subsampling=0)


def no_pits(im):
    """The metal scans carry isolated black pits that read as holes once tiled: lifted towards their surroundings."""
    a = np.asarray(im.convert("RGB"), dtype=float)
    b = np.asarray(im.convert("RGB").filter(ImageFilter.GaussianBlur(14)), dtype=float)
    return Image.fromarray(np.clip(np.where(a < b * 0.86, b * 0.86 + (a - b * 0.86) * 0.12, a), 0, 255).astype("uint8"))


for name, asset in (("brass", "Metal007"), ("copper", "Metal008"), ("steel", "Metal009"), ("iron", "Metal046A"),
                    ("paint", "PaintedMetal002"), ("leather", "Leather030"), ("paper", "Paper001")):
    save(no_pits(acg(asset, "Color")) if name in ("brass", "copper") else acg(asset, "Color"), f"{name}_col.jpg")
    save(acg(asset, "NormalGL"), f"{name}_nrm.jpg", 93)
    save(acg(asset, "Roughness").convert("L"), f"{name}_rgh.jpg")
# where the scan's paint has flaked off
save(acg("PaintedMetal002", "Metalness").convert("L"), "paint_chip.jpg")
for kind, ext in (("diff", "col"), ("nor_gl", "nrm"), ("rough", "rgh")):
    save(Image.open(os.path.join(SRC, f"dark_wood_{kind}.jpg")), f"wood_{ext}.jpg", 88)
    save(Image.open(os.path.join(SRC, f"dark_brick_wall_{kind}_2k.jpg")), f"brick_{ext}.jpg", 86)
# detail: R long scratches, G fingerprints, B smears
s = ImageChops.lighter(acg("Scratches003", "Opacity").convert("L"), acg("Scratches005", "Opacity").convert("L"))
save(Image.merge("RGB", (s, acg("Fingerprints002", "Roughness").convert("L"), acg("Smear002", "Roughness").convert("L"))),
     "detail.jpg", 92)


def noise(size, cells, seed):
    rng = np.random.default_rng(seed)
    a = Image.fromarray((rng.random((cells, cells)) * 255).astype("uint8"))
    return np.asarray(a.resize((size, size), Image.BICUBIC), dtype=float) / 255


def age(im, seed, stain, strength):
    """Foxing, blotches and a darker rim, as on old card or paper."""
    n = im.size[0]
    a = np.asarray(im.convert("RGB"), dtype=float) / 255
    f = 0.5 * noise(n, 5, seed) + 0.3 * noise(n, 19, seed + 1) + 0.2 * noise(n, 90, seed + 2)
    k = np.clip((f - 0.42) * 2.2, 0, 1)[..., None] * strength
    a = a * (1 - k) + a * np.array(stain) * k
    spots = (noise(n, 150, seed + 3) > 0.93)[..., None] * 0.16 * strength
    return Image.fromarray((np.clip(a * (1 - spots), 0, 1) * 255).astype("uint8"))


def dial():
    n = 2048
    im = Image.new("RGB", (n, n), (226, 217, 190))
    d = ImageDraw.Draw(im)
    c, ink, red = n / 2, (28, 25, 22), (150, 28, 18)

    def at(a, r):
        return c + r * n * math.cos(math.radians(a)), c - r * n * math.sin(math.radians(a))

    d.ellipse([c - 0.445 * n, c - 0.445 * n, c + 0.445 * n, c + 0.445 * n], outline=ink, width=7)
    d.arc([c - 0.40 * n, c - 0.40 * n, c + 0.40 * n, c + 0.40 * n], 135, 405, fill=ink, width=9)
    d.arc([c - 0.392 * n, c - 0.392 * n, c + 0.392 * n, c + 0.392 * n], 345, 405, fill=red, width=34)
    f = ImageFont.truetype(FONT, 150)
    for k in range(51):
        a = 225 - 270 * k / 50
        big = k % 5 == 0
        d.line([at(a, 0.40), at(a, 0.34 if big else 0.372)], fill=ink, width=20 if big else 8)
        if k % 10 == 0:
            d.text(at(a, 0.268), str(k // 5), font=f, fill=ink, anchor="mm")
    d.text((c, c + 0.2 * n), "BAR", font=ImageFont.truetype(FONT, 110), fill=ink, anchor="mm")
    d.text((c, c + 0.30 * n), "S.C. WORKS", font=ImageFont.truetype(FONT, 62), fill=ink, anchor="mm")
    age(im.resize((512, 512), Image.LANCZOS), 5, (0.8, 0.68, 0.5), 0.45).save(os.path.join(OUT, "dial.jpg"), quality=93)


def blueprint():
    rnd = random.Random(4)
    w, h = 2048, 2048  # maps to a 4 x 3 sheet: x is stretched by 4/3 in the world
    im = Image.new("L", (w, h), 0)
    d = ImageDraw.Draw(im)
    sx = 3 / 4

    def ell(cx, cy, r, width=4, a0=0, a1=360):
        d.arc([cx - r * sx, cy - r, cx + r * sx, cy + r], a0, a1, fill=225, width=width)

    def line(x0, y0, x1, y1, width=4, dash=0):
        if not dash:
            d.line([x0, y0, x1, y1], fill=225, width=width)
            return
        ln = math.hypot(x1 - x0, y1 - y0)
        k = 0.0
        while k < ln:
            a, b = k / ln, min(1, (k + dash) / ln)
            d.line([x0 + (x1 - x0) * a, y0 + (y1 - y0) * a, x0 + (x1 - x0) * b, y0 + (y1 - y0) * b], fill=190, width=width)
            k += dash * 1.7

    def text(x, y, s, size=34):
        f = ImageFont.truetype(FONT, size)
        t = Image.new("L", (int(f.getlength(s)) + 8, size + 14), 0)
        ImageDraw.Draw(t).text((2, 2), s, font=f, fill=225)
        im.paste(255, (int(x), int(y)), t.resize((max(1, int(t.width * sx)), t.height)))

    for m, wd in ((50, 8), (74, 3)):
        d.rectangle([m * sx, m, w - m * sx, h - m], outline=225, width=wd)
    # a boiler in section
    bx, by = 470, 820
    for r in (300, 282):
        ell(bx, by - 260, r, 5, 180, 360)
    for o in (300, 282):
        line(bx - o * sx, by - 260, bx - o * sx, by + 420, 5)
        line(bx + o * sx, by - 260, bx + o * sx, by + 420, 5)
    for y in (by - 260, by - 40, by + 200, by + 420):
        line(bx - 340 * sx, y, bx + 340 * sx, y, 6)
        for k in range(9):
            ell(bx + (-310 + k * 77) * sx, y - 14, 8, 3)
    for k in range(16):  # section hatching
        line(bx - 282 * sx, by - 30 + k * 28, bx - (282 - 60) * sx, by - 60 + k * 28, 2)
        line(bx + 282 * sx, by - 30 + k * 28, bx + (282 - 60) * sx, by - 60 + k * 28, 2)
    line(bx, by - 640, bx, by + 520, 2, 26)
    ell(bx, by - 600, 46, 4)
    # a flange face-on, and in section
    fx, fy = 1370, 560
    for r, wd in ((330, 6), (300, 2), (185, 5), (165, 5)):
        ell(fx, fy, r, wd)
    for k in range(6):
        a = math.tau * k / 6 + math.pi / 6
        ell(fx + 245 * sx * math.cos(a), fy + 245 * math.sin(a), 32, 4)
        ell(fx + 245 * sx * math.cos(a), fy + 245 * math.sin(a), 18, 3)
    line(fx - 400 * sx, fy, fx + 400 * sx, fy, 2, 26)
    line(fx, fy - 400, fx, fy + 400, 2, 26)
    # the elbow, with its centreline
    ex, ey = 1120, 1660
    for r, wd in ((560, 5), (530, 3), (330, 3), (300, 5)):
        ell(ex, ey, r, wd, 270, 360)
    d.rectangle([ex - 26, ey - 600, ex + 10, ey - 260], outline=225, width=5)
    d.rectangle([ex + 260 * sx, ey - 10, ex + 600 * sx, ey + 30], outline=225, width=5)
    # dimensions
    for x0, x1, y, s in ((bx - 300 * sx, bx + 300 * sx, by + 540, "600"), (fx - 330 * sx, fx + 330 * sx, fy + 420, "Ø 190"),
                         (ex, ex + 560 * sx, ey + 110, "R 500")):
        line(x0, y, x1, y, 3)
        for x, s2 in ((x0, 1), (x1, -1)):
            line(x, y - 26, x, y + 26, 3)
            d.polygon([(x, y), (x + s2 * 26, y - 9), (x + s2 * 26, y + 9)], fill=225)
        text((x0 + x1) / 2 - 40, y - 52, s, 40)
    text(190, 1520, "GLOW BOILER  -  SECTION A-A", 46)
    text(1130, 1040, "FLANGE  6 x M8", 44)
    for k in range(7):
        text(190, 1610 + k * 44, ["1  SHELL, BRASS 4 MM", "2  TANK, BLOWN GLASS", "3  DOME, SPUN BRASS", "4  RELIEF VALVE",
                                  "5  GAUGE 0-10 BAR", "6  OUTLET, COPPER", "7  FOOT, CAST IRON"][k], 30)
    d.rectangle([1590, 1720, w - 74 * sx, h - 74], outline=225, width=5)
    for y in (1790, 1860):
        line(1590, y, w - 74 * sx, y, 3)
    text(1605, 1735, "SECOND CREDIT WORKS", 34)
    text(1605, 1805, "SHEET 4 OF 12", 32)
    text(1605, 1885, "SCALE 1:5", 32)
    ink = np.asarray(im.filter(ImageFilter.GaussianBlur(1.1)), dtype=float) / 255
    ink *= 0.62 + 0.38 * noise(w, 140, 8)  # an uneven print
    gy, gx = np.mgrid[0:h, 0:w] / w
    for axis, at in ((gx, 0.25), (gx, 0.5), (gx, 0.75), (gy, 0.5)):
        ink *= 1 - np.exp(-((axis - at) / 0.006) ** 2) * (0.4 + 0.6 * noise(w, 90, 77))
    f = 0.55 * noise(w, 6, 11) + 0.3 * noise(w, 26, 12) + 0.15 * noise(w, 220, 13)
    base = np.array([0.125, 0.205, 0.31])[None, None] * (0.7 + 0.6 * f[..., None])
    sun = np.clip(noise(w, 3, 41) * 1.6 - 0.6, 0, 1)[..., None] * 0.35  # faded where it lay in the light
    base = base * (1 - sun) + np.array([0.27, 0.34, 0.41]) * sun
    grain = np.asarray(acg("Paper001", "Roughness").convert("L").resize((w, h)), dtype=float)[..., None] / 255
    base *= 0.85 + 0.3 * (grain - grain.mean()) / max(grain.std() * 6, 1e-3)
    out = base * (1 - ink[..., None]) + np.array([0.66, 0.74, 0.8]) * ink[..., None]
    # fold lines rubbed pale, the ink cracked off along them, a tea ring, a faded rim
    yy, xx = np.mgrid[0:h, 0:w] / w
    for axis, at in ((xx, 0.25), (xx, 0.5), (xx, 0.75), (yy, 0.5)):
        k = np.exp(-((axis - at) / 0.0022) ** 2) * (0.25 + 0.5 * noise(w, 60, int(at * 100) + 3))
        out = out * (1 - k[..., None]) + np.array([0.5, 0.56, 0.62]) * k[..., None]
    rr = np.hypot((xx - 0.63) / sx, yy - 0.42)
    ring = np.exp(-((rr - 0.085) / 0.0035) ** 2) * (0.25 + 0.6 * noise(w, 9, 21)) + 0.10 * (rr < 0.085)
    out = out * (1 - 0.55 * ring[..., None]) + np.array([0.16, 0.11, 0.06]) * 0.55 * ring[..., None]
    rim = np.clip(1 - np.minimum(np.minimum(xx, 1 - xx), np.minimum(yy, 1 - yy)) / 0.03, 0, 1) ** 2 * noise(w, 40, 31)
    lip = (np.minimum(np.minimum(xx, 1 - xx) / sx, np.minimum(yy, 1 - yy)) < 0.0035)[..., None] * 0.7
    out = out * (1 - lip) + np.array([0.62, 0.64, 0.62]) * lip
    out = out * (1 - 0.5 * rim[..., None]) + np.array([0.42, 0.44, 0.42]) * 0.5 * rim[..., None]
    Image.fromarray((np.clip(out, 0, 1) * 255).astype("uint8")).save(os.path.join(OUT, "blueprint.jpg"), quality=88)


def bench_marks():
    """The bench top's life, laid over 23 x 14.9 units: R dark stains (oil, tea rings, burns), G pale scratches and dents,
    B dust and filings. Matches the bench in brassflow_models.py (x -6.5..16.5, z -4.4..10.5)."""
    w, h = 2048, 1328
    k = w / 23.0
    rnd = random.Random(12)
    dark, pale = Image.new("L", (w, h), 0), Image.new("L", (w, h), 0)
    dd, dp = ImageDraw.Draw(dark), ImageDraw.Draw(pale)

    def at(x, z):
        return (x + 6.5) * k, (z + 4.4) * k

    for _ in range(46):  # soaked-in oil
        x, z = rnd.uniform(-6, 16), rnd.uniform(-4, 10)
        for _ in range(6):
            r = rnd.uniform(0.05, 0.42)
            cx, cy = at(x + rnd.gauss(0, 0.22), z + rnd.gauss(0, 0.16))
            dd.ellipse([cx - r * k, cy - r * k * 0.8, cx + r * k, cy + r * k * 0.8], fill=rnd.randrange(60, 170))
    dark = dark.filter(ImageFilter.GaussianBlur(7))
    dd = ImageDraw.Draw(dark)
    for x, z, r in ((12.1, 9.3, 0.42), (14.9, 7.4, 0.42), (-2.6, 9.6, 0.42), (3.4, 9.3, 0.42), (3.75, 9.05, 0.42), (15.4, 5.6, 0.41)):
        cx, cy = at(x, z)
        a0 = rnd.randrange(360)
        for j in range(5):
            rr = (r + rnd.uniform(-0.012, 0.012)) * k
            dd.arc([cx - rr, cy - rr, cx + rr, cy + rr], a0 + j * 40, a0 + 200 + j * 30, fill=rnd.randrange(70, 150), width=2)
    for _ in range(26):  # burns from a dropped iron
        cx, cy = at(rnd.uniform(-6, 16), rnd.uniform(8, 10.3) if rnd.random() < 0.5 else rnd.uniform(-4, 10))
        a, l = rnd.uniform(0, 3.14), rnd.uniform(4, 22)
        dd.line([cx, cy, cx + l * math.cos(a), cy + l * math.sin(a)], fill=rnd.randrange(150, 240), width=rnd.randrange(3, 7))
    dark = dark.filter(ImageFilter.GaussianBlur(1.3))
    for _ in range(330):  # knife cuts and drag marks, mostly along or across the boards
        cx, cy = at(rnd.uniform(-6.5, 16.5), rnd.uniform(-4.4, 10.5))
        a = rnd.choice((0.0, 0.0, 1.57, 0.7)) + rnd.gauss(0, 0.35)
        l = rnd.expovariate(1 / 55)
        b = rnd.gauss(0, 0.12)
        pts = [(cx + l * t * math.cos(a + b * t), cy + l * t * math.sin(a + b * t)) for t in (0, 0.33, 0.66, 1)]
        dp.line(pts, fill=rnd.randrange(30, 130), width=1)
    for _ in range(500):
        cx, cy = at(rnd.uniform(-6.5, 16.5), rnd.uniform(-4.4, 10.5))
        r = rnd.uniform(0.6, 2.4)
        dp.ellipse([cx - r, cy - r, cx + r, cy + r], fill=rnd.randrange(60, 190))
    pale = pale.filter(ImageFilter.GaussianBlur(0.5))
    n1 = np.asarray(Image.fromarray((noise(w, 9, 3) * 255).astype("uint8")).crop((0, 0, w, h)), dtype=float) / 255
    n3 = np.asarray(Image.fromarray((noise(w, 60, 6) * 255).astype("uint8")).crop((0, 0, w, h)), dtype=float) / 255
    grit = (np.random.default_rng(9).random((h, w)) > 0.994) * 255.0  # single grains, softened a touch
    grit = np.asarray(Image.fromarray(grit.astype("uint8")).filter(ImageFilter.GaussianBlur(0.7)), dtype=float) / 255
    dust = np.clip((n1 - 0.3) * 1.4, 0, 1) * (0.28 * n3 + 1.5 * grit)
    im = np.stack([np.asarray(dark), np.asarray(pale), np.clip(dust * 255, 0, 255).astype("uint8")], -1)
    Image.fromarray(im.astype("uint8")).save(os.path.join(OUT, "bench_marks.jpg"), quality=90, subsampling=0)


def board_marks():
    """The leather's use, over the 10 x 7 board: R darker handling, G pale scuffs where plates were dragged, B dust by the strips."""
    w, h = 1440, 1008
    k = w / 10.0
    rnd = random.Random(31)
    dark, pale = Image.new("L", (w, h), 0), Image.new("L", (w, h), 0)
    dd, dp = ImageDraw.Draw(dark), ImageDraw.Draw(pale)
    for _ in range(60):
        x, y, r = rnd.uniform(0, w), rnd.uniform(0, h), rnd.uniform(0.15, 0.7) * k
        dd.ellipse([x - r, y - r * 0.7, x + r, y + r * 0.7], fill=rnd.randrange(30, 110))
    dark = dark.filter(ImageFilter.GaussianBlur(26))
    for _ in range(420):  # scuffs run along the cells: a plate slides in from the side
        x, y, a = rnd.uniform(0, w), rnd.uniform(0, h), rnd.choice((0, 1.571)) + rnd.gauss(0, 0.12)
        l, v = rnd.uniform(0.08, 0.7) * k, rnd.randrange(30, 150)
        for j in range(rnd.randrange(1, 6)):
            o = rnd.gauss(0, 5)
            dp.line([x - o * math.sin(a), y + o * math.cos(a), x + l * math.cos(a) - o * math.sin(a), y + l * math.sin(a) + o * math.cos(a)],
                    fill=v, width=rnd.choice((1, 1, 2)))
    for cx in range(10):  # the plates' corners have bitten the same spots over and over
        for cy in range(7):
            for sx in (0.04, 0.96):
                for sy in (0.04, 0.96):
                    r = rnd.uniform(2, 9)
                    x, y = (cx + sx) * k, (cy + sy) * k
                    dp.ellipse([x - r, y - r, x + r, y + r], fill=rnd.randrange(20, 130))
    pale = np.asarray(pale.filter(ImageFilter.GaussianBlur(1.1)), dtype=float)
    nn = np.asarray(Image.fromarray((noise(w, 300, 15) * 255).astype("uint8")).crop((0, 0, w, h)), dtype=float) / 255
    yy, xx = np.mgrid[0:h, 0:w] / k
    e = np.minimum(np.abs(xx - np.round(xx)), np.abs(yy - np.round(yy)))
    dust = np.clip(1 - e / 0.09, 0, 1) ** 1.5 * (0.05 + 0.3 * nn) * 255
    Image.fromarray(np.stack([np.asarray(dark), pale * (0.4 + 0.6 * nn), dust], -1).clip(0, 255).astype("uint8")).save(
        os.path.join(OUT, "board_marks.jpg"), quality=90, subsampling=0)


def read_hdr(path):
    data = open(path, "rb").read()
    i = data.index(b"\n\n") + 2
    j = data.index(b"\n", i)
    t = data[i:j].split()
    h, w = int(t[1]), int(t[3])
    p, out = j + 1, np.zeros((h, w, 4), dtype=np.uint8)
    for y in range(h):
        assert data[p] == 2 and data[p + 1] == 2
        p += 4
        for c in range(4):
            x = 0
            while x < w:
                n = data[p]
                if n > 128:
                    out[y, x:x + n - 128, c] = data[p + 1]
                    x += n - 128
                    p += 2
                else:
                    out[y, x:x + n, c] = np.frombuffer(data, np.uint8, n, p + 1)
                    x += n
                    p += 1 + n
    return out[..., :3].astype(float) * np.exp2(out[..., 3].astype(float) - 136)[..., None]


def write_hdr(path, a):
    m = a.max(-1)
    f, e = np.frexp(np.maximum(m, 1e-9))
    k = np.where(m > 1e-9, f * 256 / np.maximum(m, 1e-9), 0)
    px = np.concatenate([np.clip(a * k[..., None], 0, 255), np.where(m > 1e-9, e + 128, 0)[..., None]], -1).astype(np.uint8)
    h, w = m.shape
    with open(path, "wb") as o:
        o.write(b"#?RADIANCE\nFORMAT=32-bit_rle_rgbe\n\n-Y %d +X %d\n" % (h, w))
        o.write(px.tobytes())


def environment():
    """The room the metal mirrors: the photographed workshop, its white ceiling taken down to dark rafters, a paned skylight and
    two shaded lamps overhead (what a camera looking down on brass sees in it), and our own dark bench in place of the floor."""
    a = read_hdr(os.path.join(SRC, "artist_workshop_1k.hdr"))
    h, w, _ = a.shape
    el = (0.5 - (np.arange(h) + 0.5) / h)[:, None] * math.pi
    az = ((np.arange(w) + 0.5) / w * math.tau)[None, :]
    d = np.stack([np.cos(el) * np.cos(az), np.broadcast_to(np.sin(el), (h, w)), np.cos(el) * np.sin(az)], -1)
    up = np.clip((np.sin(el) - 0.3) / 0.25, 0, 1)
    a *= (1 - 0.86 * up)[..., None]
    y = np.maximum(d[..., 1], 1e-3)
    cx, cz = d[..., 0] / y, d[..., 2] / y  # the ceiling plane, one unit up
    a *= np.where((d[..., 1] > 0.3) & (np.abs((cx * 2.2) % 1 - 0.5) < 0.09), 0.35, 1.0)[..., None]  # rafters

    def pane(x0, x1, z0, z1, nx, nz, colour):
        u, v = (cx - x0) / (x1 - x0), (cz - z0) / (z1 - z0)
        inside = (d[..., 1] > 0.05) & (u > 0) & (u < 1) & (v > 0) & (v < 1)
        bar = (np.abs(u * nx - np.round(u * nx)) < 0.05) | (np.abs(v * nz - np.round(v * nz)) < 0.05)
        sky = np.array(colour) * (0.75 + 0.5 * v[..., None])
        a[inside & ~bar] = sky[inside & ~bar]
        a[inside & bar] = (0.02, 0.018, 0.015)

    pane(-0.95, 0.15, -0.75, 0.05, 4, 3, (7.0, 7.6, 8.6))
    pane(0.75, 1.5, -0.35, 0.55, 2, 3, (3.2, 3.5, 4.0))
    for x, z in ((0.45, 0.8), (-0.6, 0.95)):
        r = np.hypot(cx - x, cz - z)
        a[(d[..., 1] > 0.1) & (r < 0.13)] = (16.0, 10.5, 5.5)
        a[(d[..., 1] > 0.1) & (r >= 0.13) & (r < 0.2)] = (0.5, 0.3, 0.12)
    down = np.clip(-np.sin(el) / 0.12, 0, 1)[..., None]
    bench = np.array([0.055, 0.034, 0.02]) * (0.7 + 0.6 * noise(w, 40, 3)[:h, :, None])
    write_hdr(os.path.join(OUT, "workshop_env.hdr"), a * (1 - down) + bench * down)


dial()
blueprint()
bench_marks()
board_marks()
environment()
print("\n".join(f"{os.path.getsize(os.path.join(OUT, f)) // 1024:6d} KB  {f}" for f in sorted(os.listdir(OUT))))
