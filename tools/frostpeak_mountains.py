#!/usr/bin/env python3
"""Weathers Frostpeak's mountains: takes the valley's smooth heights (n x n floats over 6 km round x 100, dumped from
FrostpeakValley.smooth), cuts gullies by running water down them, lets scree slide, and writes what the game reads:
  valley_height.png  16 bits in red (high) and green (low), -40..2560 m
  valley_slope.jpg   slopes in red and green, gathered water in blue (gullies, where snow lies longest)
  valley_light.jpg   where the sun reaches past the summits in red, wide hollows in green, small ones in blue
Usage: tools/frostpeak_mountains.py <raw.f32> <out>"""
import os, sys
import numpy as np
from PIL import Image

raw = np.fromfile(sys.argv[1], np.float32)
n = int(len(raw) ** 0.5)
h0 = raw.reshape(n, n).astype(np.float64)
SIDE = 6000.0
STAGES = [(256, 14, 1.5), (512, 12, 1.5), (1024, 9, 1.3), (2048, 4, 1.0)][:4 if len(sys.argv) < 4 else int(sys.argv[3])]  # grid, turns, metres a turn


def size(a, m, how=Image.BICUBIC):
    return np.asarray(Image.fromarray(a.astype(np.float32)).resize((m, m), how), float)


def noise(m, cells, seed):
    return size(np.random.default_rng(seed).standard_normal((cells, cells)), m)


def flow(h):
    """Water gathered at each point, falling to its neighbours in proportion to the slope (highest first)."""
    m = h.shape[0]
    H = np.pad(h, 1, mode="edge")
    dirs = [(-1, -1), (-1, 0), (-1, 1), (0, -1), (0, 1), (1, -1), (1, 0), (1, 1)]
    drop = np.stack([np.maximum(h - H[1 + dy:m + 1 + dy, 1 + dx:m + 1 + dx], 0) / np.hypot(dx, dy) for dy, dx in dirs]) ** 1.6
    drop /= np.maximum(drop.sum(0), 1e-12)
    order = np.argsort(-h.ravel(), kind="stable")
    w = drop.reshape(8, -1)[:, order]
    f = np.ones(m * m)
    off = np.array([dy * m + dx for dy, dx in dirs])
    to = np.clip(order[None] + off[:, None], 0, m * m - 1)
    cuts = np.linspace(0, m * m, 500).astype(int)   # in slices of nearly equal height, each let go at once
    for a, b in zip(cuts[:-1], cuts[1:]):
        np.add.at(f, to[:, a:b], f[order[a:b]][None] * w[:, a:b])
    return f.reshape(m, m)


def settle(h, cell, talus, turns):
    for _ in range(turns):
        gone = np.zeros_like(h)
        for s in ((0, 1), (0, -1), (1, 0), (-1, 0), (1, 1), (1, -1), (-1, 1), (-1, -1)):
            move = np.maximum(h - np.roll(h, s, (0, 1)) - talus * cell * np.hypot(*s), 0) * 0.08
            gone += np.roll(move, (-s[0], -s[1]), (0, 1)) - move
        h = h + gone
    return h


def crags(h, cell):
    """Loose rock comes to rest at one steepness, which leaves cones: the walls get buttresses and clefts (the slope is
    moved sideways by noise at several sizes) and beds of harder rock standing out as steps."""
    m = h.shape[0]
    up = np.clip((h - 170) / 260, 0, 1)
    ridged = lambda c, seed: 1 - 2 * np.abs(noise(m, c, seed)).clip(0, 1)
    dx = (ridged(26, 71) * 17 + ridged(60, 72) * 9 + noise(m, 150, 73) * 4 + noise(m, 340, 74) * 1.6) * up
    dy = (ridged(26, 81) * 17 + ridged(60, 82) * 9 + noise(m, 150, 83) * 4 + noise(m, 340, 84) * 1.6) * up
    y, x = np.mgrid[0:m, 0:m].astype(float)
    x = np.clip(x + dx / cell, 0, m - 1.001)
    y = np.clip(y + dy / cell, 0, m - 1.001)
    i, k = y.astype(int), x.astype(int)
    v, u = y - i, x - k
    g = (h[i, k] * (1 - u) + h[i, k + 1] * u) * (1 - v) + (h[i + 1, k] * (1 - u) + h[i + 1, k + 1] * u) * v
    gy, gx = np.gradient(g, cell)
    sheer = np.clip((np.hypot(gx, gy) - 0.9) / 0.7, 0, 1) * up
    for step, seed, much in ((120.0, 91, 0.34), (37.0, 92, 0.22)):
        b = (g + noise(m, 30, seed) * step * 0.7 + noise(m, 160, seed + 5) * step * 0.12) / step
        t = b - np.floor(b)
        g = g + (np.where(t < 0.62, t * 0.45, 0.279 + (t - 0.62) * 1.897) - t) * step * much * sheer
    return g


h = h0.copy()
if len(sys.argv) > 4 and os.path.exists(sys.argv[4]):    # the weathered heights of an earlier run
    h = np.load(sys.argv[4])
    STAGES = []
for m, turns, deep in STAGES:
    h = size(h, m)
    if m > 256:   # each finer grid adds rock of its own size
        rough = sum(noise(m, m // c, 40 + c) * c for c in (5, 11, 24)) * (SIDE / m) * 0.10
        h += rough * np.clip((h - 60) / 250, 0, 1)
    cell = SIDE / m
    keep = np.clip((h - 5) / 60, 0, 1)     # the valley floor and its edge stay as they are
    for t in range(turns):
        f = flow(h)
        gy, gx = np.gradient(h, cell)
        s = np.hypot(gx, gy)
        h = h - deep * np.minimum((f * cell * cell / 9000.0) ** 0.42, 4.0) * np.minimum(s, 1.6) * keep
        h = settle(h, cell, 1.45, 2)
    print(m, "cut by up to %.0f m" % (size(h0, m) - h).max(), flush=True)

m = h.shape[0]
cell = SIDE / m
wide = lambda a, r: size(size(a, m // r, Image.BOX), m)
# what was worn away is given back at large, so that summits keep their height
if STAGES:
    h += wide(size(h0, m) - h, 128) * np.clip((size(h0, m) - 5) / 60, 0, 1)
if len(sys.argv) > 4:
    np.save(sys.argv[4], h)
h = crags(h, cell)
f = flow(h)
gy, gx = np.gradient(h, cell)
q = lambda v: (np.clip(v, 0, 1) * 255).astype(np.uint8)
enc = size(np.clip((h + 40.0) / 2600.0, 0, 1) * 65535, 1024, Image.BOX).astype(np.uint16)
Image.fromarray(np.dstack([enc >> 8, enc & 255, enc * 0]).astype(np.uint8)).save(os.path.join(sys.argv[2], "valley_height.png"))
Image.fromarray(np.dstack([q(0.5 + gx / 6.0), q(0.5 + gy / 6.0), q(np.log2(f) / 11.0)])).save(os.path.join(sys.argv[2], "valley_slope.jpg"), quality=93, subsampling=0)
# the sun never moves: which slopes it reaches past the summits (frostpeak_view_3d: 20 degrees up, from -58)
el, az = np.radians(20), np.radians(-58)
dx, dz, rise = -np.cos(el) * np.cos(az), -np.cos(el) * np.sin(az), np.sin(el)
g = size(h, 1024)
c2 = SIDE / 1024
y, x = np.mgrid[0:1024, 0:1024].astype(float)
lit = np.ones_like(g)
for k in range(1, 700):
    d = k * c2 * (1 + k * 0.002)
    px, py = x + dx * d / c2, y + dz * d / c2
    inside = (px >= 0) & (px < 1023) & (py >= 0) & (py < 1023)
    if not inside.any() or d * rise > 2600:
        break
    over = np.where(inside, g[np.clip(py, 0, 1023).astype(int), np.clip(px, 0, 1023).astype(int)] - (g + 2 + d * rise), -1e3)
    lit = np.minimum(lit, np.clip(0.5 - over / (6 + d * 0.02), 0, 1))
Image.fromarray(np.dstack([q(lit), q(size(0.5 + (wide(h, 64) - h) / 130.0, 1024)), q(size(0.5 + (wide(h, 16) - h) / 34.0, 1024))])).save(os.path.join(sys.argv[2], "valley_light.jpg"), quality=92)
# a picture to look at
nrm = np.dstack([-gx, -gy, np.ones_like(gx)])
nrm /= np.linalg.norm(nrm, axis=2, keepdims=True)
Image.fromarray(q((nrm @ (np.array([-0.55, -0.6, 0.55]) / 0.98)) * 0.9)).save(os.path.join(sys.argv[2], "look.png"))
