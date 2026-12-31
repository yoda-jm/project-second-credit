"""Biosurge (game 34) models: the player's craft and what it buys, the machines that live in the hive, their five masters. Our own
designs. Materials are only names (view3d/bio_look.gd gives them metal and light: glow_k is the hive's, glow_c the player's);
helpers from prism_arena.py. Deterministic; output CC BY-SA 4.0.
Run: blender -b --factory-startup -P tools/blender/biosurge_machines.py -- godot/games/biosurge/art/models [name ...]

Seen from above: Blender X right, Y up the screen, Z towards the camera (Godot: X, -Z, Y). Units: metres of the game.
ship      nose +Y; mounts for the pods at (+-0.47, -0.1) and (0, -0.57)      pod_side (right wing), pod_rear, drone ("spin")
drifter   "body", "left", "right" (vanes that beat)     dart nose -Y ("body", "left", "right")     spinner ("body", "spin")
turret    "base", "head" (barrel -Y)     crab feet at +Y... "body", "left", "right"     worm_head (jaws +Y), worm_seg
pod       "body", "spin"     credit, power_*  ("body")    core  the reactor on an island ("body", "spin")
boss_1..5 "body", "core" at (0, -1.2), "jaw_l", "jaw_r", "arm_l", "arm_r", "spin_a", "spin_b"      chunk_0..3
"""
import math, os, random, sys
import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import prism_arena as A
from prism_arena import K, P, TAU, solid, turned, ring, bar

_n = 0
R = Matrix.Rotation
T = Matrix.Translation


def join(parts):
    global _n
    _n += 1
    return K.join(parts, "part_%d" % _n)


def mv(o, m):
    o.data.transform(m)
    if m.determinant() < 0:
        o.data.flip_normals()
    return o


def named(parts, name, at=(0, 0, 0)):
    o = join(parts)
    o.name = name
    o.data.transform(T(-Vector(at)))
    o.location = at
    return o


def out(name, parts):
    e = bpy.data.objects.new(name, None)
    bpy.context.collection.objects.link(e)
    P.export_glb(e, name, [(o, e) for o in parts])


def plan(half, z0, z1, m, bevel=0.02):
    """A plate seen from above, given by its right half from front to back."""
    return solid(half + [(-x, y) for x, y in reversed(half) if abs(x) > 1e-5], z0, z1, "z", m, bevel)


def side(pts, z0, z1, m, bevel=0.02, s=1):
    return solid([(s * x, y) for x, y in pts], z0, z1, "z", m, bevel)


def dome(r, h, m, at=(0, 0, 0), steps=28):
    return turned([(0, h), (r * 0.42, h * 0.93), (r * 0.74, h * 0.68), (r * 0.94, h * 0.34), (r, 0)], m, steps, at)


def lamp(r, at, m="glow_k", rim="hull_light"):
    """A round light in its rim, looking up."""
    return [turned([(0, 0.35 * r), (r * 0.6, 0.28 * r), (r, 0), (r, -0.4 * r)], m, 18, at), mv(ring(r * 1.18, r * 0.25, rim, 0, 18), T(at))]


def around(n, make, at=(0, 0, 0), off=0.0):
    o = []
    for k in range(n):
        for p in make(k):
            o.append(mv(p, T(at) @ R(TAU * (k + off) / n, 4, "Z")))
    return o


# ------------------------------------------------------------------------------------------------------------- the player

def ship():
    b = [plan([(0, 0.78), (0.05, 0.66), (0.10, 0.36), (0.17, 0.10), (0.18, -0.36), (0.12, -0.50), (0, -0.52)], -0.08, 0.10, "hull"),
         plan([(0, 0.62), (0.035, 0.52), (0.07, 0.30), (0.10, 0.06), (0.09, -0.30), (0, -0.36)], 0.08, 0.17, "hull_plate"),
         turned([(0, 0.055), (0.055, 0.045), (0.085, 0.0), (0.085, -0.05)], "glow_w", 20)]
    b[-1].data.transform(T((0, 0.16, 0.165)) @ Matrix.Diagonal((0.85, 2.1, 1.1, 1)))
    for s in (-1, 1):
        b.append(side([(0.14, 0.22), (0.26, 0.10), (0.56, -0.22), (0.60, -0.46), (0.52, -0.40), (0.30, -0.34), (0.14, -0.42)], -0.05, 0.045, "hull_light", 0.014, s))
        b.append(side([(0.20, 0.08), (0.27, 0.02), (0.47, -0.20), (0.47, -0.27), (0.29, -0.22), (0.20, -0.26)], 0.04, 0.075, "hull_dark", 0.01, s))
        b.append(side([(0.235, 0.135), (0.265, 0.125), (0.575, -0.215), (0.565, -0.25), (0.25, 0.085)], 0.048, 0.062, "glow_c", 0.0, s))
        b.append(side([(0.55, -0.12), (0.62, -0.16), (0.64, -0.52), (0.58, -0.56), (0.55, -0.44)], -0.10, 0.12, "hull", 0.014, s))
        b.append(bar((0.018, 0.20, 0.02), (s * 0.60, -0.36, 0.122), "glow_c", 0.003))
        b.append(bar((0.05, 0.42, 0.06), (s * 0.30, 0.10, -0.02), "hull_plate", 0.012))
        for q in (0.10,):
            e = turned([(0.02, 0.16), (0.075, 0.13), (0.085, 0.02), (0.07, -0.10), (0.055, -0.10)], "hull_dark", 20)
            b.append(mv(e, T((s * q, -0.48, 0.03)) @ R(math.pi / 2, 4, "X") @ R(math.pi, 4, "X")))
            b.append(mv(turned([(0, 0.0), (0.03, 0.008), (0.052, 0.02)], "glow_c", 16), T((s * q, -0.595, 0.03)) @ R(math.pi / 2, 4, "X")))
        b.append(side([(0.02, -0.18), (0.05, -0.20), (0.05, -0.46), (0.02, -0.50)], 0.14, 0.26, "hull_dark", 0.008, s))
    out("ship", [named(b, "craft")])


def pods():
    b = [side([(-0.04, 0.24), (0.06, 0.26), (0.13, 0.08), (0.13, -0.18), (0.05, -0.24), (-0.05, -0.18)], -0.06, 0.09, "hull", 0.014),
         bar((0.05, 0.30, 0.05), (0.09, 0.24, 0.02), "hull_plate", 0.01), bar((0.02, 0.22, 0.02), (0.04, 0.0, 0.095), "glow_c", 0.003)]
    out("pod_side", [named(b, "pod")])
    b = [plan([(0, 0.10), (0.10, 0.08), (0.12, -0.10), (0.05, -0.18), (0, -0.18)], -0.06, 0.08, "hull", 0.014), bar((0.06, 0.24, 0.06), (0, -0.22, 0.01), "hull_plate", 0.01),
         bar((0.10, 0.03, 0.02), (0, -0.02, 0.085), "glow_c", 0.003)]
    out("pod_rear", [named(b, "pod")])
    b = [dome(0.12, 0.11, "hull"), turned([(0, -0.05), (0.09, -0.04), (0.12, 0)], "hull_dark", 24)] + lamp(0.05, (0, 0, 0.11), "glow_c")
    s = [ring(0.20, 0.022, "hull_light", 0.02, 30), ring(0.20, 0.008, "glow_c", 0.042, 30)] + around(3, lambda k: [bar((0.08, 0.03, 0.02), (0.15, 0, 0.02), "hull_light", 0.004), bar((0.06, 0.10, 0.05), (0.21, 0, 0.02), "hull", 0.01)])
    out("drone", [named(b, "body"), named(s, "spin")])


# --------------------------------------------------------------------------------------------------------------- the hive

def drifter():
    """A floating mine-layer: an eye under a hood, two vanes that beat."""
    b = [dome(0.34, 0.20, "hull_dark"), turned([(0, -0.10), (0.24, -0.08), (0.34, 0)], "hull", 28), ring(0.34, 0.025, "hull_plate", 0.0, 32)] + lamp(0.12, (0, -0.06, 0.18))
    b += around(5, lambda k: [solid([(0.17, -0.025), (0.33, -0.05), (0.33, 0.05), (0.17, 0.025)], 0.10, 0.155, "z", "hull_light", 0.01)], (0, 0, 0), 0.25)
    b += around(5, lambda k: [bar((0.10, 0.018, 0.02), (0.26, 0, 0.158), "glow_k", 0.003)], (0, 0, 0), 0.25)
    w = []
    for s, n in ((-1, "left"), (1, "right")):
        v = [side([(0.28, 0.16), (0.44, 0.26), (0.62, 0.12), (0.60, -0.10), (0.46, -0.34), (0.48, -0.08), (0.30, -0.08)], -0.03, 0.03, "hull_light", 0.012, s),
             side([(0.42, 0.17), (0.54, 0.09), (0.53, -0.08), (0.49, -0.17), (0.50, 0.02), (0.40, 0.09)], 0.026, 0.045, "glow_k", 0.0, s)]
        w.append(named(v, n, (s * 0.30, 0.02, 0)))
    out("drifter", [named(b, "body")] + w)


def dart():
    b = [plan([(0, -0.56), (0.05, -0.42), (0.13, -0.08), (0.15, 0.18), (0.08, 0.36), (0, 0.38)], -0.07, 0.08, "hull_dark"),
         plan([(0, -0.44), (0.03, -0.34), (0.08, -0.04), (0.08, 0.16), (0, 0.24)], 0.07, 0.14, "hull", 0.014),
         plan([(0, -0.30), (0.022, -0.22), (0.035, 0.0), (0, 0.10)], 0.13, 0.156, "glow_k", 0.0),
         mv(turned([(0, 0.0), (0.04, 0.01), (0.065, 0.03)], "glow_k", 16), T((0, 0.40, 0.01)) @ R(-math.pi / 2, 4, "X"))]
    w = []
    for s, n in ((-1, "left"), (1, "right")):
        w.append(named([side([(0.10, 0.12), (0.30, 0.02), (0.42, -0.26), (0.46, 0.10), (0.38, 0.34), (0.12, 0.26)], -0.025, 0.03, "hull_light", 0.012, s),
                        side([(0.30, 0.05), (0.405, -0.16), (0.425, 0.08), (0.37, 0.24), (0.36, 0.08)], 0.027, 0.044, "glow_k", 0.0, s)], n, (s * 0.12, 0.18, 0)))
    out("dart", [named(b, "body")] + w)


def spinner():
    b = [dome(0.20, 0.17, "hull"), turned([(0, -0.08), (0.14, -0.06), (0.20, 0)], "hull_dark", 24)] + lamp(0.085, (0, 0, 0.165))
    blade = [(0.18, -0.10), (0.34, -0.19), (0.56, -0.10), (0.50, 0.0), (0.36, 0.0), (0.24, 0.10)]
    s = [ring(0.24, 0.03, "hull_plate", 0.03, 32)] + around(4, lambda k: [solid(blade, 0.0, 0.06, "z", "hull_light", 0.012), solid([(0.30, -0.145), (0.38, -0.155), (0.525, -0.085), (0.49, -0.045), (0.37, -0.10)], 0.055, 0.076, "z", "glow_k", 0.0)])
    out("spinner", [named(b, "body"), named(s, "spin")])


def turret():
    b = [turned([(0.0, 0.10), (0.36, 0.10), (0.44, 0.04), (0.58, 0.02), (0.60, -0.06), (0.60, -0.5)], "hull_dark", 6)]
    b += around(6, lambda k: [bar((0.16, 0.20, 0.05), (0.50, 0, 0.03), "hull", 0.014), bar((0.03, 0.12, 0.02), (0.50, 0, 0.062), "glow_k", 0.003)], (0, 0, 0), 0.5)
    h = [dome(0.32, 0.24, "hull", (0, 0, 0.10)), ring(0.32, 0.03, "hull_plate", 0.12, 32)] + lamp(0.10, (0, 0.05, 0.325))
    for s in (-1, 1):
        h.append(bar((0.09, 0.52, 0.10), (s * 0.13, -0.40, 0.20), "hull_light", 0.02))
        h.append(bar((0.025, 0.34, 0.02), (s * 0.13, -0.40, 0.258), "glow_k", 0.003))
        h.append(bar((0.13, 0.08, 0.13), (s * 0.13, -0.62, 0.20), "hull_dark", 0.016))
    out("turret", [named(b, "base"), named(h, "head")])


def crab():
    """A walker on the wall: faces -Y, clamps round the rail behind it."""
    b = [plan([(0, -0.34), (0.20, -0.30), (0.40, -0.08), (0.42, 0.16), (0.24, 0.34), (0, 0.38)], -0.08, 0.14, "hull_dark"),
         plan([(0, -0.24), (0.14, -0.22), (0.28, -0.05), (0.28, 0.12), (0.14, 0.24), (0, 0.26)], 0.13, 0.23, "hull", 0.02),
         bar((0.34, 0.03, 0.02), (0, 0.10, 0.234), "glow_k", 0.003), bar((0.12, 0.42, 0.12), (0, -0.44, 0.08), "hull_light", 0.024), bar((0.03, 0.30, 0.02), (0, -0.44, 0.146), "glow_k", 0.003)]
    for s in (-1, 1):
        b += lamp(0.06, (s * 0.15, -0.10, 0.23))
    w = []
    for s, n in ((-1, "left"), (1, "right")):
        o = []
        for y, d in ((-0.10, -0.16), (0.10, 0.02), (0.28, 0.20)):
            o.append(side([(0.34, y - 0.05), (0.56, y - 0.02 + d * 0.4), (0.72, y + 0.12 + d), (0.66, y + 0.30 + d), (0.58, y + 0.12 + d * 0.8), (0.34, y + 0.06)], -0.05, 0.06, "hull_light", 0.016, s))
            o.append(bar((0.10, 0.02, 0.02), (s * 0.46, y + d * 0.2, 0.063), "glow_k", 0.003))
        w.append(named(o, n, (s * 0.36, 0.08, 0)))
    out("crab", [named(b, "body")] + w)


def worm():
    b = [plan([(0, 0.40), (0.14, 0.38), (0.36, 0.16), (0.40, -0.10), (0.30, -0.34), (0, -0.38)], -0.14, 0.14, "hull_dark", 0.05),
         plan([(0, 0.26), (0.10, 0.25), (0.25, 0.10), (0.27, -0.08), (0.18, -0.26), (0, -0.28)], 0.13, 0.22, "hull", 0.03)]
    for s in (-1, 1):
        b.append(side([(0.10, 0.36), (0.26, 0.30), (0.34, 0.50), (0.22, 0.70), (0.24, 0.50)], -0.06, 0.08, "hull_plate", 0.016, s))
        b.append(side([(0.09, 0.14), (0.20, 0.03), (0.22, -0.06), (0.11, 0.02)], 0.215, 0.24, "glow_k", 0.0, s))
    b.append(bar((0.05, 0.26, 0.02), (0, -0.12, 0.228), "glow_k", 0.003))
    out("worm_head", [named(b, "body")])
    b = [turned([(0, 0.20), (0.16, 0.19), (0.30, 0.10), (0.36, 0.0), (0.30, -0.12), (0, -0.16)], "hull_dark", 26), ring(0.35, 0.035, "hull_light", 0.0, 30), ring(0.21, 0.02, "glow_k", 0.165, 26)]
    b += around(6, lambda k: [solid([(0.33, -0.07), (0.50, 0.02), (0.34, 0.06)], -0.03, 0.03, "z", "hull_plate", 0.01)])
    b += lamp(0.05, (0, 0, 0.20))
    out("worm_seg", [named(b, "body")])


def pod():
    """The hatchery: a caged furnace."""
    b = [dome(0.62, 0.50, "hull_dark"), turned([(0, -0.30), (0.40, -0.26), (0.62, 0)], "hull_dark", 32), turned([(0.0, 0.60), (0.20, 0.57), (0.30, 0.50), (0.32, 0.42)], "glow_k", 28), ring(0.34, 0.04, "hull_plate", 0.46, 32)]
    b += around(6, lambda k: [solid([(0.34, 0.50), (0.60, 0.34), (0.72, 0.05), (0.66, -0.04), (0.56, 0.26), (0.32, 0.42)], -0.07, 0.07, "y", "hull", 0.02), bar((0.03, 0.03, 0.20), (0.66, 0, 0.18), "glow_k", 0.004)])
    s = [ring(0.86, 0.05, "hull_light", 0.0, 48)] + around(6, lambda k: [bar((0.20, 0.26, 0.14), (0.86, 0, 0), "hull", 0.03), bar((0.04, 0.16, 0.02), (0.86, 0, 0.075), "glow_k", 0.003), solid([(0.94, -0.07), (1.08, 0), (0.94, 0.07)], -0.03, 0.03, "z", "hull_plate", 0.01)])
    out("pod", [named(b, "body"), named(s, "spin")])


def drops():
    o = [turned([(0, 0.05), (0.15, 0.05), (0.17, 0.03), (0.20, 0.03), (0.22, 0.0), (0.20, -0.03), (0, -0.05)], "hull_gold", 6), turned([(0, 0.075), (0.07, 0.072), (0.10, 0.05)], "glow_g", 6)]
    out("credit", [named(o, "body")])
    signs = {"gun": [[(-0.03, -0.10), (0.03, -0.10), (0.03, 0.04), (0.09, 0.04), (0.0, 0.14), (-0.09, 0.04), (-0.03, 0.04)]],
             "speed": [[(-0.09, -0.09), (0.0, -0.01), (0.09, -0.09), (0.09, -0.03), (0.0, 0.05), (-0.09, -0.03)], [(-0.09, 0.01), (0.0, 0.09), (0.09, 0.01), (0.09, 0.07), (0.0, 0.15), (-0.09, 0.07)]],
             "shield": [[(-0.09, 0.10), (0, 0.13), (0.09, 0.10), (0.08, -0.03), (0.0, -0.13), (-0.08, -0.03)]],
             "life": [[(-0.03, -0.11), (0.03, -0.11), (0.03, -0.03), (0.11, -0.03), (0.11, 0.03), (0.03, 0.03), (0.03, 0.11), (-0.03, 0.11), (-0.03, 0.03), (-0.11, 0.03), (-0.11, -0.03), (-0.03, -0.03)]]}
    for n, shapes in signs.items():
        o = [turned([(0, 0.05), (0.21, 0.05), (0.25, 0.08), (0.30, 0.06), (0.32, 0.0), (0.27, -0.06), (0, -0.07)], "hull", 8), ring(0.235, 0.012, "glow_c", 0.082, 8)]
        o += [solid([(x * 1.25, y * 1.25) for x, y in s], 0.045, 0.085, "z", "glow_w", 0.0) for s in shapes]
        out("power_" + n, [named(o, "body")])


def core():
    b = [turned([(0, 0.02), (0.62, 0.02), (0.70, 0.10), (0.84, 0.10), (0.90, 0.0), (0.90, -0.2)], "hull_dark", 8), ring(0.66, 0.02, "glow_a", 0.07, 8), dome(0.30, 0.34, "glow_b", (0, 0, 0.02)), ring(0.32, 0.04, "hull_plate", 0.06, 32)]
    s = around(3, lambda k: [solid([(0.34, -0.10), (0.62, -0.04), (0.62, 0.04), (0.34, 0.10)], 0.05, 0.10, "z", "hull_light", 0.012), solid([(0.36, 0.0), (0.44, 0.0), (0.40, 0.30), (0.10, 0.46), (0.08, 0.40), (0.33, 0.26)], -0.04, 0.04, "y", "hull", 0.012)])
    out("core", [named(b, "body"), named(s, "spin")])


# ---------------------------------------------------------------------------------------------------------- their masters

CY = -1.2


def heart(r=0.95, z=0.42):
    """What must be shot: a burning lens in an iris."""
    o = [turned([(0, 0.50 * r), (0.45 * r, 0.44 * r), (0.78 * r, 0.24 * r), (0.90 * r, 0.0), (0.90 * r, -0.2)], "glow_k", 44), ring(0.97 * r, 0.09 * r, "hull_plate", 0.0, 48), ring(0.52 * r, 0.025 * r, "hull_dark", 0.44 * r, 36)]
    o += around(8, lambda k: [solid([(0.80 * r, -0.10 * r), (1.22 * r, -0.17 * r), (1.22 * r, 0.17 * r), (0.80 * r, 0.10 * r)], -0.12 * r, 0.12 * r, "z", "hull_light", 0.02), bar((0.20 * r, 0.03 * r, 0.03), (1.05 * r, 0, 0.125 * r), "glow_k", 0.003)])
    for q in o:
        mv(q, T((0, 0, z)))
    e = named(o, "core")
    e.location = (0, CY, 0)
    return e


def deck(half, z, h, m, inset=0.0):
    return plan(half, z, z + h, m, 0.05)


def studs(rng, x0, x1, y0, y1, z, n):
    """Small machinery scattered on a deck."""
    o = []
    for k in range(n):
        x, y = rng.uniform(x0, x1), rng.uniform(y0, y1)
        w, d, h = rng.uniform(0.08, 0.26), rng.uniform(0.08, 0.26), rng.uniform(0.04, 0.16)
        for s in (-1, 1):
            o.append(bar((w, d, h), (s * x, y, z + h / 2), rng.choice(["hull", "hull_light", "hull_dark"]), 0.012))
            if k % 3 == 0:
                o.append(bar((w * 0.7, 0.02, 0.015), (s * x, y, z + h + 0.004), "glow_k", 0.0))
    return o


def fan(r, name, at):
    s = [ring(r, 0.06, "hull_light", 0.0, 40), dome(r * 0.24, r * 0.2, "hull_plate", (0, 0, 0.03))] + around(7, lambda k: [solid([(r * 0.2, -r * 0.10), (r * 0.95, -r * 0.26), (r * 0.95, r * 0.04), (r * 0.2, r * 0.10)], -0.03, 0.03, "z", "hull", 0.01)]) + [ring(r * 0.62, 0.02, "glow_k", 0.045, 36)]
    for q in s:
        mv(q, T(at))
    return named(s, name, at)


def well(r, at, z):
    return [turned([(r * 1.2, 0.0), (r * 1.16, 0.12), (r * 1.06, 0.12), (r * 1.02, -0.05), (0, -0.06)], "hull_dark", 40, (at[0], at[1], z)), mv(ring(r * 1.12, 0.018, "glow_k", 0.125, 40), T((at[0], at[1], z)))]


def boss_1():
    """The Gatekeeper: a broad crab of armour, two great pincers."""
    rng = random.Random(1)
    b = [deck([(0, 1.5), (1.2, 1.4), (2.3, 0.7), (2.5, -0.3), (1.7, -1.2), (1.2, -1.9), (0.9, -2.1), (0, -2.2)], -0.5, 0.75, "hull_dark"),
         deck([(0, 1.2), (1.0, 1.1), (1.9, 0.5), (2.0, -0.2), (1.35, -0.6), (1.15, -0.2), (0.6, 0.2), (0, 0.3)], 0.22, 0.28, "hull"),
         deck([(0, 1.0), (0.5, 0.95), (0.9, 0.6), (0.6, 0.45), (0, 0.5)], 0.48, 0.22, "hull_plate")] + studs(rng, 0.5, 1.7, 0.0, 0.9, 0.5, 12)
    for s in (-1, 1):
        b.append(side([(2.05, 0.45), (2.15, 0.45), (2.32, -0.25), (1.72, -1.0), (1.66, -0.95), (2.2, -0.24)], 0.25, 0.29, "glow_k", 0.0, s))
        b += lamp(0.16, (s * 1.45, 0.25, 0.5)) + lamp(0.10, (s * 1.75, -0.12, 0.5))
    parts = [named(b, "body"), heart()]
    for s, n in ((1, "_l"), (-1, "_r")):
        arm = [side([(2.2, 0.5), (3.3, 0.9), (4.0, 0.3), (4.1, -0.8), (3.6, -1.0), (3.5, -0.2), (3.0, 0.1), (2.2, -0.2)], -0.25, 0.25, "hull", 0.05, s), side([(2.7, 0.45), (3.3, 0.6), (3.7, 0.2), (3.75, -0.5), (3.65, -0.5), (3.55, 0.12), (3.2, 0.42), (2.7, 0.3)], 0.24, 0.29, "glow_k", 0.0, s),
               side([(3.5, -0.8), (4.15, -0.7), (4.3, -1.7), (3.7, -2.9), (3.8, -1.9)], -0.18, 0.2, "hull_light", 0.04, s), side([(3.3, -0.7), (3.5, -0.9), (3.45, -1.8), (3.2, -2.6), (3.0, -1.6)], -0.16, 0.18, "hull_light", 0.04, s), mv(dome(0.32, 0.3, "hull_plate"), T((s * 2.45, 0.2, 0.2)))]
        parts.append(named(arm, "arm" + n, (s * 2.3, 0.2, 0)))
        jaw = [side([(1.0, -1.9), (1.45, -1.6), (1.5, -2.4), (0.8, -3.2), (0.35, -3.3), (0.9, -2.7)], -0.2, 0.25, "hull_plate", 0.04, s), side([(1.2, -1.95), (1.3, -2.35), (0.8, -2.95), (1.1, -2.4)], 0.24, 0.29, "glow_k", 0.0, s)]
        parts.append(named(jaw, "jaw" + n, (s * 1.25, -1.8, 0)))
    out("boss_1", parts)


def boss_2():
    """The Manta: a flying wing with two lift fans."""
    rng = random.Random(2)
    b = [deck([(0, 1.2), (0.6, 1.0), (1.8, 1.1), (3.4, 0.6), (4.9, -0.9), (3.6, -0.7), (2.4, -1.1), (1.4, -1.6), (1.1, -2.2), (0.6, -2.6), (0, -2.6)], -0.3, 0.45, "hull_dark"),
         deck([(0, 0.9), (0.5, 0.75), (0.75, 0.2), (0.6, -0.1), (0, 0.0)], 0.12, 0.4, "hull"), deck([(0, 1.9), (0.12, 1.7), (0.22, 0.9), (0, 0.8)], -0.1, 0.35, "hull_light")] + studs(rng, 0.6, 1.3, 0.3, 0.9, 0.14, 7)
    parts = [heart(0.88)]
    for s, n in ((1, "a"), (-1, "b")):
        b += well(0.72, (s * 2.15, -0.05), 0.14)
        b.append(side([(3.1, 0.45), (3.4, 0.45), (4.65, -0.78), (4.35, -0.72), (3.3, 0.3)], 0.14, 0.19, "glow_k", 0.0, s))
        b.append(side([(2.95, 0.3), (3.2, 0.2), (3.75, -0.5), (3.2, -0.55)], 0.13, 0.25, "hull", 0.03, s))
        parts.append(fan(0.70, "spin_" + n, (s * 2.15, -0.05, 0.20)))
        jaw = [side([(0.9, -2.2), (1.3, -1.9), (1.45, -2.8), (1.0, -3.7), (1.05, -2.9)], -0.12, 0.2, "hull_plate", 0.04, s), side([(1.12, -2.25), (1.25, -2.2), (1.3, -2.8), (1.1, -3.3), (1.2, -2.8)], 0.19, 0.23, "glow_k", 0.0, s)]
        parts.append(named(jaw, "jaw" + ("_l" if s > 0 else "_r"), (s * 1.1, -2.1, 0)))
    b += [mv(bar((0.07, 0.6, 0.05), (0, 0, 0), "glow_k", 0.01), T((0, 0.5, 0.53)))]
    parts.append(named(b, "body"))
    out("boss_2", parts)


def boss_3():
    """The Lattice: hexagons locked round a hexagon, a gun on each."""
    def hexa(r, z0, z1, m, at, bevel=0.05):
        return mv(solid([(r * math.cos(TAU * (k + 0.5) / 6), r * math.sin(TAU * (k + 0.5) / 6)) for k in range(6)], z0, z1, "z", m, bevel), T(at))
    b = []
    for q, (x, y) in enumerate([(0, 0.55), (1.75, 0.3), (-1.75, 0.3), (0.9, -1.25), (-0.9, -1.25), (2.7, -1.25), (-2.7, -1.25), (3.5, 0.3), (-3.5, 0.3), (0.9, 1.7), (-0.9, 1.7), (2.65, 1.75), (-2.65, 1.75)]):
        big = 0.96
        if q in (3, 4):
            continue
        b += [hexa(big, -0.4, 0.05, "hull_dark", (x, y, 0)), hexa(big * 0.82, 0.03, 0.20 + 0.10 * (q % 3), "hull" if q % 2 else "hull_light", (x, y, 0)), mv(ring(big * 0.62, 0.03, "glow_k", 0.21 + 0.10 * (q % 3), 6), T((x, y, 0)) @ R(math.pi / 6, 4, "Z"))]
        b.append(mv(dome(0.26, 0.22, "hull_plate"), T((x, y, 0.2 + 0.10 * (q % 3)))))
    b.append(hexa(1.65, -0.45, 0.1, "hull_dark", (0, CY, 0)))
    parts = [named(b, "body"), heart(0.95, 0.30)]
    for s, n in ((1, "_l"), (-1, "_r")):
        arm = [hexa(0.62, -0.3, 0.12, "hull", (s * 4.6, -1.2, 0)), mv(ring(0.40, 0.03, "glow_k", 0.13, 6), T((s * 4.6, -1.2, 0)) @ R(math.pi / 6, 4, "Z")), bar((0.18, 1.4, 0.18), (s * 4.6, -2.0, 0.05), "hull_light", 0.03), bar((0.05, 1.0, 0.03), (s * 4.6, -2.1, 0.15), "glow_k", 0.004),
               side([(3.6, -0.3), (4.4, -0.8), (4.3, -1.3), (3.5, -0.7)], -0.1, 0.1, "hull_plate", 0.03, s)]
        parts.append(named(arm, "arm" + n, (s * 3.6, -0.4, 0)))
        parts.append(named([side([(1.5, -1.6), (2.0, -1.8), (1.7, -2.9), (1.0, -3.4), (1.35, -2.6)], -0.15, 0.2, "hull_light", 0.04, s), side([(1.6, -1.85), (1.75, -1.95), (1.55, -2.7), (1.2, -3.0), (1.5, -2.5)], 0.19, 0.24, "glow_k", 0.0, s)], "jaw" + n, (s * 1.6, -1.7, 0)))
    out("boss_3", parts)


def boss_4():
    """The Furnace: a drum with turbines at its sides, pipes that feed it."""
    rng = random.Random(4)
    b = [turned([(0, 0.45), (1.0, 0.45), (1.25, 0.35), (1.9, 0.30), (2.05, 0.15), (2.05, -0.5)], "hull_dark", 48, (0, 0.1, 0)), mv(ring(1.60, 0.10, "hull_light", 0.32, 60), T((0, 0.1, 0))), mv(ring(1.60, 0.03, "glow_k", 0.42, 60), T((0, 0.1, 0)))]
    b += around(12, lambda k: [] if 7 <= k <= 10 else [bar((0.45, 0.24, 0.20), (1.92, 0, 0.26), "hull", 0.03), bar((0.28, 0.03, 0.02), (1.92, 0, 0.366), "glow_k", 0.003)], (0, 0.1, 0))
    parts = [heart(1.0, 0.46)]
    for s, n in ((1, "a"), (-1, "b")):
        b.append(side([(1.7, 0.9), (4.2, 1.1), (4.5, 0.5), (4.5, -0.9), (4.0, -1.3), (1.7, -0.9)], -0.4, 0.15, "hull_dark", 0.05, s))
        b += well(0.92, (s * 3.2, -0.05), 0.15)
        parts.append(fan(0.90, "spin_" + n, (s * 3.2, -0.05, 0.22)))
        for q in (0, 1, 2):
            pts = [(s * (0.4 + q * 0.28), 0.9 + q * 0.12), (s * (0.6 + q * 0.3), 1.7 + q * 0.16), (s * (2.4 + q * 0.2), 1.75 + q * 0.18), (s * (3.0 + q * 0.3), 0.9)]
            for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
                d = Vector((x1 - x0, y1 - y0, 0))
                p = turned([(0.09, 0), (0.09, d.length)], "hull_light" if q != 1 else "hull_plate", 14)
                b.append(mv(p, T((x0, y0, 0.32)) @ d.to_track_quat("Z", "Y").to_matrix().to_4x4()))
                b.append(mv(dome(0.12, 0.12, "hull"), T((x1, y1, 0.32))))
        parts.append(named([bar((0.5, 1.5, 0.35), (s * 4.2, -1.6, 0), "hull", 0.05), bar((0.32, 0.5, 0.42), (s * 4.2, -2.3, 0), "hull_light", 0.05), bar((0.08, 1.0, 0.03), (s * 4.2, -1.5, 0.19), "glow_k", 0.004)], "arm" + ("_l" if s > 0 else "_r"), (s * 4.2, -0.8, 0)))
        parts.append(named([side([(0.95, -2.0), (1.6, -1.6), (1.7, -2.4), (1.1, -3.1), (0.6, -3.2), (1.05, -2.6)], -0.2, 0.25, "hull_plate", 0.05, s), side([(1.3, -1.95), (1.45, -2.35), (1.0, -2.85), (1.25, -2.35)], 0.24, 0.29, "glow_k", 0.0, s)], "jaw" + ("_l" if s > 0 else "_r"), (s * 1.3, -1.8, 0)))
    b += studs(rng, 0.2, 0.9, 0.1, 0.8, 0.45, 8)
    parts.append(named(b, "body"))
    out("boss_4", parts)


def boss_5():
    """The Heart: a burning sphere in a cage of ribs, shutters over it."""
    b = [turned([(0, 0.2), (1.5, 0.2), (1.75, 0.1), (1.8, -0.4)], "hull_dark", 40, (0, CY, 0))]
    for s in (-1, 1):
        for k in range(5):
            a = math.radians(-20 + k * 38)
            m = T((0, CY, 0)) @ R(a if s > 0 else math.pi - a, 4, "Z")
            rib = solid([(1.55, 0.1), (2.4, 0.75), (3.3 + 0.2 * k, 0.5), (3.9 + 0.2 * k, -0.4), (3.3 + 0.2 * k, 0.15), (2.4, 0.4), (1.6, -0.25)], -0.17, 0.17, "y", "hull_light" if k % 2 else "hull", 0.05)
            b.append(mv(rib, m))
            b.append(mv(solid([(1.75, 0.27), (2.4, 0.77), (3.2, 0.57), (3.2, 0.60), (2.4, 0.81), (1.75, 0.31)], -0.05, 0.05, "y", "glow_k", 0.0), m))
    b += [deck([(0, 2.4), (0.5, 2.1), (0.7, 1.0), (0.5, 0.3), (0, 0.3)], -0.2, 0.75, "hull_dark"), bar((0.10, 1.2, 0.04), (0, 1.2, 0.57), "glow_k", 0.01)]
    for s in (-1, 1):
        b += lamp(0.17, (s * 0.34, 0.75, 0.55)) + lamp(0.12, (s * 0.32, 1.4, 0.55))
    c = [turned([(1.15 * math.sin(a), 0.55 + 1.15 * math.cos(a) * 0.75) for a in [TAU * k / 28 for k in range(9)]], "glow_k", 48), ring(1.18, 0.10, "hull_plate", 0.40, 56)]
    c += around(6, lambda k: [solid([(1.20 * math.sin(a), 0.55 + 1.2 * math.cos(a) * 0.75) for a in [TAU * j / 32 for j in range(1, 9)]] + [(1.28 * math.sin(a), 0.58 + 1.28 * math.cos(a) * 0.78) for a in [TAU * j / 32 for j in range(8, 0, -1)]], -0.05, 0.05, "y", "hull_dark", 0.01)])
    core_ = named(c, "core")
    core_.location = (0, CY, 0)
    parts = [named(b, "body"), core_]
    for s, n in ((1, "_l"), (-1, "_r")):
        parts.append(named([side([(1.3, -2.6), (2.0, -2.0), (2.5, -3.0), (1.9, -4.2), (1.2, -4.4), (1.8, -3.3)], -0.2, 0.25, "hull_plate", 0.05, s), side([(1.75, -2.6), (1.95, -2.4), (2.2, -3.0), (1.75, -3.9), (1.95, -3.1)], 0.24, 0.29, "glow_k", 0.0, s)], "jaw" + n, (s * 1.7, -2.4, 0)))
        parts.append(named([side([(2.0, 1.2), (3.6, 1.7), (5.0, 0.8), (5.4, -0.8), (4.7, 0.3), (3.6, 0.9), (2.0, 0.6)], -0.25, 0.2, "hull", 0.05, s), side([(2.6, 1.1), (3.6, 1.35), (4.7, 0.65), (3.6, 1.2)], 0.19, 0.24, "glow_k", 0.0, s)], "arm" + n, (s * 2.0, 0.9, 0)))
    out("boss_5", parts)


def chunks():
    rng = random.Random(34)
    for k in range(4):
        n = 5 + k % 2
        pts = [(rng.uniform(0.09, 0.19) * 1.3 * math.cos(TAU * (i + rng.uniform(-0.3, 0.3)) / n), rng.uniform(0.09, 0.19) * math.sin(TAU * (i + rng.uniform(-0.3, 0.3)) / n)) for i in range(n)]
        o = [solid(pts, -0.03, 0.03, "z", "hull", 0.01), solid([(x * 0.6, y * 0.6) for x, y in pts], 0.0, 0.05, "z", "hull_light", 0.008)]
        out("chunk_%d" % k, [named(o, "chunk")])


ALL = {f.__name__: f for f in (ship, pods, drifter, dart, spinner, turret, crab, worm, pod, drops, core, boss_1, boss_2, boss_3, boss_4, boss_5, chunks)}

if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1:]
    K.OUT = os.path.abspath(argv[0])
    K.reset()
    for k, f in ALL.items():
        if len(argv) == 1 or k in argv[1:]:
            f()
            K.reset()
