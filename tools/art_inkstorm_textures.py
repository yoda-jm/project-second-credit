#!/usr/bin/env python3
"""Inkstorm's own drawings: the card of the brass compass and the wind rose printed on the maps, both drawn from scratch.
Deterministic. Needs Pillow. Usage: tools/art_inkstorm_textures.py      Output CC BY-SA 4.0."""
import math
import os
import random

from PIL import Image, ImageDraw, ImageFilter

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "godot/games/inkstorm/art/textures")
N = 2048
INK, RED = (46, 27, 16), (150, 38, 24)
LETTERS = {  # strokes on a 4 x 6 grid
    "N": [[(0, 6), (0, 0), (4, 6), (4, 0)]], "E": [[(4, 0), (0, 0), (0, 6), (4, 6)], [(0, 3), (3, 3)]],
    "S": [[(4, 1), (3, 0), (1, 0), (0, 1), (0, 2), (1, 3), (3, 3), (4, 4), (4, 5), (3, 6), (1, 6), (0, 5)]], "W": [[(0, 0), (1, 6), (2, 2), (3, 6), (4, 0)]]}


def at(a, r):
    return N / 2 + r * math.sin(a), N / 2 - r * math.cos(a)


def rose(d, r, pale, letters=True):
    """Points in three orders, each half dark and half open, in rings of fine line."""
    w = max(2, int(N * 0.0022))
    for rr in (1.0, 0.965, 0.60, 0.36, 0.34):
        q = r * rr
        d.ellipse([N / 2 - q, N / 2 - q, N / 2 + q, N / 2 + q], outline=INK, width=w)
    for k in range(360):
        l = 0.90 if k % 10 == 0 else 0.93 if k % 5 == 0 else 0.948
        d.line([at(math.radians(k), r * 0.965), at(math.radians(k), r * l)], fill=INK, width=w)
    for n, off, long, waist in ((16, 0.5, 0.60, 0.17), (4, 0.5, 0.80, 0.21), (4, 0.0, 0.93, 0.24)):
        step = 2 * math.pi / n
        for k in range(n):
            a = (k + off) * step
            half = min(step / 2, math.pi / 4)
            tip, c = at(a, r * long), (N / 2, N / 2)
            for s, fill in ((-1, pale), (1, RED if n == 4 and off == 0 else INK)):
                d.polygon([tip, at(a + s * half * 0.98, r * waist * 0.72), c], fill=fill, outline=INK)
                d.line([tip, at(a + s * half * 0.98, r * waist * 0.72), c, tip], fill=INK, width=w)
    d.ellipse([N / 2 - r * .06, N / 2 - r * .06, N / 2 + r * .06, N / 2 + r * .06], fill=pale, outline=INK, width=w * 2)
    if letters:
        for k, ch in enumerate("NESW"):
            a = k * math.pi / 2
            cx, cy = at(a + 0.16, r * 0.80)
            u = r * 0.022
            for st in LETTERS[ch]:
                d.line([(cx + (x - 2) * u, cy + (y - 3) * u) for x, y in st], fill=INK, width=w * 3, joint="curve")


card = Image.new("RGB", (N, N), (226, 208, 168))
px = Image.effect_noise((N // 40, N // 40), 60).resize((N, N), Image.BICUBIC).convert("L")
random.seed(4)
card = Image.composite(card, Image.new("RGB", (N, N), (212, 190, 146)), px.point(lambda v: min(255, max(0, (v - 70) * 2))))
rose(ImageDraw.Draw(card), N * 0.485, (232, 216, 178))
card.resize((1024, 1024), Image.LANCZOS).save(os.path.join(OUT, "card.jpg"), quality=90)

# the printed rose: how much ink (R), how much red (G)
page = Image.new("RGB", (N, N), (255, 255, 255))
rose(ImageDraw.Draw(page), N * 0.485, (255, 255, 255))
r, g, b = page.split()
ink = r.point(lambda v: 255 - v)
red = Image.eval(g, lambda v: 0)
red.paste(255, mask=Image.composite(Image.new("L", (N, N), 255), Image.new("L", (N, N), 0), r.point(lambda v: 255 if 120 < v < 200 else 0)))
red = red.filter(ImageFilter.MedianFilter(9))
Image.merge("RGB", (ink, red, Image.new("L", (N, N), 0))).resize((512, 512), Image.LANCZOS).save(os.path.join(OUT, "rose.png"))
