"""Slipfloe's ice and snow: blocks sawn from a lake (their edges chipped), the snow that lies on them, the bank of cut snow round
the arena, an ice saw, tongs and a pike pole; and the picture of a crab caught in the ice, seen from above.
Units: a cell of the game. Origin: the middle of the foot. Deterministic; CC BY-SA 4.0.
Run: blender -b --factory-startup -P tools/blender/slipfloe_lake.py -- <models> <textures> [picture]"""
import bpy, math, os, sys
import numpy as np
from mathutils import Vector, noise, Matrix

out_dir, tex_dir = sys.argv[sys.argv.index("--") + 1:][:2]
bpy.ops.wm.read_factory_settings(use_empty=True)


def fbm(p, o=4):
    return noise.fractal(Vector(p), 1.0, 2.0, o, noise_basis="PERLIN_ORIGINAL")


def mat(name):
    return bpy.data.materials.get(name) or bpy.data.materials.new(name)


def obj(name, vs, fs, material, smooth=True):
    me = bpy.data.meshes.new(name)
    me.from_pydata([tuple(v) for v in vs], [], fs)
    me.validate()
    me.materials.append(mat(material))
    for p in me.polygons:
        p.use_smooth = smooth
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    return o


def export(objs, name):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(out_dir, name + ".glb"), export_format="GLB", use_selection=True, export_yup=True, export_materials="EXPORT", export_image_format="NONE")
    print("MODEL", name, sum(len(o.data.polygons) for o in objs))
    for o in objs:
        bpy.data.objects.remove(o)


def rounded(size, n, radius, wobble, seed):
    """A box whose edges are rounded by radius(p) and whose skin moves by wobble(p, normal)."""
    h = Vector(size) / 2
    vs, fs, index = [], [], {}
    for ax in range(3):
        for sg in (-1, 1):
            u, v = (ax + 1) % 3, (ax + 2) % 3
            nu, nv = max(3, int(n * size[u])), max(3, int(n * size[v]))
            grid = []
            for i in range(nu + 1):
                for j in range(nv + 1):
                    a, b = i / nu, j / nv
                    warp = lambda t: 0.5 - 0.5 * math.copysign(abs(1 - 2 * t) ** 0.7, 1 - 2 * t)      # closer together near the edges
                    p = [0, 0, 0]
                    p[ax], p[u], p[v] = sg * h[ax], (warp(a) * 2 - 1) * h[u], (warp(b) * 2 - 1) * h[v]
                    key = tuple(round(c, 5) for c in p)
                    if key not in index:
                        q = Vector(p)
                        r = radius(q + Vector((seed, 0, 0)))
                        core = Vector([max(-h[k] + r, min(h[k] - r, q[k])) for k in range(3)])
                        d = (q - core).normalized()
                        w = core + d * r
                        w += d * wobble(q + Vector((seed, 0, 0)), d)
                        index[key] = len(vs)
                        vs.append(w + Vector((0, 0, h.z)))
                    grid.append(index[key])
            for i in range(nu):
                for j in range(nv):
                    f = [grid[i * (nv + 1) + j], grid[(i + 1) * (nv + 1) + j], grid[(i + 1) * (nv + 1) + j + 1], grid[i * (nv + 1) + j + 1]]
                    fs.append(f if sg > 0 else f[::-1])
    return vs, fs


for i in range(3):                                             # ice, sawn square, its edges chipped here and there
    chip = lambda p: 0.014 + 0.085 * max(0.0, fbm(p * 3.1) - 0.08) ** 1.0 + 0.035 * max(0.0, fbm(p * 9.0))
    vs, fs = rounded((0.95, 0.95, 0.9), 20, chip, lambda p, d: 0.004 * fbm(p * 5), i * 7.3 + 1)
    export([obj("ice_%d" % i, vs, fs, "ice")], "ice_%d" % i)

for i, (cover, tilt) in enumerate(((0.34, (0.5, 0.35)), (0.42, (-0.55, 0.1)), (0.62, (0.15, -0.3)), (0.20, (0.1, 0.1)))):      # snow left on top of them
    N, vs, fs, H = 46, [], [], {}
    for a in range(N + 1):
        for b in range(N + 1):
            x, y = a / N - 0.5, b / N - 0.5
            edge = min(0.5 - abs(x), 0.5 - abs(y))
            f = 0.8 * fbm((x * 1.7 + i * 9, y * 2.3, 3), 6) + x * tilt[0] * 1.3 + y * tilt[1] * 1.3 + (cover - 0.5) * 1.1
            h = min(f, 0.45)
            h = 0.120 * math.copysign(abs(h) ** 0.72, h) * min(1.0, (edge + 0.004) / 0.07) ** 0.5 + 0.016 * fbm((x * 9, y * 9, i)) * min(abs(h) * 12, 1) + 0.010 * fbm((x * 25, y * 25, i)) * min(abs(h) * 12, 1)
            H[a, b] = max(h, -0.04) if edge > 0.0 else -0.02
    for a in range(N):
        for b in range(N):
            if max(H[a, b], H[a + 1, b], H[a, b + 1], H[a + 1, b + 1]) > 0:
                k = len(vs)
                for c, d in ((a, b), (a + 1, b), (a + 1, b + 1), (a, b + 1)):
                    vs.append(Vector(((c / N - 0.5) * 0.93, (d / N - 0.5) * 0.93, 0.895 + H[c, d])))
                fs.append((k, k + 1, k + 2, k + 3))
    o = obj("cap_%d" % i, vs, fs, "snow")
    bpy.context.view_layer.objects.active = o
    m = o.modifiers.new("w", "WELD")
    m.merge_threshold = 0.0005
    bpy.ops.object.modifier_apply(modifier="w")
    export([o], "cap_%d" % i)

for i in range(4):                                             # the bank: snow cut with a spade, set on edge
    size = (1.02, 0.5, 0.62) if i < 3 else (0.62, 0.62, 0.72)
    vs, fs = rounded(size, 22, lambda p: 0.03 + 0.10 * max(0.0, fbm(p * 2.3)), lambda p, d: 0.035 * fbm(p * 2.2) + 0.024 * fbm(p * 8) + 0.02 * max(0, d.z) * fbm(p * 4), i * 5.1 + 40)
    export([obj("bank_%d" % i, vs, fs, "snow")], "bank_%d" % i)


def rod(pts, r, material, segs=10, flat=1.0):
    vs, fs = [], []
    for k, p in enumerate(pts):
        a, b = Vector(pts[max(k - 1, 0)]), Vector(pts[min(k + 1, len(pts) - 1)])
        d = (b - a).normalized()
        u = d.cross(Vector((0, 0, 1)) if abs(d.z) < 0.9 else Vector((1, 0, 0))).normalized()
        v = d.cross(u)
        rr = r[k] if isinstance(r, (list, tuple)) else r
        vs += [Vector(p) + (u * math.cos(t) * flat + v * math.sin(t)) * rr for t in (2 * math.pi * s / segs for s in range(segs))]
    for k in range(len(pts) - 1):
        for s in range(segs):
            t = (s + 1) % segs
            fs.append((k * segs + s, k * segs + t, (k + 1) * segs + t, (k + 1) * segs + s))
    fs += [tuple(range(segs))[::-1], tuple(range((len(pts) - 1) * segs, len(pts) * segs))]
    return obj("rod", vs, fs, material)


# the ice saw, lying down: a long blade with raked teeth, a cross handle at its end
teeth, y = [], 0.0
while y < 1.18:
    teeth += [(0.075 - 0.03 * y, y), (0.045 - 0.03 * y, y + 0.012)]
    y += 0.044
edge = teeth + [(0.0, 1.24), (-0.045, 1.2), (-0.075, 0.0)]
n = len(edge)
blade = obj("blade", [(x, y, z) for z in (0.0, 0.006) for x, y in edge], [tuple(range(n))[::-1], tuple(range(n, 2 * n))] + [(k, (k + 1) % n, n + (k + 1) % n, n + k) for k in range(n)], "iron_blade", False)
export([blade, rod([(0, 0.02, 0.006), (0, -0.2, 0.012), (0, -0.34, 0.02)], [0.016, 0.014, 0.014], "iron_tool"), rod([(-0.2, -0.35, 0.02), (-0.1, -0.35, 0.02), (0.1, -0.35, 0.02), (0.2, -0.35, 0.02)], [0.017, 0.021, 0.021, 0.017], "pine_handle", 14)], "ice_saw")
# tongs, lying down: two hooked arms that cross at a rivet
arms = []
for s in (-1, 1):
    pts = []
    for k in range(26):
        t = k / 25
        x = s * (0.17 * math.sin(t * math.pi * 1.35 + 0.0) if t > 0.36 else 0.17 * math.sin(0.36 * math.pi * 1.35) * (1 - ((0.36 - t) / 0.36) ** 2 * 1.3))
        pts.append((x if t < 0.93 else x + s * 0.0 - s * (t - 0.93) * 0.8, 0.62 * t, 0.014 + (0.012 if s > 0 else 0.0)))
    arms.append(rod(pts, [0.012] * 23 + [0.010, 0.007, 0.002], "iron_tool", 8))
export(arms + [rod([(0, 0, 0.0), (0, 0, 0.045)], 0.018, "iron_tool", 12)], "tongs")
export([rod([(0, 0, 0.022), (0, 1.0, 0.022), (0, 2.1, 0.022)], [0.020, 0.022, 0.019], "pine_handle", 12), rod([(0, 2.06, 0.022), (0, 2.16, 0.022), (0, 2.32, 0.022)], [0.024, 0.02, 0.002], "iron_tool", 10),
        rod([(0, 2.14, 0.022), (0.05, 2.17, 0.022), (0.085, 2.13, 0.022), (0.08, 2.07, 0.022)], [0.012, 0.011, 0.009, 0.002], "iron_tool", 8)], "pike")

if "picture" in sys.argv:                                      # the crab in the ice, from above, its legs drawn in
    bpy.ops.import_scene.gltf(filepath=os.path.join(out_dir, "crab.glb"))
    rig = next(o for o in bpy.data.objects if o.type == "ARMATURE")
    body = next(o for o in bpy.data.objects if o.type == "MESH" and o.name.startswith("crab"))
    m = body.data.materials[0]
    m.use_nodes = True
    t = m.node_tree
    b = next(x for x in t.nodes if x.type == "BSDF_PRINCIPLED")
    im = t.nodes.new("ShaderNodeTexImage")
    im.image = bpy.data.images.load(os.path.join(tex_dir, "crab_col.jpg"))
    t.links.new(im.outputs["Color"], b.inputs["Base Color"])
    b.inputs["Roughness"].default_value = 0.6
    act = next(a for a in bpy.data.actions if a.name.startswith("walk"))
    for tr in list(rig.animation_data.nla_tracks):
        tr.mute = True
    rig.animation_data.action = act
    rig.animation_data.action_slot = act.slots[0]
    sc = bpy.context.scene
    sc.frame_set(4)
    sc.render.engine = "CYCLES"
    sc.cycles.samples = 48
    sc.render.film_transparent = True
    sc.view_settings.view_transform = "Standard"
    sc.render.resolution_x = sc.render.resolution_y = 512
    w = bpy.data.worlds.new("w")
    sc.world = w
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (1, 1, 1, 1)
    w.node_tree.nodes["Background"].inputs[1].default_value = 1.6
    cam = bpy.data.objects.new("c", bpy.data.cameras.new("c"))
    sc.collection.objects.link(cam)
    cam.data.type = "ORTHO"
    vs = [body.matrix_world @ v.co for v in body.evaluated_get(bpy.context.evaluated_depsgraph_get()).data.vertices]
    lo = [min(v[k] for v in vs) for k in range(3)]
    hi = [max(v[k] for v in vs) for k in range(3)]
    cam.location = ((lo[0] + hi[0]) / 2, (lo[1] + hi[1]) / 2, 4)
    cam.data.ortho_scale = max(hi[0] - lo[0], hi[1] - lo[1]) * 1.06
    print("PICTURE", lo, hi)
    sc.camera = cam
    sc.render.image_settings.file_format = "PNG"
    sc.render.image_settings.color_mode = "RGBA"
    sc.render.filepath = os.path.join(tex_dir, "crab_in_ice.png")
    bpy.ops.render.render(write_still=True)
