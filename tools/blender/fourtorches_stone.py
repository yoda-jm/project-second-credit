"""The stones Four Torches' dungeon is laid with: wall blocks, flagstones and broken pieces, each in a few cuts with worn
edges and uneven faces. Their surface comes from the scans in view3d/torch_stone.gd. Our own work (CC BY-SA 4.0).
  blender -b --factory-startup -P tools/blender/fourtorches_stone.py
The view places them by the hundred (MultiMesh), so each stays at a few hundred triangles. Origin: centre of the foot."""
import os, random
import bpy, bmesh
from mathutils import Vector, noise

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../godot/games/fourtorches/art/models")


def stone(name, x, y, z, seed, bevel=0.03, cuts=3, rough=0.014, chips=2):
    """A dressed block x by y (on the ground) by z high: bevelled, its faces uneven, a few corners knocked off."""
    rnd = random.Random(seed)
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co = Vector((v.co.x * x, v.co.y * y, v.co.z * z))
    bmesh.ops.bevel(bm, geom=bm.edges[:], offset=bevel, segments=2, profile=0.6, affect="EDGES")
    long = [e for e in bm.edges if e.calc_length() > 0.16]
    bmesh.ops.subdivide_edges(bm, edges=long, cuts=cuts, use_grid_fill=True)
    for _ in range(chips):                 # a corner gone: everything past a slanted plane is pushed back onto it
        c = Vector((rnd.choice((-1, 1)) * x / 2, rnd.choice((-1, 1)) * y / 2, z / 2))
        n = Vector((c.x / x + rnd.uniform(-0.2, 0.2), c.y / y + rnd.uniform(-0.2, 0.2), rnd.uniform(0.3, 0.9))).normalized()
        d = c.dot(n) - rnd.uniform(0.03, 0.075)
        for v in bm.verts:
            over = v.co.dot(n) - d
            if over > 0:
                v.co -= n * over
    off = Vector((seed * 7.3, seed * 3.1, seed * 1.7))
    for v in bm.verts:
        p = v.co * 3.2 + off
        v.co += Vector((noise.noise(p), noise.noise(p + Vector((9, 0, 0))), noise.noise(p + Vector((0, 9, 0))))) * rough
        v.co.z += z / 2
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    me.shade_smooth()
    o = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(o)
    m = bpy.data.materials.get("stone") or bpy.data.materials.new("stone")
    me.materials.append(m)
    return o


bpy.ops.wm.read_factory_settings(use_empty=True)
G = 0.014                                   # half a joint
for i in range(4):
    stone("block_%d" % i, 1 - G, 0.5 - G, 0.34 - G, 11 + i)
for i in range(3):
    stone("cope_%d" % i, 1.05, 0.55, 0.15, 31 + i, bevel=0.025, rough=0.012, chips=3)
for k, (a, b) in {"s": (0.5, 0.5), "h": (1, 0.5), "q": (1, 1), "l": (2, 1)}.items():
    for i in range(3):
        stone("flag_%s_%d" % (k, i), a - 2 * G, b - 2 * G, 0.12, 51 + i + ord(k), bevel=0.018, rough=0.010, chips=2)
for i in range(4):
    stone("chunk_%d" % i, 0.34 + 0.05 * i, 0.3, 0.26, 91 + i, bevel=0.05, cuts=2, rough=0.05, chips=4)
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "stones.glb"), export_format="GLB", export_apply=True, export_texcoords=False)
print("triangles:", {o.name: len(o.data.polygons) for o in bpy.data.objects})
