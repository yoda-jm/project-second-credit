"""Nova Wardens (game 25) models: a fleet of machines with neon hearts, the cannon on its rail, the frame of the glass they fight
over. Our own designs. Materials are only names (view3d/nova_look.gd gives them metal and light); helpers from
prism_arena.py.      Deterministic; output CC BY-SA 4.0.
Run: blender -b --factory-startup -P tools/blender/nova_fleet.py -- godot/games/novawardens/art/models [name ...]

Blender X right, Y away from the player, Z up. The invaders are drawn at twice their size (12 pixels = 1.2), the rest at 1 = 20 pixels.
squid, crab, octopus.glb   nodes "body", "left", "right" (limbs, turning about their own origin)
mothership.glb  "hull", "lights" (spins about Z)     cannon.glb  "base", "gun"     arena.glb  the frame, in the world's own place
bomb_*.glb  shot.glb     chunk_0..3.glb  what is left of an invader
"""
import math, os, random, sys
import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import prism_arena as A
from prism_arena import K, P, M, TAU, solid, turned, ring, bar


_n = 0


def join(parts):
    global _n
    _n += 1
    return K.join(parts, "part_%d" % _n)


def sym(half):
    """The right half of a front view, top to bottom, made whole."""
    return half + [(-x, z) for x, z in reversed(half) if abs(x) > 1e-5]


def plate(half, front, back, material, bevel=0.018):
    return solid(sym(half), front, back, "y", material, bevel)


def named(o, name, at=(0, 0, 0)):
    """Its origin goes to where it turns."""
    o.name = name
    o.data.transform(Matrix.Translation(-Vector(at)))
    o.location = at
    return o


def out(name, parts):
    e = bpy.data.objects.new(name, None)
    bpy.context.collection.objects.link(e)
    P.export_glb(e, name, [(o, e) for o in parts])


def flip(o):
    o.data.transform(Matrix.Scale(-1, 4, (1, 0, 0)))
    o.data.flip_normals()
    return o


def lens(x, z, r, y, material="glow_k", rim="hull_light"):
    """A round lamp in its rim, looking at us."""
    a = turned([(0, 0.03), (r * 0.6, 0.026), (r, 0.0), (r, -0.04)], material, 20)
    b = ring(r * 1.18, r * 0.24, rim, 0.0, 20)
    o = join([a, b])
    o.data.transform(Matrix.Translation((x, y, z)) @ Matrix.Rotation(math.pi / 2, 4, "X"))
    return o


# ------------------------------------------------------------------------------------------------------------- the fleet

def squid():
    """The lancer: a tall hood over one burning slit, and two blades that open and shut."""
    b = [plate([(0, 0.44), (0.10, 0.40), (0.24, 0.20), (0.33, -0.02), (0.30, -0.14), (0.16, -0.20), (0, -0.22)], -0.12, 0.16, "hull_dark"),
         plate([(0, 0.40), (0.07, 0.36), (0.19, 0.17), (0.25, 0.0), (0.20, -0.06), (0.10, 0.03), (0.055, 0.10), (0.0, 0.12)], -0.19, -0.10, "hull"),
         plate([(0.0, 0.02), (0.05, -0.01), (0.13, -0.09), (0.10, -0.14), (0.0, -0.17)], -0.165, -0.10, "glow_k", 0.01),
         bar((0.022, 0.03, 0.20), (0, -0.195, 0.24), "glow_k", 0.004),
         turned([(0, 0.52), (0.012, 0.50), (0.02, 0.42), (0.02, 0.38)], "hull_light", 10)]
    for s in (-1, 1):
        fin = solid([(s * 0.22, 0.22), (s * 0.40, 0.02), (s * 0.42, -0.16), (s * 0.33, -0.05), (s * 0.27, 0.05)], -0.05, 0.05, "y", "hull_plate", 0.012)
        b.append(fin)
        b.append(solid([(s * 0.325, 0.10), (s * 0.415, -0.01), (s * 0.43, -0.13), (s * 0.40, -0.04)], -0.062, -0.045, "y", "glow_k", 0.0))
    limbs = []
    for s, n in ((-1, "left"), (1, "right")):
        leg = [solid([(s * 0.06, -0.16), (s * 0.20, -0.14), (s * 0.27, -0.28), (s * 0.20, -0.46), (s * 0.17, -0.30), (s * 0.09, -0.24)], -0.07, 0.05, "y", "hull_light", 0.012),
               solid([(s * 0.115, -0.185), (s * 0.18, -0.175), (s * 0.232, -0.28), (s * 0.205, -0.36), (s * 0.185, -0.27), (s * 0.125, -0.22)], -0.083, -0.06, "y", "glow_k", 0.0)]
        limbs.append(named(join(leg), n, (s * 0.12, 0, -0.16)))
    out("squid", [named(join(b), "body")] + limbs)


def crab():
    """The breaker: a low, wide hull with two lamps, and pincers that rise and fall."""
    b = [plate([(0, 0.22), (0.18, 0.24), (0.34, 0.12), (0.40, -0.02), (0.30, -0.18), (0.12, -0.24), (0, -0.20)], -0.12, 0.18, "hull_dark"),
         plate([(0, 0.17), (0.15, 0.19), (0.28, 0.09), (0.32, 0.01), (0.22, 0.035), (0.10, 0.00), (0.0, 0.00)], -0.20, -0.10, "hull"),
         plate([(0, -0.08), (0.12, -0.09), (0.24, -0.06), (0.22, -0.13), (0.10, -0.18), (0.0, -0.15)], -0.18, -0.10, "hull_plate"),
         bar((0.34, 0.03, 0.028), (0, -0.155, -0.035), "glow_k", 0.004)]
    for s in (-1, 1):
        b.append(lens(s * 0.15, 0.085, 0.052, -0.205))
        b.append(solid([(s * 0.10, 0.20), (s * 0.15, 0.20), (s * 0.23, 0.40), (s * 0.20, 0.41)], -0.03, 0.03, "y", "hull_light", 0.008))
        b.append(turned([(0, 0.03), (0.021, 0.021), (0.03, 0), (0.021, -0.021), (0, -0.03)], "glow_k", 12, (s * 0.215, 0, 0.42)))
        b.append(solid([(s * 0.10, -0.20), (s * 0.20, -0.18), (s * 0.24, -0.34), (s * 0.17, -0.30)], -0.06, 0.06, "y", "hull_light", 0.012))
    limbs = []
    for s, n in ((-1, "left"), (1, "right")):
        arm = [solid([(s * 0.33, 0.07), (s * 0.46, 0.13), (s * 0.60, 0.30), (s * 0.56, 0.36), (s * 0.50, 0.30), (s * 0.485, 0.35), (s * 0.44, 0.27), (s * 0.40, 0.14), (s * 0.32, -0.04)][::1], -0.07, 0.07, "y", "hull_light", 0.012),
               solid([(s * 0.43, 0.15), (s * 0.475, 0.17), (s * 0.565, 0.295), (s * 0.545, 0.315), (s * 0.475, 0.24)], -0.084, -0.06, "y", "glow_k", 0.0),
               solid([(s * 0.36, 0.0), (s * 0.50, 0.02), (s * 0.58, -0.10), (s * 0.55, -0.22), (s * 0.49, -0.10), (s * 0.36, -0.07)], -0.05, 0.05, "y", "hull_plate", 0.012)]
        limbs.append(named(join(arm), n, (s * 0.34, 0, 0.02)))
    out("crab", [named(join(b), "body")] + limbs)


def octopus():
    """The bulwark: a heavy dome with a row of eyes, on thick jointed legs."""
    dome = [(0, 0.34)] + [(0.46 * math.sin(a), 0.02 + 0.32 * math.cos(a)) for a in (0.35, 0.7, 1.05, 1.35, 1.57)] + [(0.50, -0.08), (0.42, -0.17), (0.0, -0.17)]
    b = [plate(dome, -0.12, 0.20, "hull_dark"),
         plate([(0, 0.30)] + [(0.40 * math.sin(a), 0.03 + 0.265 * math.cos(a)) for a in (0.4, 0.8, 1.15, 1.45)] + [(0.40, 0.045), (0.30, 0.07), (0.0, 0.08)], -0.20, -0.10, "hull"),
         plate([(0, -0.055), (0.30, -0.055), (0.44, -0.03), (0.44, -0.09), (0.36, -0.14), (0.0, -0.14)], -0.19, -0.10, "hull_plate"),
         plate([(0, 0.06), (0.29, 0.05), (0.39, 0.025), (0.39, -0.015), (0.29, -0.035), (0.0, -0.035)], -0.15, -0.10, "glow_dim", 0.006)]
    for x in (-0.26, -0.13, 0.0, 0.13, 0.26):
        b.append(turned([(0, 0.02), (0.03, 0.014), (0.04, 0.0), (0.04, -0.03)], "glow_k", 14))
        b[-1].data.transform(Matrix.Translation((x, -0.155, 0.011)) @ Matrix.Rotation(math.pi / 2, 4, "X"))
    for x in (-0.18, 0.18):
        b.append(bar((0.05, 0.02, 0.12), (x, -0.205, 0.17), "glow_k", 0.004))
    limbs = []
    for s, n in ((-1, "left"), (1, "right")):
        leg = []
        for x0, x1, w in ((0.10, 0.14, 0.055), (0.30, 0.42, 0.065)):
            leg.append(solid([(s * (x0 - w), -0.15), (s * (x0 + w), -0.15), (s * (x1 + w), -0.29), (s * (x1 + w * 0.5), -0.42), (s * (x1 - w * 0.9), -0.42), (s * (x1 - w), -0.29)], -0.09, 0.07, "y", "hull_light", 0.014))
            leg.append(bar((0.075, 0.03, 0.022), (s * x1, -0.095, -0.37), "glow_k", 0.003))
        limbs.append(named(join(leg), n, (s * 0.20, 0, -0.14)))
    out("octopus", [named(join(b), "body")] + limbs)


def mothership():
    hull = [turned([(0, 0.30), (0.10, 0.29), (0.20, 0.24), (0.26, 0.15), (0.30, 0.13), (0.52, 0.085), (0.60, 0.03), (0.60, 0.0), (0.52, -0.03), (0.28, -0.11), (0.0, -0.13)], "hull", 48),
            ring(0.605, 0.018, "hull_light", 0.015, 60), ring(0.30, 0.014, "hull_plate", 0.135, 48),
            turned([(0, -0.17), (0.12, -0.16), (0.17, -0.125), (0.17, -0.10)], "glow_m", 32)]
    for k in range(24):                                                               # plates on the rim
        o = bar((0.055, 0.15, 0.012), (0, 0.43, 0.105), "hull_dark", 0.004)
        o.data.transform(Matrix.Rotation(TAU * k / 24, 4, "Z") @ Matrix.Translation((0, 0.43, 0.108)) @ Matrix.Rotation(-0.20, 4, "X") @ Matrix.Translation((0, -0.43, -0.105)))
        hull.append(o)
    hull.append(turned([(0, 0.325), (0.07, 0.315), (0.13, 0.28), (0.15, 0.245)], "glow_m", 28))
    lights = []
    for k in range(12):
        o = turned([(0, 0.03), (0.02, 0.02), (0.028, 0), (0.02, -0.02), (0, -0.03)], "glow_m" if k % 3 else "glow_w", 10)
        o.data.transform(Matrix.Translation((0.60 * math.cos(TAU * k / 12), 0.60 * math.sin(TAU * k / 12), 0.015)))
        lights.append(o)
    out("mothership", [named(join(hull), "hull"), named(join(lights), "lights")])


# ----------------------------------------------------------------------------------------------------------- the defence

def cannon():
    base = [solid(sym([(0.16, 0.02), (0.27, -0.03), (0.34, -0.12), (0.34, -0.20), (0.0, -0.20)]), -0.20, 0.20, "y", "hull"),
            solid(sym([(0.13, 0.0), (0.22, -0.045), (0.28, -0.11), (0.0, -0.11)]), -0.225, 0.20, "y", "hull_dark", 0.01),
            bar((0.44, 0.02, 0.018), (0, -0.232, -0.14), "glow_c", 0.003)]
    for s in (-1, 1):
        base.append(bar((0.08, 0.46, 0.09), (s * 0.29, 0, -0.17), "hull_dark", 0.016))
        base.append(bar((0.05, 0.012, 0.03), (s * 0.29, -0.236, -0.17), "glow_w", 0.002))
    gun = [turned([(0, 0.05), (0.09, 0.05), (0.12, 0.02), (0.12, -0.05)], "hull_light", 28),
           bar((0.045, 0.045, 0.30), (0, 0, 0.16), "glow_c", 0.006)]
    for s in (-1, 1):
        gun.append(solid([(s * 0.03, 0.0), (s * 0.085, 0.0), (s * 0.075, 0.16), (s * 0.055, 0.34), (s * 0.03, 0.36)], -0.05, 0.05, "y", "hull_plate", 0.008))
        gun.append(bar((0.05, 0.13, 0.03), (s * 0.055, 0, 0.12), "hull_dark", 0.005))
        gun.append(bar((0.045, 0.12, 0.03), (s * 0.052, 0, 0.23), "hull_dark", 0.005))
    out("cannon", [named(join(base), "base"), named(join(gun), "gun", (0, 0, 0.0))])


def arena():
    """The frame about the field, a tray of black glass seen from above: made lying down as prism_arena.py makes its own, then set
    up so that its floor faces us. x 0..11.2, height 1.2..11.8; the glass is 0.6 behind the plane of play."""
    o = []
    for side in (-1, 1):
        r = join(A.rail(-5.3, 5.3, side))
        r.data.transform(Matrix.Translation((-side * 0.6, 0, 0)))
        o.append(r)
    r = join(A.rail(-5.9, 5.9, 1))
    r.data.transform(Matrix.Translation((0, -1.2, 0)) @ Matrix.Rotation(math.pi / 2, 4, "Z"))
    o.append(r)
    for sx in (-1, 1):
        for y in (5.72, -5.3):
            c, r = (sx * 6.32, y, 0), 0.62
            o.append(turned([(0, 0.72), (r * .62, 0.72), (r * .72, 0.66), (r * .72, 0.60), (r, 0.52), (r, -0.5), (r * .7, -1.0), (0, -1.0)], "hull_dark", 8, c))
            o.append(turned([(r * .50, 0.722), (r * .50, 0.75), (r * .42, 0.75), (r * .42, 0.722)], "glow_w", 32, c))
            o.append(turned([(0, 0.76), (r * .2, 0.76), (r * .26, 0.73), (r * .26, 0.70)], "hull_light", 24, c))
            o.append(turned([(r * 1.02, 0.30), (r * 1.02, 0.36), (r * .9, 0.36)], "glow_b", 8, c))
    # the near side: the track the cannon rides
    o.append(solid([(-5.02, -1.0), (-5.02, 0.36), (-5.09, 0.43), (-5.40, 0.43), (-5.52, 0.30), (-5.52, -1.0)], -5.75, 5.75, "x", "hull_dark", 0.012))
    for k in range(10):
        x = -5.2 + k * 11.5 / 10 + 0.02
        o.append(bar((1.02, 0.26, 0.05), (x, -5.25, 0.435), "hull_light", 0.014))
        for q in (-0.42, 0.42):
            o.append(turned([(0, 0.475), (0.03, 0.475), (0.038, 0.468), (0.038, 0.45)], "hull_plate", 12, (x + q, -5.25, 0)))
    o.append(bar((11.5, 0.03, 0.05), (0, -5.012, 0.22), "glow_c", 0.0))
    o.append(bar((11.5, 0.03, 0.03), (0, -5.53, 0.24), "glow_b", 0.0))
    f = join(o)
    f.data.transform(Matrix.Translation((5.6, 0.60, 6.5)) @ Matrix.Rotation(math.pi / 2, 4, "X"))
    out("arena", [named(f, "arena")])


def projector():
    """What a shield stands on: a slab that floats over the glass, 22 pixels wide."""
    o = [solid(sym([(0.52, 0.0), (0.60, -0.05), (0.60, -0.10), (0.0, -0.10)]), -0.16, 0.16, "y", "hull"),
         bar((0.98, 0.20, 0.012), (0, 0, 0.004), "glow_c", 0.002)]
    out("projector", [named(join(o), "projector")])


# ----------------------------------------------------------------------------------------------------------- what is shot

def shots():
    out("shot", [named(join([turned([(0, 0.20), (0.02, 0.14), (0.028, 0.0), (0.02, -0.16), (0, -0.22)], "glow_c", 14)]), "shot")])
    a = [ring(0.075, 0.018, "glow_o", 0.0, 22)]
    a[0].data.transform(Matrix.Rotation(math.pi / 2, 4, "X"))
    a.append(turned([(0, 0.05), (0.035, 0.035), (0.05, 0), (0.035, -0.035), (0, -0.05)], "glow_o", 14))
    for k in range(3):
        c = bar((0.05, 0.05, 0.06), (0, 0, 0.09), "hull_light", 0.01)
        c.data.transform(Matrix.Rotation(TAU * k / 3, 4, "Y"))
        a.append(c)
    out("bomb_rolling", [named(join(a), "bomb")])
    a = [turned([(0, -0.20), (0.03, -0.10), (0.03, 0.0), (0, 0.02)], "glow_r", 14), turned([(0.0, 0.14), (0.02, 0.13), (0.045, 0.02), (0.045, -0.02), (0.02, -0.05), (0, -0.05)], "hull_light", 16)]
    for k in range(4):
        c = bar((0.012, 0.07, 0.10), (0, 0.055, 0.10), "hull_plate", 0.003)
        c.data.transform(Matrix.Rotation(TAU * k / 4, 4, "Z"))
        a.append(c)
    out("bomb_plunger", [named(join(a), "bomb")])
    z = [(0.0, 0.20), (0.06, 0.10), (-0.05, 0.03), (0.05, -0.06), (-0.04, -0.12), (0.0, -0.22)]
    a = []
    for (x0, z0), (x1, z1) in zip(z, z[1:]):
        d = Vector((x1 - x0, 0, z1 - z0))
        c = bar((0.026, 0.026, d.length + 0.02), (0, 0, 0), "glow_y", 0.004)
        c.data.transform(Matrix.Translation(((x0 + x1) / 2, 0, (z0 + z1) / 2)) @ Matrix.Rotation(math.atan2(d.x, d.z), 4, "Y"))
        a.append(c)
    out("bomb_squiggly", [named(join(a), "bomb")])


def chunks():
    rng = random.Random(77)
    for k in range(4):
        n = 5 + k % 2
        pts = []
        for i in range(n):
            a = TAU * (i + rng.uniform(-0.3, 0.3)) / n
            r = rng.uniform(0.07, 0.15)
            pts.append((r * math.cos(a) * 1.3, r * math.sin(a)))
        o = [solid(pts, -0.022, 0.022, "y", "hull", 0.008)]
        o.append(solid([(x * 0.62, z * 0.62) for x, z in pts], -0.038, 0.0, "y", "hull_light", 0.006))
        if k % 2:
            o.append(bar((0.11, 0.05, 0.02), (0, -0.02, 0), "glow_k", 0.003))
        out("chunk_%d" % k, [named(join(o), "chunk")])


ALL = {"squid": squid, "crab": crab, "octopus": octopus, "mothership": mothership, "cannon": cannon, "arena": arena, "projector": projector, "shots": shots, "chunks": chunks}

if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1:]
    K.OUT = os.path.abspath(argv[0])
    K.reset()
    for k, f in ALL.items():
        if len(argv) == 1 or k in argv[1:]:
            f()
            K.reset()
