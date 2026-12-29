"""Nightbite (game 12) models: the parts of a neon sign as a sign maker would build them, and the blown glass creatures that
run about on it. Our own designs. The brass and steel are CC0 scans laid on by view3d/night_photo.gd by the materials' names,
with a baked wear mask (photoreal.py); the glass is worked out in shaders/glass_body.gdshader.
Deterministic; output CC BY-SA 4.0.
Run: blender -b --factory-startup -P tools/blender/nightbite_models.py -- godot/games/nightbite/art [name ...]

Units: 1 = one cell of the maze, about 60 mm. Blender X, Y = the sign's face (Y up on the wall), Z = out from the wall
(Godot: X, -Z, Y).
pellet.glb   a small bulb in its brass socket (bulb_glass, brass)         power.glb  a marquee globe in a ribbed brass cup
clip.glb     what holds the tube off the sheet: a glass post, a clip and its wire       bushing.glb  where a tube goes through the sheet
hood.glb     over the ways out at the sides, open towards +X
hero.glb     "jaw_l" and "jaw_r" (turn about Z, at the origin; it faces -Y), "filament", "pin"
spook.glb    "body", "eye_l", "eye_r", "pupil_l", "pupil_r" (it stands along Y, its face towards Z)
fruit_0..3   cherries, pear, orange, plum: blown glass with a brass stalk
"""
import bpy, bmesh, math, os, sys
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import blastyard_models as K
from blastyard_models import mat, tube, join, reset
import photoreal as P

TAU = 2 * math.pi
ART = "."


def M(name):
    return mat(name, (0.5, 0.5, 0.5))


def up(profile, material, segs=40, at=(0, 0, 0), smooth=40):
    return P.turned(at, (0, 0, 1), profile, material, segs=segs, smooth=smooth)


def mesh(name, verts, faces, material, smooth=60):
    me = bpy.data.meshes.new(name)
    me.from_pydata([tuple(v) for v in verts], [], faces)
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    return K.finish(o, material, smooth=smooth)


def bake(objs, name, size=256):
    P.bake(objs, os.path.join(ART, "textures", "mask_%s.jpg" % name), size, wide=0.12, edge=0.008, tight=0.02, samples=32)


def globe(z0, r, neck, material, segs=32):
    """A bulb: a neck, then a ball of radius r."""
    a0 = math.asin(min(neck / r, 1.0))
    pts = [(z0, 0.0), (z0, neck)]
    zc = z0 + r * math.cos(a0) + 0.02
    for k in range(17):
        a = math.pi - a0 - (math.pi - a0) * k / 16
        pts.append((zc + r * math.cos(a), r * math.sin(a) if k < 16 else 0.0))
    return up(pts, material, segs, smooth=80)


def pellet():
    brass = M("nickel")
    s = up([(0, 0.0), (0, 0.125), (0.012, 0.13), (0.026, 0.122), (0.03, 0.088), (0.04, 0.078), (0.046, 0.083), (0.054, 0.076), (0.062, 0.083), (0.07, 0.076), (0.078, 0.083), (0.088, 0.078), (0.092, 0.066), (0.092, 0.0)], brass, 28)
    stem = up([(0.085, 0.0), (0.085, 0.03), (0.1, 0.022), (0.14, 0.012), (0.15, 0.0)], M("tungsten"), 12)
    parts = [s, stem, K.rod((0.02, 0, 0.08), (0.032, 0, 0.21), 0.0028, brass, verts=6), K.rod((-0.02, 0, 0.08), (-0.032, 0, 0.21), 0.0028, brass, verts=6)]
    wire = [(-0.032 + 0.064 * i / 40, 0.005 * math.sin(i * 1.3), 0.21 + 0.005 * math.cos(i * 1.3) + 0.012 * math.sin(math.pi * i / 40)) for i in range(41)]
    parts.append(tube(wire, [0.0014] * 41, M("tungsten"), verts=4, name="f"))
    o = join(parts, "pellet")
    bake([o], "pellet", 128)
    pear = [(0.085, 0.0), (0.085, 0.062), (0.1, 0.064), (0.12, 0.071), (0.145, 0.083), (0.17, 0.091), (0.195, 0.094), (0.22, 0.09), (0.245, 0.077), (0.265, 0.055), (0.276, 0.03), (0.28, 0.0)]
    b = join([up(pear, M("bulb_glass"), 22, smooth=80)], "bulb")
    P.export_glb(o, "pellet", [(b, o)])


def power():
    brass = M("brass_fit")
    prof = [(0, 0.0), (0, 0.36), (0.02, 0.37), (0.04, 0.36), (0.05, 0.3), (0.1, 0.27), (0.13, 0.28), (0.15, 0.3), (0.165, 0.3), (0.17, 0.285), (0.12, 0.2), (0.11, 0.0)]
    parts = [up(prof, brass, 48)]
    for k in range(6):
        a = TAU * k / 6 + 0.3
        parts += P.screw((0.33 * math.cos(a), 0.33 * math.sin(a), 0.035), 0.022, brass, brass, turn=a * 1.7)
    o = join(parts, "power")
    bake([o], "power", 256)
    b = join([globe(0.11, 0.26, 0.13, M("bulb_glass"), 40)], "bulb")
    P.export_glb(o, "power", [(b, o)])


def clip():
    steel, copper = M("nickel"), M("brass_fit")
    post = [up([(0, 0.0), (0, 0.075), (0.01, 0.08), (0.02, 0.072), (0.024, 0.04), (0.03, 0.03), (0.15, 0.026), (0.17, 0.03), (0.19, 0.05), (0.2, 0.052), (0.206, 0.045), (0.206, 0.0)], steel, 20)]
    post += P.screw((0.05, 0, 0.018), 0.013, steel, steel, turn=0.6)
    saddle = []
    for i in range(25):                    # a spring clip round the tube, open at the top; the tube runs along X
        a = math.radians(-90 - 118 + 236 * i / 24)
        saddle.append((0.0, 0.077 * math.cos(a), 0.3 + 0.077 * math.sin(a)))
    for x in (-0.022, 0.0, 0.022):
        post.append(tube([(x, y, z) for _, y, z in saddle], [0.0085] * 25, steel, verts=8, name="c"))
    wire = []
    for i in range(65):                    # and copper wire twisted over it
        a = TAU * 2 * i / 64
        wire.append((0.045 + 0.022 * i / 64, 0.0755 * math.cos(a), 0.3 + 0.0755 * math.sin(a)))
    post.append(tube(wire, [0.0045] * 65, copper, verts=6, name="w"))
    o = join(post, "clip")
    bake([o], "clip", 256)
    P.export_glb(o, "clip")


def bushing():
    white = M("porcelain")
    cup = up([(0, 0.0), (0, 0.142), (0.006, 0.15), (0.03, 0.152), (0.04, 0.146), (0.046, 0.128), (0.056, 0.121), (0.115, 0.117), (0.13, 0.112), (0.137, 0.103), (0.134, 0.095), (0.09, 0.09), (0.09, 0.0)], white, 56)
    boot = up([(0.09, 0.0), (0.09, 0.094), (0.15, 0.09), (0.17, 0.086), (0.2, 0.082), (0.206, 0.078), (0.206, 0.0)], M("rubber"), 40)
    o = join([cup, boot], "bushing")
    bake([o], "bushing", 128)
    P.export_glb(o, "bushing")


def bolt():
    brass = M("steel")
    o = join(P.nut((0, 0, 0), (0, 0, 1), 0.1, brass, turn=0.4), "bolt")
    bake([o], "bolt", 128)
    P.export_glb(o, "bolt")


def hood():
    """A half pipe of brass over the way out at the side of the sign: in at one side, out at the other. Open towards +X."""
    brass = M("brass_fit")
    v, f, S = [], [], 24
    prof = [(1.35, 0.60), (1.37, 0.63), (1.35, 0.66), (1.31, 0.645), (1.27, 0.62), (0.75, 0.62), (0.73, 0.64), (0.69, 0.64), (0.67, 0.62), (0.12, 0.62), (0.03, 0.57), (0.0, 0.48), (0.0, 0.0)]
    inner = [(1.35, 0.60), (0.1, 0.58), (0.06, 0.0)]
    for rows in (prof, inner):
        base = len(v)
        for x, r in rows:
            for k in range(S + 1):
                a = math.pi * k / S
                v.append((x, -r * math.cos(a), r * math.sin(a) * 1.45))
        for i in range(len(rows) - 1):
            for k in range(S):
                q = base + i * (S + 1) + k
                f.append((q, q + 1, q + S + 2, q + S + 1) if rows is prof else (q, q + S + 1, q + S + 2, q + 1))
    me = bpy.data.meshes.new("h")
    me.from_pydata(v, [], f)
    o = bpy.data.objects.new("h", me)
    bpy.context.scene.collection.objects.link(o)
    parts = [K.finish(o, brass, smooth=50)]
    for s in (-1, 1):                       # its feet, screwed down
        bpy.ops.mesh.primitive_cube_add(size=1, location=(0.7, s * 0.74, 0.02))
        c = bpy.context.active_object
        c.scale = (1.2, 0.26, 0.04)
        bpy.ops.object.transform_apply(scale=True, location=True)
        parts.append(K.finish(c, brass, 0.012, 2, 30))
        for x in (0.25, 1.1):
            parts += P.screw((x, s * 0.77, 0.04), 0.06, brass, brass, turn=x * 5 + s)
    o = join(parts, "hood")
    bake([o], "hood", 512)
    P.export_glb(o, "hood")


def hero():
    glass, brass, glow = M("hero_glass"), M("brass_fit"), M("hero_glow")
    R = 0.43
    jaws = []
    for sx, name in ((-1, "jaw_l"), (1, "jaw_r")):
        v, f = [], []
        N, L = 28, 28                       # half a ball: x of one sign
        for i in range(N + 1):
            a = math.pi * i / N
            for j in range(L + 1):
                b = math.pi * j / L
                v.append((sx * R * math.sin(a) * math.sin(b), -R * math.sin(a) * math.cos(b), R * math.cos(a)))
        for i in range(N):
            for j in range(L):
                q = i * (L + 1) + j
                f.append((q, q + 1, q + L + 2, q + L + 1))
        ball = mesh("b", v, f, glass, 80)
        rim = [(sx * 0.006, R * 0.99 * math.cos(TAU * k / 64), R * 0.99 * math.sin(TAU * k / 64)) for k in range(65)]
        jaws.append(join([ball, tube(rim, [0.012] * 65, brass, verts=8, name="r")], name))
    pin = join([up([(R - 0.01, 0.0), (R - 0.01, 0.055), (R + 0.015, 0.06), (R + 0.025, 0.052), (R + 0.029, 0.03), (R + 0.036, 0.027), (R + 0.04, 0.0)], brass, 24)], "pin")
    fil = []
    for i in range(97):
        u = i / 96
        a = TAU * u * 7
        fil.append((0.03 * math.cos(a), 0.03 * math.sin(a), -0.17 + 0.34 * u))
    fila = join([tube(fil, [0.009] * 97, glow, verts=6, name="f")], "filament")
    root = bpy.data.objects.new("hero", None)
    bpy.context.scene.collection.objects.link(root)
    P.export_glb(root, "hero", [(o, root) for o in (*jaws, pin, fila)])


def spook():
    glass, white, black = M("spook_glass"), M("enamel_white"), M("enamel_black")
    v, f = [], []
    S, rows = 72, []
    for k in range(15):                    # the dome
        a = math.pi / 2 * k / 14
        rows.append((0.04 + 0.4 * math.cos(a), math.sin(a), 0.0))
    for k in range(1, 9):                  # the sides, opening a little
        u = k / 8
        rows.append((0.04 - 0.4 * u, 1.0 + 0.13 * u * u, u))
    rows += [(-0.385, 1.10, 1.0), (-0.37, 1.02, 1.0), (-0.3, 0.93, 0.8), (-0.1, 0.8, 0.3), (0.1, 0.5, 0.0), (0.15, 0.0, 0.0)]      # round the lip and inside
    for y, r, w in rows:
        for k in range(S):
            a = TAU * k / S
            c = math.cos(5 * a + math.pi / 2)
            rr = r * (1.0 + 0.07 * w * w * c)
            v.append((0.37 * rr * math.cos(a), y - 0.055 * w * w * c, 0.30 * rr * math.sin(a) + 0.3))
    for i in range(len(rows) - 1):
        for k in range(S):
            f.append((i * S + k, i * S + (k + 1) % S, (i + 1) * S + (k + 1) % S, (i + 1) * S + k))
    body = join([mesh("b", v, f, glass, 80)], "body")
    kids = []
    for sx, s in ((-1, "l"), (1, "r")):
        for name, m, c, r in (("eye_", white, (sx * 0.145, 0.1, 0.535), (0.095, 0.12, 0.06)), ("pupil_", black, (sx * 0.145, 0.1, 0.578), (0.05, 0.06, 0.03))):
            bpy.ops.mesh.primitive_uv_sphere_add(segments=28, ring_count=16, radius=1.0)
            e = bpy.context.active_object
            e.scale = r
            bpy.ops.object.transform_apply(scale=True)
            e = K.finish(e, m, smooth=80)
            e.name = name + s
            e.location = c
            kids.append(e)
    root = bpy.data.objects.new("spook", None)
    bpy.context.scene.collection.objects.link(root)
    P.export_glb(root, "spook", [(o, root) for o in (body, *kids)])


def lathe_y(profile, material, at=(0, 0, 0), segs=40, lobes=0, deep=0.0):
    """Turned about Y (up on the wall)."""
    v, f = [], []
    for y, r in profile:
        for k in range(segs):
            a = TAU * k / segs
            q = r * (1 - deep * (0.5 + 0.5 * math.cos(lobes * a)) if lobes else 1)
            v.append((at[0] + q * math.cos(a), at[1] + y, at[2] + q * math.sin(a)))
    for i in range(len(profile) - 1):
        for k in range(segs):
            f.append((i * segs + k, i * segs + (k + 1) % segs, (i + 1) * segs + (k + 1) % segs, (i + 1) * segs + k))
    return mesh("l", v, f, material, 80)


def ball_profile(r, dent=0.12, sq=1.0):
    out = []
    for k in range(25):
        a = math.pi * k / 24
        out.append((r * sq * math.cos(a) - dent * r * math.exp(-(a / 0.35) ** 2), r * math.sin(a)))
    return out


def leaf(at, turn, size, material):
    v, f = [], []
    for i in range(13):
        u = i / 12
        w = 0.38 * size * math.sin(math.pi * u) ** 0.8
        for s in (-1, 0, 1):
            x, y = u * size, s * w
            z = 0.1 * size * math.sin(math.pi * u) + (0.0 if s == 0 else 0.05 * size)
            v.append((at[0] + x * math.cos(turn) - y * math.sin(turn), at[1] + x * math.sin(turn) + y * math.cos(turn), at[2] + z))
    for i in range(12):
        for s in (0, 1):
            q = i * 3 + s
            f.append((q, q + 1, q + 4, q + 3))
    o = mesh("leaf", v, f, material, 80)
    m = o.modifiers.new("t", "SOLIDIFY")
    m.thickness = 0.02
    K.select(o)
    bpy.ops.object.modifier_apply(modifier="t")
    return o


def fruits():
    def stalk(pts):
        return tube(pts, [0.014] * len(pts), M("brass_fit"), verts=8, name="s")
    def out(name, glass, metal):
        reset_keep = join(glass, name)
        P.export_glb(reset_keep, name, [(join(metal, "stalk"), reset_keep)])
    reset()
    out("fruit_0", [lathe_y(ball_profile(0.17), M("cherry_glass"), (-0.15, -0.14, 0.2)), lathe_y(ball_profile(0.17), M("cherry_glass"), (0.17, -0.2, 0.2)), leaf((0.06, 0.28, 0.2), 0.3, 0.26, M("leaf_glass"))],
        [stalk([(-0.15, 0.0, 0.2), (-0.1, 0.15, 0.22), (0.05, 0.3, 0.2)]), stalk([(0.17, -0.06, 0.2), (0.15, 0.12, 0.22), (0.05, 0.3, 0.2)])])
    reset()
    pear = [(0.34, 0.0), (0.335, 0.05), (0.31, 0.09), (0.24, 0.115), (0.12, 0.14), (0.0, 0.2), (-0.1, 0.245), (-0.2, 0.25), (-0.28, 0.21), (-0.33, 0.12), (-0.32, 0.0)]
    fine = []
    for i in range(len(pear) - 1):
        for k in range(4):
            u = k / 4
            p0, p1, p2, p3 = (pear[max(0, min(len(pear) - 1, i + d))] for d in (-1, 0, 1, 2))
            fine.append(tuple(max(0.0 if c else -9, 0.5 * (2 * p1[c] + (p2[c] - p0[c]) * u + (2 * p0[c] - 5 * p1[c] + 4 * p2[c] - p3[c]) * u * u + (3 * p1[c] - p0[c] - 3 * p2[c] + p3[c]) * u ** 3)) for c in (0, 1)))
    fine.append(pear[-1])
    out("fruit_1", [lathe_y(fine, M("pear_glass"), (0, -0.04, 0.26)), leaf((0.02, 0.34, 0.26), 0.25, 0.24, M("leaf_glass"))], [stalk([(0, 0.27, 0.26), (0.01, 0.36, 0.27), (0.05, 0.44, 0.27)])])
    reset()
    out("fruit_2", [lathe_y(ball_profile(0.28, 0.08, 0.95), M("orange_glass"), (0, -0.04, 0.29)), leaf((0.0, 0.22, 0.29), 0.5, 0.26, M("leaf_glass")), leaf((0.0, 0.22, 0.29), 2.5, 0.2, M("leaf_glass"))], [stalk([(0, 0.18, 0.29), (0, 0.27, 0.3)])])
    reset()
    out("fruit_3", [lathe_y(ball_profile(0.26, 0.15, 1.1), M("plum_glass"), (0, -0.05, 0.27)), leaf((0.0, 0.26, 0.27), 0.4, 0.28, M("leaf_glass"))], [stalk([(0, 0.18, 0.27), (0.01, 0.3, 0.28), (0.05, 0.4, 0.28)])])


JOBS = {"pellet": pellet, "power": power, "clip": clip, "bushing": bushing, "hood": hood, "bolt": bolt, "hero": hero, "spook": spook, "fruits": fruits}

if __name__ == "__main__":
    args = sys.argv[sys.argv.index("--") + 1:]
    ART = args[0]
    K.OUT = os.path.join(ART, "models")
    os.makedirs(os.path.join(ART, "textures"), exist_ok=True)
    for k, fn in JOBS.items():
        if not args[1:] or k in args[1:]:
            reset()
            fn()
