#!/usr/bin/env python3
"""Packs Frostpeak's photographed surfaces and sky (CC0: Poly Haven, ambientCG).
Usage: tools/art_frostpeak_textures.py <downloads>   (ph/<asset>/textures, acg/<asset>/<asset>_2K-JPG_*.jpg, h/<sky>/<sky>.hdr)
Sources and licences: godot/games/frostpeak/art/textures/README.md."""
import os, sys
import numpy as np
from PIL import Image, ImageFilter

SRC = sys.argv[1]
OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "godot/games/frostpeak/art/textures")
os.makedirs(OUT, exist_ok=True)


def flat(a, r):
    """Takes out the wide differences of tone, so that a repeated scan does not show as a chequerboard (wraps round)."""
    n = a.shape[0]
    t = Image.fromarray(np.clip(np.tile(a, (3, 3)) * 255, 0, 255).astype("uint8")).filter(ImageFilter.GaussianBlur(r))
    return a / np.maximum(np.asarray(t, float)[n:2 * n, n:2 * n] / 255, 1e-3) * a.mean()


# snow: slopes in red and green, hollows (from the height) in blue. The colour is the shader's
for name, scan in (("snow_fresh", "Snow010A"), ("snow_wind", "Snow007A"), ("snow_packed", "Snow006")):
    d = os.path.join(SRC, "acg", scan, scan + "_2K-JPG_")
    n = np.asarray(Image.open(d + "NormalGL.jpg").convert("RGB").resize((1024, 1024), Image.LANCZOS), float) / 255
    h = np.asarray(Image.open(d + "Displacement.jpg").convert("L").resize((1024, 1024), Image.LANCZOS), float) / 255
    h = flat(h, 60)
    lo, hi = np.percentile(h, (1, 99))
    n[..., :2] -= n[..., :2].mean((0, 1)) - 0.5
    Image.fromarray((np.clip(np.dstack([n[..., 0], n[..., 1], (h - lo) / (hi - lo)]), 0, 1) * 255).astype("uint8")).save(os.path.join(OUT, name + "_nrm.jpg"), quality=90)

# rock: a pale cracked cliff turned to the grey of limestone, and a darker face
for name, scan, tint in (("cliff", "marble_cliff_01", (0.52, 0.53, 0.55)), ("crag", "rock_face_03", (0.40, 0.41, 0.43))):
    d = os.path.join(SRC, "a", scan, "textures", scan)
    c = np.asarray(Image.open(d + "_diff_2k.jpg").convert("RGB").resize((1024, 1024), Image.LANCZOS), float) / 255
    g = c @ np.array([0.3, 0.55, 0.15])
    g = flat(g, 90)
    c = np.clip((c / c.mean((0, 1)) - 1) * 0.22 + 1, 0, 2) * (g / g.mean())[..., None] * np.array(tint)
    Image.fromarray((np.clip(c, 0, 1) * 255).astype("uint8")).save(os.path.join(OUT, name + "_col.jpg"), quality=90)
    if name == "cliff":
        Image.open(d + "_nor_gl_2k.jpg").convert("RGB").resize((1024, 1024), Image.LANCZOS).save(os.path.join(OUT, name + "_nrm.jpg"), quality=90)


# the sky: its sun turned to the middle of the picture, its disc taken down (the game has its own), the ground left to snow
def hdr(p):
    b = open(p, "rb").read(); i = b.index(b"\n\n") + 2; j = b.index(b"\n", i)
    h, w = int(b[i:j].split()[1]), int(b[i:j].split()[3])
    d = np.frombuffer(b, np.uint8, offset=j + 1); o = np.zeros((h, w, 4), np.uint8); k = 0
    for y in range(h):
        k += 4
        for c in range(4):
            x = 0
            while x < w:
                n = int(d[k]); k += 1
                if n > 128:
                    o[y, x:x + n - 128, c] = d[k]; k += 1; x += n - 128
                else:
                    o[y, x:x + n, c] = d[k:k + n]; k += n; x += n
    return o[..., :3] * np.exp2(o[..., 3:].astype(float) - 136)


a = hdr(os.path.join(SRC, "h", "winter_lake_01", "winter_lake_01.hdr"))
h, w = a.shape[:2]
lum = a.mean(2)
top_px = np.argwhere(lum[:h // 2] >= np.percentile(lum[:h // 2], 99.97))
y, x = np.median(top_px, 0).astype(int)
print("sky: sun at column %d, %.1f degrees up" % (x, 90 - 180 * y / h))
a = np.roll(a, w // 2 - x, 1)
sky = a[: h // 2]
a = a / np.median(sky.mean(2)) * 0.42
a = a / (1 + np.maximum(a.max(2, keepdims=True) - 3.0, 0) / 9.0)      # the glare rolls off
# trees and houses along the shore go: the last clear row above them is drawn down to the horizon
top = int(h * 0.5 - h * 0.030)
for r in range(top, h // 2 + 2):
    a[r] = a[top - 1] * 0.5 + np.roll(a[top - 1], 7, 0) * 0.25 + np.roll(a[top - 1], -7, 0) * 0.25
row = a[top - 1].mean(0)
a[h // 2 + 2:] = np.array([0.55, 0.6, 0.68]) * 0.62
m = np.maximum(a.max(2), 1e-9); e = np.ceil(np.log2(m)); f = np.exp2(-e) * 256
rgbe = np.dstack([np.clip(a * f[..., None], 0, 255), e + 128]).astype(np.uint8)
with open(os.path.join(OUT, "sky.hdr"), "wb") as o:
    o.write(b"#?RADIANCE\nFORMAT=32-bit_rle_rgbe\n\n-Y %d +X %d\n" % (h, w) + rgbe.tobytes())
print("horizon", row)

# the spruces' pictures (tools/blender/frostpeak_trees.py, second argument: its <out>)
if len(sys.argv) > 2:
    t = os.path.join(sys.argv[2], "tmp")
    for name in ("spruces", "boughs"):
        Image.open(os.path.join(t, name + "_col.png")).save(os.path.join(OUT, name + "_col.webp"), quality=88, alpha_quality=90, exact=True, method=6)
        n = Image.open(os.path.join(t, name + "_nrm.png")).convert("RGB")
        n.resize((n.width // 2, n.height // 2), Image.LANCZOS).save(os.path.join(OUT, name + "_nrm.jpg"), quality=88)
    Image.open(os.path.join(SRC, "twig", "bark_diff.jpg")).resize((512, 512), Image.LANCZOS).save(os.path.join(OUT, "bark_col.jpg"), quality=88)


# ------------------------------------------------------------------ the athletes: numbers for the suits, folds of cloth, skins
def athletes(mh):
    from PIL import ImageDraw, ImageFont
    font = next(p for p in ("godot/core/fonts/%s" % n for n in sorted(os.listdir("godot/core/fonts"))) if p.endswith((".ttf", ".otf")) and "Bold" in p or p.endswith(".ttf"))
    im = Image.new("L", (1280, 512), 0)
    d = ImageDraw.Draw(im)
    big = ImageFont.truetype(font, 230)
    for i in range(10):
        l, t, r, b = d.textbbox((0, 0), str(i), font=big)
        g = Image.new("L", (r - l, b - t), 0)
        ImageDraw.Draw(g).text((-l, -t), str(i), font=big, fill=255)
        g = g.resize((104, 236), Image.LANCZOS)
        im.paste(g, (i * 128 + 12, 10))
    word = "FROSTPEAK"
    f = ImageFont.truetype(font, 200)
    l, t, r, b = d.textbbox((0, 0), word, font=f)
    g = Image.new("L", (r - l, b - t), 0)
    ImageDraw.Draw(g).text((-l, -t), word, font=f, fill=255)
    im.paste(g.resize((1240, 230), Image.LANCZOS), (20, 269))
    im.save(OUT + "/suit_marks.png")
    # folds: ridges running across the limb, warped, a few sizes deep; kept as slopes
    rng = np.random.default_rng(4)
    n = 512
    def noise(fx, fy):
        k = np.fft.fft2(rng.standard_normal((n, n)))
        u, v = np.fft.fftfreq(n) * n, np.fft.fftfreq(n) * n
        U, V = np.meshgrid(u, v)
        q = np.real(np.fft.ifft2(k * np.exp(-((U / fx) ** 2 + (V / fy) ** 2))))
        return (q - q.mean()) / q.std()
    warp = noise(3, 3)
    h = np.zeros((n, n))
    for fx, fy, a in ((2.5, 7, 1.0), (5, 15, 0.55), (10, 30, 0.25)):
        h += a * (1 - np.abs(noise(fx, fy)) * 0.9) * (0.6 + 0.4 * warp.clip(-1, 1))
    gx, gy = (np.roll(h, -1, 1) - np.roll(h, 1, 1)), (np.roll(h, -1, 0) - np.roll(h, 1, 0))
    s = 0.5 / np.percentile(np.hypot(gx, gy), 98)
    Image.fromarray((np.dstack([0.5 + gx * s, 0.5 - gy * s, np.full_like(gx, 0.5)]).clip(0, 1) * 255).astype(np.uint8)).save(OUT + "/folds.jpg", quality=92)
    import glob
    for i, k in enumerate(("young_caucasian_male", "young_caucasian_male2", "young_asian_male", "young_african_male", "young_caucasian_female")):
        p = glob.glob(os.path.join(mh, "skins", k, "*.png"))[0]
        Image.open(p).convert("RGB").resize((1024, 1024), Image.LANCZOS).save(OUT + "/skin_%d.jpg" % i, quality=88)


if len(sys.argv) > 3:
    athletes(sys.argv[3])

# the crowd's pictures (tools/blender/frostpeak_crowd.py)
if len(sys.argv) > 4:
    t = os.path.join(sys.argv[4], "tmp")
    c = np.asarray(Image.open(os.path.join(t, "fans_col.png")).convert("RGBA")).astype(np.float32)
    n = np.asarray(Image.open(os.path.join(t, "fans_nrm.png")).convert("RGBA")).astype(np.float32)
    al = c[..., 3:] / 255
    lin = n[..., :3] / 255
    lin = np.where(lin <= 0.04045, lin / 12.92, ((lin + 0.055) / 1.055) ** 2.4) * 255      # saved for a screen: back to plain numbers
    def spread(a, cover):
        a, w = a * cover, cover.copy()
        out, done = a / np.maximum(w, 1e-4), cover[..., 0] > 0.5
        for _ in range(8):
            a = sum(np.roll(a, s, ax) for ax in (0, 1) for s in (-1, 1)) / 4 + a
            w = sum(np.roll(w, s, ax) for ax in (0, 1) for s in (-1, 1)) / 4 + w
            fill = ~done & (w[..., 0] > 1e-3)
            out[fill] = (a / np.maximum(w, 1e-6))[fill]
            done |= fill
        out[~done] = 128
        return out
    Image.fromarray(np.dstack([spread(c[..., :3], al), c[..., 3:]]).clip(0, 255).astype(np.uint8)).save(OUT + "/fans_col.webp", quality=90, method=6)
    Image.fromarray(spread(lin, al).clip(0, 255).astype(np.uint8)).save(OUT + "/fans_nrm.jpg", quality=92, subsampling=0)


# buildings and gear: scans shared with other games (their provenance is in those games' README) and four new ones
def surfaces():
    import glob, shutil
    games = os.path.join(os.path.dirname(os.path.dirname(OUT)), "..")
    for game, names in (("tinplate", ("plank", "iron", "burlap", "pier")), ("lanternlinks", ("plaster", "stone"))):
        for n in names:
            for k in ("col", "nrm", "rgh"):
                shutil.copy(os.path.join(games, game, "art/textures", "%s_%s.jpg" % (n, k)), OUT)
    for n, a in (("concrete", "concrete_wall_008"), ("sheet", "corrugated_iron_02"), ("slab", "brushed_concrete"), ("tiles", "grey_roof_tiles_02")):
        for k in ("col", "nrm", "rgh"):
            files = glob.glob(os.path.join(SRC, "b", a, "textures", "*_%s_2k.jpg" % {"col": "diff", "nrm": "nor_gl", "rgh": "rough"}[k]))
            im = Image.open(files[0]) if files else Image.open(glob.glob(os.path.join(SRC, "b", a, "textures", "*_arm_2k.jpg"))[0]).split()[1]
            im.convert("RGB").resize((1024, 1024), Image.LANCZOS).save(os.path.join(OUT, "%s_%s.jpg" % (n, k)), quality=88)


surfaces()


def slim():
    """A lighter download: nothing on the buildings is seen from nearer than a few metres, and roughness needs less still."""
    for n in os.listdir(OUT):
        cap = 512 if n.endswith("_rgh.jpg") or n in ("skin_4.jpg", "tiles_nrm.jpg", "stone_col.jpg", "sheet_nrm.jpg", "plaster_nrm.jpg", "plaster_col.jpg") else 1024 if n.startswith(("plank", "pier")) and n.endswith(".jpg") else 0
        if cap:
            im = Image.open(os.path.join(OUT, n))
            if im.size[0] > cap:
                im.resize((cap, cap * im.size[1] // im.size[0]), Image.LANCZOS).save(os.path.join(OUT, n), quality=90)


slim()
