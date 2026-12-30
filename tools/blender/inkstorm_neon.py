"""Inkstorm (game 14) models: the machined frame round the pool of black ink, the pen that draws light, the sparks that hunt it.
Our own designs. Materials are only names (view3d/ink_look.gd gives them metal and light); helpers from prism_arena.py.
Deterministic; output CC BY-SA 4.0.
Run: blender -b --factory-startup -P tools/blender/inkstorm_neon.py -- godot/games/inkstorm/art/models [name ...]

Blender X right, Y away from the player, Z up. The pool is 12.8 x 9.6, its surface at 0.
frame.glb   pen.glb ("body", "spin" turns about Z)   spark.glb, spark_super.glb ("body", "spin")
"""
import math, os, sys
import bpy
from mathutils import Matrix

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import prism_arena as A
from prism_arena import K, P, M, TAU, solid, turned, ring, bar

_n = 0


def join(parts, name):
    global _n
    _n += 1
    o = K.join(parts, "part_%d" % _n)
    o.name = name
    return o


def out(name, parts):
    e = bpy.data.objects.new(name, None)
    bpy.context.collection.objects.link(e)
    P.export_glb(e, name, [(o, e) for o in parts])


def frame():
    o = []
    W, H = 6.4, 4.8
    prof = [(0.02, -0.30), (0.02, 0.10), (0.08, 0.16), (0.20, 0.16), (0.24, 0.12), (0.30, 0.12), (0.34, 0.16), (0.52, 0.10), (0.62, -0.06), (0.62, -0.42), (0.30, -0.42)]
    for s in (-1, 1):
        for k in range(8):                                            # the long sides, in lengths
            a, b = -W + k * 1.6 + 0.012, -W + (k + 1) * 1.6 - 0.012
            o.append(solid([(s * (H + u), z) for u, z in prof], a, b, "x", "hull_dark", 0.014))
            m = (a + b) / 2
            o.append(bar((0.90, 0.11, 0.03), (m, s * (H + 0.43), 0.135), "hull_light", 0.012))
            o.append(bar((0.34, 0.035, 0.014), (m, s * (H + 0.43), 0.153), "glow_b" if k % 2 else "glow_a", 0.003))
            for q in (-0.6, 0.6):
                o.append(turned([(0, 0.145), (0.030, 0.143), (0.036, 0.13), (0.036, 0.09)], "hull_plate", 12, (m + q, s * (H + 0.43), 0)))
        for k in range(6):
            a, b = -H + k * 1.6 + 0.012, -H + (k + 1) * 1.6 - 0.012
            o.append(solid([(s * (W + u), z) for u, z in prof], a, b, "y", "hull_dark", 0.014))
            m = (a + b) / 2
            o.append(bar((0.11, 0.90, 0.03), (s * (W + 0.43), m, 0.135), "hull_light", 0.012))
            o.append(bar((0.035, 0.34, 0.014), (s * (W + 0.43), m, 0.153), "glow_a" if k % 2 else "glow_b", 0.003))
            for q in (-0.6, 0.6):
                o.append(turned([(0, 0.145), (0.030, 0.143), (0.036, 0.13), (0.036, 0.09)], "hull_plate", 12, (s * (W + 0.43), m + q, 0)))
        o.append(bar((2 * W + 0.5, 0.035, 0.03), (0, s * (H + 0.27), 0.125), "glow_a", 0.0))
        o.append(bar((0.035, 2 * H + 0.5, 0.03), (s * (W + 0.27), 0, 0.125), "glow_a", 0.0))
        for t in (-1, 1):                                             # corners: a drum with a lamp under glass
            x, y = s * (W + 0.32), t * (H + 0.32)
            o.append(turned([(0, 0.30), (0.20, 0.30), (0.24, 0.27), (0.24, 0.23), (0.40, 0.21), (0.46, 0.15), (0.46, -0.42)], "hull", 40, (x, y, 0)))
            o.append(ring(0.30, 0.022, "glow_b", 0.225, 40))
            o[-1].data.transform(Matrix.Translation((x, y, 0)))
            o.append(turned([(0, 0.36), (0.07, 0.35), (0.12, 0.315), (0.13, 0.29)], "glow_w", 24, (x, y, 0)))
            for k in range(8):
                c = bar((0.10, 0.05, 0.26), (0.47, 0, -0.10), "hull_light", 0.012)
                c.data.transform(Matrix.Translation((x, y, 0)) @ Matrix.Rotation(TAU * (k + 0.5) / 8, 4, "Z"))
                o.append(c)
    out("frame", [join(o, "frame")])


def pen():
    """A gyroscope with a white-hot point under it."""
    b = [turned([(0, 0.02), (0.02, 0.06), (0.045, 0.15), (0.06, 0.20), (0.05, 0.25), (0, 0.27)], "hull_plate", 24),
         turned([(0, 0.0), (0.016, 0.02), (0.024, 0.06), (0.018, 0.08)], "glow_w", 14), ring(0.056, 0.010, "glow_p", 0.205, 24),
         turned([(0, 0.31), (0.014, 0.30), (0.022, 0.275), (0.018, 0.255)], "glow_p", 12)]
    s = [ring(0.125, 0.014, "hull_light", 0.17, 36), ring(0.125, 0.006, "glow_p", 0.188, 36)]
    for k in range(3):
        c = bar((0.07, 0.018, 0.012), (0.088, 0, 0.17), "hull_light", 0.003)
        c.data.transform(Matrix.Rotation(TAU * k / 3, 4, "Z"))
        s.append(c)
    out("pen", [join(b, "body"), join(s, "spin")])


def spark(name, blades, size):
    """A saw of light: a hot heart and blades that turn about it."""
    b = [turned([(0, 0.05), (0.035, 0.035), (0.05, 0), (0.035, -0.035), (0, -0.05)], "glow_s", 18)]
    s = [ring(0.068, 0.012, "hull_plate", 0.0, 28)]
    for k in range(blades):
        c = solid([(0.06, -0.022), (0.10, -0.03), (0.165, 0.028), (0.10, 0.014), (0.06, 0.022)], -0.010, 0.010, "z", "hull_light", 0.003)
        d = solid([(0.105, -0.022), (0.158, 0.022), (0.105, 0.002)], -0.013, 0.013, "z", "glow_s", 0.0)
        for q in (c, d):
            q.data.transform(Matrix.Rotation(TAU * k / blades, 4, "Z"))
            s.append(q)
    for o in b + s:
        o.data.transform(Matrix.Scale(size, 4))
    out(name, [join(b, "body"), join(s, "spin")])


ALL = {"frame": frame, "pen": pen, "spark": lambda: spark("spark", 5, 1.0), "spark_super": lambda: spark("spark_super", 8, 1.45)}

if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1:]
    K.OUT = os.path.abspath(argv[0])
    K.reset()
    for k, f in ALL.items():
        if len(argv) == 1 or k in argv[1:]:
            f()
            K.reset()
