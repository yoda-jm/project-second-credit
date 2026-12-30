"""The bodies of Slipfloe's otter and crabs, from two models published under CC BY 4.0 on Sketchfab (Objaverse mirror,
huggingface.co/datasets/allenai/objaverse; authors in CREDITS.md), made ready for our own skeletons:
  otter.glb  "otter" by sneakyracc (c02c4565e0be460686895c314637d53f): straightened, small eyes and ears like a river otter's
  crab.glb   "Dancing Crab - Uca Mjoebergi" by ostapblendercg (280863886fee409ab3c8168f07caa89f): in its rest pose
Give their folder in ANIMALS_SRC. Both come out facing -Y, feet at z = 0, middle at x = 0, with their UVs."""
import bpy, bmesh, math, os
import numpy as np
from mathutils import Matrix, Vector

SRC = os.environ.get("ANIMALS_SRC", ".")
SPINE = [(-0.02, 0.135), (-0.06, 0.18), (-0.095, 0.23), (-0.125, 0.30), (-0.15, 0.40), (-0.166, 0.50), (-0.168, 0.60),
         (-0.170, 0.70), (-0.200, 0.77), (-0.231, 0.82), (-0.270, 0.87), (-0.316, 0.92), (-0.375, 0.985)]


def _load(name):
    bpy.ops.import_scene.gltf(filepath=os.path.join(SRC, name + ".glb"))
    src = max((o for o in bpy.data.objects if o.type == "MESH" and o.name != "Icosphere"), key=lambda o: len(o.data.vertices))
    me = src.data.copy()
    me.transform(src.matrix_world)
    names = {g.index: g.name for g in src.vertex_groups}
    return me, names


def _pieces(bm):
    seen, out = set(), []
    for v in bm.verts:
        if v in seen:
            continue
        stack, piece = [v], []
        seen.add(v)
        while stack:
            a = stack.pop()
            piece.append(a)
            for e in a.link_edges:
                b = e.other_vert(a)
                if b not in seen:
                    seen.add(b)
                    stack.append(b)
        out.append(piece)
    return sorted(out, key=len, reverse=True)


def _straight(p, line, L):
    """A point beside the bent spine, put beside a straight one."""
    q = Vector((p.x, p.y))
    best = None
    for i, (a, b) in enumerate(zip(line, line[1:])):
        d = b - a
        t = (q - a).dot(d) / d.length_squared
        t = min(max(t, 0.0 if i else -999.0), 1.0 if i < len(line) - 2 else 999.0)
        f = a + d * t
        r = (q - f).length
        if best is None or r < best[0]:
            u = d.normalized()
            best = (r, L[i] + t * d.length, (q - f).x * u.y - (q - f).y * u.x)
    return Vector((best[2], best[1], p.z))


def otter():
    me, _ = _load("otter")
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o)
    V = np.array([v.co[:] for v in me.vertices])
    V /= np.ptp(V[:, 1])
    V -= (V[:, 0].mean(), V[:, 1].min(), V[:, 2].min())
    me.vertices.foreach_set("co", V.ravel())
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-6)
    body, nose, e1, e2 = _pieces(bm)
    # its spine drawn straight
    fine = [Vector(p) for p in SPINE]
    for _ in range(3):                                         # corners cut: a smooth curve
        fine = [fine[0]] + [p for a, b in zip(fine, fine[1:]) for p in (a.lerp(b, 0.25), a.lerp(b, 0.75))] + [fine[-1]]
    L = [0.0]
    for a, b in zip(fine, fine[1:]):
        L.append(L[-1] + (b - a).length)
    for v in bm.verts:
        v.co = _straight(v.co, fine, L)
    # its head turned to look ahead, about its neck
    mid = lambda p: sum((v.co for v in p), Vector()) / len(p)
    across = mid(e1) - mid(e2)
    turn = -math.atan2(across.y, across.x)
    front = min(v.co.y for v in nose)
    neck = Vector((0, front + 0.175, 0))
    for v in bm.verts:
        w = min(max((neck.y + 0.03 - v.co.y) / 0.09, 0.0), 1.0)
        w = w * w * (3 - 2 * w)
        v.co = neck + Matrix.Rotation(turn * w, 3, "Z") @ (v.co - neck)
    off = (mid(e1).x + mid(e2).x) / 2
    for v in bm.verts:
        w = min(max((neck.y + 0.03 - v.co.y) / 0.12, 0.0), 1.0)
        v.co.x -= off * w * w * (3 - 2 * w)
    print("head turned", math.degrees(turn), "off", off, "eyes", [tuple(round(a, 3) for a in mid(e)) for e in (e1, e2)], "nose", tuple(round(a, 3) for a in mid(nose)))
    bmesh.ops.delete(bm, geom=e1 + e2, context="VERTS")
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    out = bpy.data.meshes.new("otter")
    bm.to_mesh(out)
    bm.free()
    out.materials.clear()
    for p in out.polygons:
        p.use_smooth = True
    o = bpy.data.objects.new("otter", out)
    bpy.context.scene.collection.objects.link(o)
    return o


def crab(size=0.8):
    """The crab's body in its rest pose, its weights renamed to our bones, and where its joints are."""
    me, names = _load("crab")
    arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
    J = {b.name: arm.matrix_world @ b.head_local for b in arm.data.bones}
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o)
    k = size / 5.8
    low = min(v.co.z for v in me.vertices)
    T = Matrix.Scale(k, 4) @ Matrix.Rotation(math.pi, 4, "Z") @ Matrix.Translation((0, 0, -low))
    me.transform(T)
    J = {n: T @ p for n, p in J.items()}
    legs = []                                                  # hip, knee, foot of each, and the bones they came from
    for n in J:
        if "joint7" in n:
            stem = n.split("joint7")[0]
            legs.append([n] + [next(m for m in J if m.startswith(stem + j)) for j in ("joint8", "joint9")])
    legs.sort(key=lambda l: (J[l[0]].x > 0, J[l[0]].y))
    find = lambda s: next(n for n in J if n.startswith(s))
    to = {find("joint14_"): "body", find("joint1_"): "arm_big", find("joint2_"): "claw_big", find("joint4_"): "arm_small", find("joint5_"): "claw_small",
          find("joint10_"): "eye_a", find("joint11_"): "eye_a", find("joint12_"): "eye_b", find("joint13_"): "eye_b"}
    P = {"arm_big": J[find("joint1_")], "claw_big": J[find("joint2_")], "arm_small": J[find("joint4_")], "claw_small": J[find("joint5_")],
         "eye_a": (J[find("joint10_")], J[find("joint11_")]), "eye_b": (J[find("joint12_")], J[find("joint13_")]), "legs": []}
    for i, (h, kn, f) in enumerate(legs):
        to[h], to[kn], to[f] = "body", "thigh_%d" % i, "shin_%d" % i
        P["legs"].append((J[h], J[kn], J[f]))
    o = bpy.data.objects.new("crab", me)
    bpy.context.scene.collection.objects.link(o)
    W = [{} for _ in me.vertices]
    for v in me.vertices:
        for g in v.groups:
            b = to.get(names.get(g.group, ""), "body")
            W[v.index][b] = W[v.index].get(b, 0) + g.weight
    o.vertex_groups.clear()
    for i, w in enumerate(W):
        s = sum(w.values()) or 1.0
        for b, x in w.items():
            g = o.vertex_groups.get(b) or o.vertex_groups.new(name=b)
            g.add([i], x / s, "REPLACE")
    for p in me.polygons:
        p.use_smooth = True
    return o, P
