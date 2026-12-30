"""Shared helpers for photographic assets: turned (lathed) metal parts, real fasteners, a decal UV layer, and baked wear
masks. The look is split in two: tiling CC0 scans carry the fine surface (mapped by a shader in Godot), and one mask
texture per model, baked here with Cycles, says where that surface is worn, dirty or in shadow:
  R  ambient occlusion (soft, wide)        G  convex edges (where handling rubs the metal bright)
  B  cavities (tight occlusion: where grime collects)
UV layers written to the .glb: UV = "UVMap" (the mask's unwrap), UV2 = "Decal" (planar or board mapping, set by decal()).
"""
import bpy, bmesh, math, os
from mathutils import Vector
import blastyard_models as K

TAU = 2 * math.pi


def turned(p, t, profile, material, segs=48, smooth=40, name="turned"):
    """A part turned on a lathe: profile = (distance along the axis, radius) pairs from point p along direction t.
    Ends are closed. Chamfers and grooves are just more points."""
    p, t = Vector(p), Vector(t).normalized()
    q = Vector((0, 0, 1)).rotation_difference(t)
    bm = bmesh.new()
    rings = []
    for z, r in profile:
        n = 1 if r < 1e-6 else segs
        rings.append([bm.verts.new(p + q @ Vector((r * math.cos(TAU * k / n), r * math.sin(TAU * k / n), z)))
                      for k in range(n)])
    for a, b in zip(rings, rings[1:]):
        for k in range(segs):
            f = [a[k % len(a)], a[(k + 1) % len(a)], b[(k + 1) % len(b)], b[k % len(b)]]
            f = [v for i, v in enumerate(f) if v not in f[:i]]
            if len(f) > 2:
                bm.faces.new(f)
    for r in (rings[0], rings[-1]):
        if len(r) > 1:
            bm.faces.new(r)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    return K.finish(o, material, smooth=smooth)


def arc(cx, cr, r, a0, a1, n=5):
    """Points of a rounded edge for turned(): centre (along, radius), radius r, angles in degrees."""
    return [(cx + r * math.cos(math.radians(a0 + (a1 - a0) * k / n)), cr + r * math.sin(math.radians(a0 + (a1 - a0) * k / n)))
            for k in range(n + 1)]


def nut(p, t, r, material, washer=None, turn=0.0, segs=16):
    """A hex nut on a washer with the stud's end showing. r: half the width across the corners."""
    p, t = Vector(p), Vector(t).normalized()
    w = r * 0.22
    out = [turned(p, t, [(0, r * 1.32), (w * 0.7, r * 1.32), (w, r * 1.24)], washer or material, segs=segs)]
    q = Vector((0, 0, 1)).rotation_difference(t)
    bpy.ops.mesh.primitive_cylinder_add(vertices=6, radius=r, depth=r * 0.9, location=p + t * (w + r * 0.45))
    o = K.active()
    o.rotation_mode = "QUATERNION"
    from mathutils import Quaternion
    o.rotation_quaternion = q @ Quaternion((0, 0, 1), turn)
    bpy.ops.object.transform_apply(rotation=True)
    out.append(K.finish(o, material, r * 0.1, 2, 30))
    h = w + r * 0.9
    out.append(turned(p, t, [(h, r * 0.52), (h + r * 0.28, r * 0.52), (h + r * 0.4, r * 0.4)], material, segs=12))
    return out


def screw(p, r, material, dark, turn=0.0, up=(0, 0, 1)):
    """A slotted raised-head screw seen from above, its seat at p."""
    p = Vector(p)
    q = Vector((0, 0, 1)).rotation_difference(Vector(up).normalized())
    out = [turned(p, up, [(0, r * 1.02), (r * 0.12, r * 1.02), (r * 0.16, r * 0.9)], dark, segs=20)]
    bm = bmesh.new()
    gap, n = r * 0.12, 10
    for side in (0, 1):
        rows = []
        for ring, (rr, z) in enumerate(((1.0, 0.05), (1.0, 0.22), (0.93, 0.34), (0.7, 0.44), (0.35, 0.5))):
            rows.append([])
            for k in range(n + 1):
                a0 = math.asin(min(1, gap / (rr * r)))
                a = a0 + (math.pi - 2 * a0) * k / n + side * math.pi + turn
                rows[-1].append(bm.verts.new(p + q @ Vector((rr * r * math.cos(a), rr * r * math.sin(a), z * r))))
        for a, b in zip(rows, rows[1:]):
            for k in range(n):
                bm.faces.new((a[k], a[k + 1], b[k + 1], b[k]))
        bm.faces.new(rows[-1])
        bm.faces.new([row[0] for row in rows][::-1] + [row[-1] for row in rows])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new("screw")
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new("screw", me)
    bpy.context.scene.collection.objects.link(o)
    out.append(K.finish(o, material, smooth=40))
    return out


def decal(o, fn):
    """Writes the "Decal" UV layer: fn(world position, polygon normal) -> (u, v)."""
    me = o.data
    lay = me.uv_layers.get("Decal") or me.uv_layers.new(name="Decal", do_init=False)
    M = o.matrix_world
    for poly in me.polygons:
        n = M.to_3x3() @ poly.normal
        for li in poly.loop_indices:
            lay.data[li].uv = fn(M @ me.vertices[me.loops[li].vertex_index].co, n)
    return o


def shade(o, value):
    """A vertex colour over the whole part, a grey or (r, g, b): a board a bit lighter or warmer than its neighbour."""
    c = tuple(min(1.0, v) for v in value) if isinstance(value, tuple) else (value,) * 3
    me = o.data
    a = me.color_attributes.get("Shade") or me.color_attributes.new("Shade", "BYTE_COLOR", "CORNER")
    for d in a.data:
        d.color = (*c, 1)
    return o


def bend(points, n=8):
    """A smooth curve through the points (Catmull-Rom), for pipes and handles without kinks."""
    p = [Vector(q) for q in points]
    p = [p[0] * 2 - p[1]] + p + [p[-1] * 2 - p[-2]]
    out = []
    for i in range(1, len(p) - 2):
        for k in range(n):
            t = k / n
            a, b, c, d = p[i - 1:i + 3]
            out.append(0.5 * ((2 * b) + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    return out + [p[-2]]


def stamp(text, size, depth, material):
    """Raised lettering lying flat, centred on the origin, its top at z = depth."""
    cu = bpy.data.curves.new("stamp", "FONT")
    cu.body, cu.size, cu.extrude, cu.bevel_depth = text, size, depth * 0.6, depth * 0.25
    cu.align_x, cu.align_y = "CENTER", "CENTER"
    cu.resolution_u = 3
    o = bpy.data.objects.new("stamp", cu)
    bpy.context.scene.collection.objects.link(o)
    K.select(o)
    bpy.ops.object.convert(target="MESH")
    return K.finish(K.active(), material, smooth=30)


# ------------------------------------------------------------------ unwrap and bake

def _prepare(o):
    """UVMap first, Decal second (when used), and a Shade colour everywhere if any part had one."""
    me = o.data
    keep = None
    if me.uv_layers.get("Decal"):
        keep = [0.0] * (2 * len(me.loops))
        me.uv_layers["Decal"].data.foreach_get("uv", keep)
    while me.uv_layers:
        me.uv_layers.remove(me.uv_layers[0])
    me.uv_layers.new(name="UVMap")
    if keep:
        me.uv_layers.new(name="Decal")
        me.uv_layers["Decal"].data.foreach_set("uv", keep)
    me.uv_layers.active = me.uv_layers["UVMap"]
    me.uv_layers["UVMap"].active_render = True


def _device():
    """BAKE_DEVICE=CUDA|OPTIX|CPU (default CUDA: its kernels ship ready to run; OptiX compiles for minutes first)."""
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    want = os.environ.get("BAKE_DEVICE", "CUDA")
    sc.cycles.device = "CPU"
    if want == "CPU":
        return
    try:
        p = bpy.context.preferences.addons["cycles"].preferences
        p.compute_device_type = want
        p.get_devices()
        for d in p.devices:
            d.use = d.type == want
        if any(d.use for d in p.devices):
            sc.cycles.device = "GPU"
    except Exception as e:
        print("bake on the CPU:", e)


def bake(objs, path, size=1024, wide=0.22, edge=0.018, tight=0.035, samples=40, margin=0.003, dry=False, limbs=False, bleed=48):
    """Unwraps the objects together into one square and bakes their mask to `path` (.jpg). limbs: a figure at rest; where
    an arm lies on the chest it is not really dark, so the shade is kept light. bleed: pixels painted round
    each island; several objects are baked one after the other, so keep it under half the gap between islands."""
    objs = [o for o in objs if o.type == "MESH"]
    for o in objs:
        _prepare(o)
    if bpy.context.mode != "OBJECT":
        bpy.ops.object.mode_set(mode="OBJECT")
    K.deselect()
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(60), island_margin=margin, area_weight=0.6)
    bpy.ops.object.mode_set(mode="OBJECT")

    if dry:
        return
    _device()
    sc = bpy.context.scene
    sc.cycles.samples = samples
    sc.cycles.use_denoising = False
    img = bpy.data.images.new("mask", size, size, alpha=False, float_buffer=False)
    img.colorspace_settings.name = "Non-Color"
    m = bpy.data.materials.new("bake")
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()

    def ao(dist, inside, local):
        n = nt.nodes.new("ShaderNodeAmbientOcclusion")
        n.samples = 16
        n.inside = inside
        n.only_local = local
        n.inputs["Distance"].default_value = dist
        return n.outputs["AO"]

    inv = nt.nodes.new("ShaderNodeMath")
    inv.operation = "SUBTRACT"
    inv.inputs[0].default_value = 1.0
    nt.links.new(ao(edge, True, True), inv.inputs[1])
    inv2 = nt.nodes.new("ShaderNodeMath")
    inv2.operation = "SUBTRACT"
    inv2.inputs[0].default_value = 1.0
    nt.links.new(ao(tight, False, False), inv2.inputs[1])
    comb = nt.nodes.new("ShaderNodeCombineColor")
    nt.links.new(ao(wide, False, False), comb.inputs[0])
    nt.links.new(inv.outputs[0], comb.inputs[1])
    nt.links.new(inv2.outputs[0], comb.inputs[2])
    em = nt.nodes.new("ShaderNodeEmission")
    nt.links.new(comb.outputs[0], em.inputs[0])
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    nt.links.new(em.outputs[0], out.inputs[0])
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = img
    nt.nodes.active = tex

    kept = {}
    for o in objs:
        kept[o] = [s.material for s in o.material_slots]
        for s in o.material_slots:
            s.material = m
    hidden = [o for o in bpy.data.objects if o.type == "MESH" and any(
        s.material and ("glow" in s.material.name or "glass" in s.material.name) for s in o.material_slots)]
    for o in hidden:
        if o not in objs:
            o.hide_render = True
    K.deselect()
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    sc.view_settings.view_transform = "Raw"
    bpy.ops.object.bake(type="EMIT", margin=bleed, margin_type="EXTEND", use_clear=True)
    if limbs:
        import numpy as np
        a = np.empty(size * size * 4, dtype=np.float32)
        img.pixels.foreach_get(a)
        a[0::4] = 0.62 + 0.38 * a[0::4]
        a[2::4] *= 0.35
        img.pixels.foreach_set(a)
    img.filepath_raw = path
    img.file_format = "JPEG"
    img.save(quality=92)
    for o in hidden:
        o.hide_render = False
    for o, ms in kept.items():
        for s, mm in zip(o.material_slots, ms):
            s.material = mm
    bpy.data.materials.remove(m)
    bpy.data.images.remove(img)
    print("baked   %s (%d objects, %d px)" % (os.path.basename(path), len(objs), size))


def export_glb(root, name, children=()):
    """K.export and prism_models.export_anim in one, writing the UV layers and the Shade colours too."""
    objs = [root]
    for c, parent in children:
        c.parent = parent
        c.matrix_parent_inverse = parent.matrix_world.inverted()
        objs.append(c)
    K.deselect()
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = root
    bpy.ops.export_scene.gltf(filepath=os.path.join(K.OUT, name + ".glb"), use_selection=True, export_format="GLB",
                              export_yup=True, export_apply=True, export_animations=False,
                              export_vertex_color="ACTIVE", export_all_vertex_colors=False)
    print("exported %-22s %6d tris" % (name, sum(K.tris(o) for o in objs if o.type == "MESH")))
    K.reset()
