#!/usr/bin/env python3
"""Packs Whisker Alley's surfaces from Poly Haven scans (CC0) and draws its rug and the fur's strands.
Usage: tools/art_whisker_textures.py <Poly Haven downloads>   (folders <asset>/{col,nrm,rgh}.jpg)
Sources and licences: godot/games/whisker/art/textures/README.md."""
import os, shutil, sys
import numpy as np
from PIL import Image, ImageFilter

SRC = sys.argv[1]
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "godot/games/whisker/art/textures")
os.makedirs(OUT, exist_ok=True)
SCANS = {  # ours: (scan, size)
    "brick": ("red_brick_03", 2048), "cobble": ("cobblestone_floor_08", 1024), "boards": ("weathered_planks", 1024),
    "shutter": ("wood_shutter", 1024), "parquet": ("herringbone_parquet", 2048), "plaster": ("white_plaster_02", 1024),
    "damask": ("floral_jacquard", 1024), "velvet": ("velour_velvet", 1024), "terry": ("terry_cloth", 512),
    "linen": ("rough_linen", 512), "wood": ("rosewood_veneer1", 1024), "slate": ("red_slate_roof_tiles_01", 512),
}
for name, (scan, size) in SCANS.items():
    for ch, k in (("col", 1.0), ("nrm", 1.0), ("rgh", 0.5)):
        im = Image.open(os.path.join(SRC, scan, ch + ".jpg"))
        im = im.convert("L" if ch == "rgh" else "RGB").resize((int(size * k),) * 2, Image.LANCZOS)
        im.save(os.path.join(OUT, "%s_%s.jpg" % (name, ch)), quality=88)
    c = np.asarray(Image.open(os.path.join(OUT, name + "_col.jpg")).convert("RGB"), float) / 255
    lin = np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4).mean((0, 1))
    srgb = np.where(lin <= 0.0031308, lin * 12.92, 1.055 * lin ** (1 / 2.4) - 0.055)
    print("%-8s mean Color(%.3f, %.3f, %.3f)" % (name, *srgb))

for f in ("detail.jpg", "paint_chip.jpg", "iron_col.jpg", "iron_nrm.jpg", "iron_rgh.jpg", "cloud.jpg"):
    shutil.copy(os.path.join(ROOT, "godot/games/tinplate/art/textures", f), OUT)

# the damask's figure alone, for a printed paper: R figure (soft), smoothed of its weave
c = np.asarray(Image.open(os.path.join(SRC, SCANS["damask"][0], "col.jpg")).convert("L").resize((1024, 1024), Image.LANCZOS).filter(ImageFilter.GaussianBlur(2.2)), float)
lo, hi = np.percentile(c, (12, 88))
Image.fromarray((np.clip((c - lo) / (hi - lo), 0, 1) * 255).astype("uint8")).save(os.path.join(OUT, "damask_fig.jpg"), quality=90)

# the rug, one quarter of it (mirrored by the shader): 6 x 1.5 m. R field/border/guard as levels, G motif, B motif 2
W, H, M = 1536, 384, 256.0
y, x = np.mgrid[0:H, 0:W]
ex, ey = (x + 0.5) / M, (y + 0.5) / M          # metres from the rug's outer corner
d = np.minimum(ex, ey)                          # and from its nearest edge
cx, cy = 6.0 - ex, 1.5 - ey                     # from its centre
rng = np.random.default_rng(7)
step = lambda v, a, w=0.006: np.clip((v - a) / w + 0.5, 0, 1)
band = lambda v, a, b: step(v, a) * (1 - step(v, b))
def flower(u, v, r, n=6, turn=0.0):
    q = np.hypot(u, v); a = np.arctan2(v, u) + turn
    return step(r * (0.62 + 0.38 * np.cos(a * n)) - q, 0.0)
def cell(v, s):
    return (v / s - np.floor(v / s) - 0.5) * s
border = band(d, 0.09, 0.42)
guard = band(d, 0.05, 0.09) + band(d, 0.42, 0.46)
along = np.where(ex < ey, ey, ex)
across = d - 0.255
motif = np.maximum(border * flower(cell(along, 0.42), across, 0.115, 8), 0)
vine = border * step(0.016 - np.abs(across - 0.085 * np.sin(along * 2 * np.pi / 0.42)), 0)
buds = border * np.maximum(flower(cell(along + 0.21, 0.42), across - 0.06, 0.05, 5), flower(cell(along + 0.21, 0.42), across + 0.06, 0.05, 5))
dots = guard * step(0.014 - np.hypot(cell(along, 0.05), np.minimum(abs(d - 0.07), abs(d - 0.44))), 0)
field = step(d, 0.46)
lattice = field * np.maximum(flower(cell(cx, 0.5), cell(cy, 0.42), 0.07, 6), flower(cell(cx + 0.25, 0.5), cell(cy + 0.21, 0.42), 0.055, 4))
stems = field * step(0.007 - np.abs(np.sin(cx * 2 * np.pi / 0.5) * 0.09 - cell(cy, 0.42)), 0) * 0.8
q = np.hypot(cx * 0.55, cy) * (1 + 0.07 * np.cos(np.arctan2(cy, cx * 0.55) * 12))
medal = band(q, 0.0, 0.72) * field
rim = band(q, 0.66, 0.72) * field
inner = np.maximum(flower(cx * 0.55, cy, 0.6, 12), band(q, 0.24, 0.27)) * medal
level = np.clip(border * 1.0 + guard * 0.5, 0, 1)
g = np.clip(np.maximum.reduce([motif, dots, lattice * (1 - medal), rim, inner * 0.9]), 0, 1)
b = np.clip(np.maximum.reduce([vine, buds, stems * (1 - medal), medal * (1 - inner) * 0.75]), 0, 1)
abrash = np.repeat(rng.normal(0, 1, (H // 6 + 1, 1)), 6, 0)[:H] * 0.02      # yarn of another dye lot, row by row
knots = rng.normal(0, 0.035, (H // 2 + 1, W // 2 + 1)).repeat(2, 0).repeat(2, 1)[:H, :W]
wob = lambda a: np.clip(a + (knots + abrash) * (0.35 + a), 0, 1)
im = np.stack([level, wob(g), wob(b)], -1)
Image.fromarray((im * 255).astype("uint8")).save(os.path.join(OUT, "rug.png"))

# fur: where the strands grow (R: how long each is, one per dot), and a lay that wanders (GB)
N = 512
pts = rng.random((9000, 3))
im = np.zeros((N, N))
yy, xx = np.mgrid[-2:3, -2:3]
for px, py, l in pts:
    ix, iy = int(px * N), int(py * N)
    r = np.exp(-((xx - (px * N - ix)) ** 2 + (yy - (py * N - iy)) ** 2) / 1.5)
    s = np.ix_((iy + np.arange(-2, 3)) % N, (ix + np.arange(-2, 3)) % N)
    im[s] = np.maximum(im[s], r * (0.35 + 0.65 * l))
f = np.fft.fftfreq(N)
k = np.hypot(*np.meshgrid(f, f))
def soft(seed):
    n = np.fft.ifft2(np.fft.fft2(np.random.default_rng(seed).normal(size=(N, N))) * np.exp(-(k * 45) ** 2)).real
    return n / np.abs(n).max() * 0.5 + 0.5
Image.fromarray((np.stack([im, soft(1), soft(2)], -1) * 255).astype("uint8")).save(os.path.join(OUT, "strands.png"))
