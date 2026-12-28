"""The bodies of Whisker Alley's cats and bulldog: two models made by their owners after their own pets, published under
CC BY 4.0, turned here into bodies our skeletons and animations can move (see CREDITS.md):
  cat.glb  "3d modelling my cat: Fripouille" by guillaume.bolis (Sketchfab 0ab14bf98e754f8d90fe1bf1c84ca66c)
  dog.glb  "GD53_Ion Rodriguez_MOD2", the bulldog Tori, by IonRodriguez (Sketchfab 211ab520b68640a883ed9e2829f9b49f)
Both files come from the Objaverse mirror (huggingface.co/datasets/allenai/objaverse); give their folder in ANIMALS_SRC.
load(kind) returns the body alone, in its rest pose, feet at z = 0, facing -Y, symmetrical about x = 0, with its UVs."""
import bpy, bmesh, math, os
import numpy as np
from mathutils import Vector

SRC = os.environ.get("ANIMALS_SRC", ".")
SCALE = 1.1


def _co(me):
    a = np.empty(len(me.vertices) * 3)
    me.vertices.foreach_get("co", a)
    return a.reshape(-1, 3)


def _centre(V):
    """The x of the plane of symmetry: the middle of the widths of many slices."""
    ys = np.linspace(*np.quantile(V[:, 1], (0.1, 0.9)), 40)
    h = np.ptp(V[:, 1]) / 40
    mids = [(V[m, 0].min() + V[m, 0].max()) / 2 for m in (abs(V[:, 1] - y) < h for y in ys) if m.sum() > 8]
    return float(np.median(mids))


def load(kind):
    bpy.ops.import_scene.gltf(filepath=os.path.join(SRC, kind + ".glb"))
    meshes = [o for o in bpy.data.objects if o.type == "MESH" and o.name != "Icosphere"]
    src = max(meshes, key=lambda o: len(o.data.vertices))
    me = src.data.copy()
    if kind == "dog":
        me.transform(src.matrix_world)
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o)
    V = _co(me)
    if kind == "cat":                               # its armature space is upside down and turned
        V = V * (1, -1, -1)
        xy = V[:, :2] - V[:, :2].mean(0)
        f = np.linalg.eigh(np.cov(xy.T))[1][:, 1]
        t = xy @ f
        if V[t > np.quantile(t, 0.93)][:, 2].mean() < V[t < np.quantile(t, 0.07)][:, 2].mean():
            f = -f                                  # the head is held higher than the tail
        a = -math.pi / 2 - math.atan2(f[1], f[0])
        c, s = math.cos(a), math.sin(a)
        V = V @ np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]]).T
        V[:, 0] -= _centre(V)
        V[:, 2] -= V[:, 2].min()
        k = 0.3 / np.quantile(V[abs(V[:, 0]) < np.ptp(V[:, 1]) * 0.03][:, 2], 0.8)
    else:
        V[:, 0] -= _centre(V)
        V[:, 2] -= V[:, 2].min()
        k = 0.98 / np.ptp(V[:, 1])
    V[:, 1] -= (V[:, 1].min() + V[:, 1].max()) / 2
    me.vertices.foreach_set("co", (V * k).ravel())
    o = bpy.data.objects.new(kind, me)
    bpy.context.scene.collection.objects.link(o)
    o.vertex_groups.clear()
    me.materials.clear()
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)      # the file splits vertices along the seams of its texture
    seen, twice = set(), []
    for f in bm.faces:                                            # some faces are there twice
        key = frozenset(v.index for v in f.verts)
        twice += [f] if key in seen else []
        seen.add(key)
    bmesh.ops.delete(bm, geom=twice, context="FACES")
    print("doubled faces:", len(twice), " open edges:", sum(1 for e in bm.edges if len(e.link_faces) == 1), " crowded:", sum(1 for e in bm.edges if len(e.link_faces) > 2))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    for p in me.polygons:
        p.use_smooth = True
    return o


def _along(pts, s):
    """The point and the direction at length s (0..1) of a polyline."""
    L = [0.0]
    for a, b in zip(pts, pts[1:]):
        L.append(L[-1] + (b - a).length)
    s = min(max(s, 0.0), 1.0) * L[-1]
    i = max(i for i in range(len(pts) - 1) if L[i] <= s + 1e-9)
    u = (s - L[i]) / (L[i + 1] - L[i])
    d = [(b - a).normalized() for a, b in zip(pts, pts[1:])]
    dd = d[i]                                                    # the direction turns smoothly from one piece to the next
    if u > 0.5 and i + 1 < len(d):
        dd = d[i].lerp(d[i + 1], u - 0.5)
    elif u < 0.5 and i > 0:
        dd = d[i].lerp(d[i - 1], 0.5 - u)
    return pts[i].lerp(pts[i + 1], u), dd.normalized()


def bend(o, old, new, inside, thin=1.0):
    """Moves the part of the mesh where inside(co) > 0 from the curve `old` to the curve `new` (a tail)."""
    n = 200
    table = [_along(old, i / n) for i in range(n + 1)]
    for v in o.data.vertices:
        w = inside(v.co)
        if w <= 0:
            continue
        i = min(range(n + 1), key=lambda j: (v.co - table[j][0]).length_squared)
        p, d = table[i]
        q, e = _along(new, i / n)
        up, un = Vector((1, 0, 0)).cross(d), Vector((1, 0, 0)).cross(e)
        r = v.co - p
        k = (1 + (thin - 1) * min(1.0, i / n * 5)) * (1 - 0.28 * (i / n) ** 2)      # tapering to its tip
        v.co = v.co.lerp(q + Vector((1, 0, 0)) * r.x * k + un * r.dot(up) * k + e * r.dot(d) * k, w)
    o.data.update()


def refine(o, faces=None):
    """Rounder: triangles back to quads, then one subdivision. Or thinned to a number of faces."""
    bpy.context.view_layer.objects.active = o
    o.select_set(True)
    if faces:
        m = o.modifiers.new("d", "DECIMATE")
        m.ratio = faces / len(o.data.polygons)
        m.use_symmetry = True
    else:
        bpy.ops.object.mode_set(mode="EDIT")
        bpy.ops.mesh.select_all(action="SELECT")
        bpy.ops.mesh.tris_convert_to_quads(face_threshold=math.radians(60), shape_threshold=math.radians(60), uvs=True)
        bpy.ops.object.mode_set(mode="OBJECT")
        m = o.modifiers.new("s", "SUBSURF")
        m.levels = 1
    bpy.ops.object.modifier_apply(modifier=m.name)
    for p in o.data.polygons:
        p.use_smooth = True


def rescale(o, P):
    for v in o.data.vertices:
        v.co *= SCALE
    o.data.update()
    return {k: v * SCALE if isinstance(v, (Vector, float)) else [p * SCALE for p in v] for k, v in P.items()}
