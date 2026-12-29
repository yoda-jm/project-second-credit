"""A real human body for our rigs: MakeHuman's base mesh, shaped by its targets and skinned with its own weights
(all CC0, makehumancommunity.org), brought into the rest pose of a humanoid.Skeleton.
  MH_SRC   the folder with base.obj, default.mhskel, default_weights.mhw and the *.target files
  body = Body(sk, {"caucasian-male-young": 1, ...}, curl=...)   then body.mesh(name, keep, grow) makes Blender meshes whose
  vertex groups are the rig's bones (tagged "=" for humanoid._bind)."""
import bpy, json, math, os
import numpy as np
from mathutils import Matrix, Vector

SRC = os.environ.get("MH_SRC", "")
OURS = [("hips", ("root", "pelvis", "spine05", "special")), ("spine", ("spine04", "spine03")), ("chest", ("spine02", "spine01", "breast")),
        ("clavicle", ("clavicle", "shoulder")), ("arm", ("upperarm",)), ("forearm", ("lowerarm",)), ("hand", ("wrist", "finger", "metacarpal")),
        ("neck", ("neck",)), ("thigh", ("upperleg",)), ("shin", ("lowerleg",)), ("foot", ("foot",)), ("toe", ("toe",))]
SIDED = {"clavicle", "arm", "forearm", "hand", "thigh", "shin", "foot", "toe"}


def ours(b):
    for n, keys in OURS:
        if b.startswith(keys):
            return n + b[-2:] if n in SIDED else n
    return "head"


def _read_obj():
    v, vt, faces, group = [], [], [], ""
    for l in open(os.path.join(SRC, "base.obj")):
        p = l.split()
        if not p:
            continue
        if p[0] == "v":
            v.append([float(x) for x in p[1:4]])
        elif p[0] == "vt":
            vt.append([float(x) for x in p[1:3]])
        elif p[0] == "g":
            group = p[1]
        elif p[0] == "f":
            q = [x.split("/") for x in p[1:]]
            faces.append((group, [int(x[0]) - 1 for x in q], [int(x[1]) - 1 for x in q]))
    return np.array(v), np.array(vt), faces


def _turn(a, b):
    """The smallest rotation taking direction a to b (3 x 3)."""
    return np.array(Vector(a).rotation_difference(Vector(b)).to_matrix())


class Body:
    def __init__(self, sk, targets, curl=None, height=None, thumb=0.55, across_palm=(0.55, 0.8)):
        v, self.vt, self.faces = _read_obj()
        for t, k in targets.items():
            for l in open(os.path.join(SRC, t + ".target")):
                if l[0] != "#" and len(l) > 3:
                    i, x, y, z = l.split()
                    v[int(i)] += k * np.array([float(x), float(y), float(z)])
        v = np.stack([v[:, 0], -v[:, 2], v[:, 1]], 1) * 0.1      # metres, z up, facing -y
        skel = json.load(open(os.path.join(SRC, "default.mhskel")))
        W = json.load(open(os.path.join(SRC, "default_weights.mhw")))["weights"]
        J = lambda n: v[skel["joints"][n]].mean(0)
        B = {n: (J(b["head"]), J(b["tail"])) for n, b in skel["bones"].items()}
        n = len(v)
        # the fingers, closed as asked (degrees at each knuckle) about the line across the palm
        if curl:
            for X, s in (("L", 1), ("R", -1)):
                a, b = B["finger2-1." + X][0], B["finger5-1." + X][0]
                across = (b - a) / np.linalg.norm(b - a)
                for f in range(1, 6):
                    ax = across
                    if f == 1:   # the thumb closes over the others
                        d = B["finger3-1." + X][0] - B["wrist." + X][0]
                        ax = -d / np.linalg.norm(d) * across_palm[0] + across * across_palm[1]
                        ax /= np.linalg.norm(ax)
                    chain = ["finger%d-%d.%s" % (f, k, X) for k in (1, 2, 3)]
                    for k, name in enumerate(chain):
                        R = np.array(Matrix.Rotation(math.radians(curl[k] * (thumb if f == 1 else 1.0)) * s, 3, Vector(ax)))
                        o = B[name][0].copy()
                        w = np.zeros(n)
                        for m in chain[k:]:
                            for i, x in W.get(m, []):
                                w[i] += x
                        w = np.clip(w, 0, 1)[:, None]
                        v = v * (1 - w) + ((v - o) @ R.T + o) * w
                        for m in chain[k:]:
                            B[m] = tuple((q - o) @ R.T + o for q in B[m])
        self.w = {}
        for b, lst in W.items():
            a = self.w.setdefault(ours(b), np.zeros(n))
            for i, x in lst:
                a[i] += x
        tot = np.maximum(sum(self.w.values()), 1e-9)
        for b in self.w:
            self.w[b] /= tot
        # the shoulders: weights spread over more skin, so that raised arms stretch it instead of folding it in
        E = np.array(sorted({tuple(sorted((f[k], f[(k + 1) % len(f)]))) for g, f, _ in self.faces if g == "body" for k in range(len(f))}))
        deg = np.maximum(np.bincount(E.ravel(), minlength=n), 1)
        reach = np.zeros(n)
        for X in "LR":
            d = np.linalg.norm(v - B["upperarm01." + X][0], axis=1)
            reach = np.maximum(reach, np.clip((0.17 - d) / 0.08, 0, 1))
        for _ in range(9):
            for b in self.w:
                a = self.w[b]
                near = (np.bincount(E[:, 0], a[E[:, 1]], n) + np.bincount(E[:, 1], a[E[:, 0]], n)) / deg
                self.w[b] = a + (near - a) * 0.6 * reach
        body = sorted({i for g, f, _ in self.faces if g == "body" for i in f})
        lo, hi = v[body, 2].min(), v[body, 2].max()
        K = (height or sk.P["top"]) / (hi - lo)
        v = (v - [0, 0, lo]) * K
        B = {k: tuple((q - [0, 0, lo]) * K for q in t) for k, t in B.items()}
        # each bone of theirs onto ours: turned and stretched in the limbs, moved and stretched up and down in the trunk
        S = lambda b: (np.array(sk.head(b)), np.array(sk.tail(b)))
        dy = B["upperleg01.L"][0][1]
        out = np.zeros_like(v)
        # the trunk keeps its own proportions: only the hips, the shoulders and the crown are brought to ours
        top = v[body, 2].max()
        hip, sho = B["upperleg01.L"][0][2], B["upperarm01.L"][0][2]
        zs_t = [0.5 * hip, hip, sho, top]
        zs_o = [0.5 * sk.head("thigh.L").z, sk.head("thigh.L").z, sk.head("arm.L").z, sk.P["top"]]
        back = B["head"][0][1] - dy - sk.head("head").y
        trunk = np.stack([v[:, 0], v[:, 1] - dy, np.interp(v[:, 2], zs_t, zs_o)], 1)
        trunk[:, 1] -= np.interp(v[:, 2], [sho - 0.05, B["head"][0][2]], [0, back])
        for b, w in self.w.items():
            if not w.any():
                continue
            if b in ("hips", "spine", "chest", "neck", "head"):
                out += trunk * w[:, None]
                continue
            X = b[-1]
            a = {"clavicle": ("clavicle", 0, "upperarm01", 0), "arm": ("upperarm01", 0, "lowerarm01", 0), "forearm": ("lowerarm01", 0, "wrist", 0),
                 "hand": ("wrist", 0, "finger3-1", 0), "thigh": ("upperleg01", 0, "lowerleg01", 0), "shin": ("lowerleg01", 0, "foot", 0),
                 "foot": ("foot", 0, "toe2-1", 0), "toe": ("toe2-1", 0, "toe2-1", 1)}[b[:-2]]
            h, t = B["%s.%s" % (a[0], X)][a[1]], B["%s.%s" % (a[2], X)][a[3]]
            H, T = S(b)
            if b[:-2] == "clavicle":    # follows the trunk at the breastbone, ours at the shoulder
                H = np.array([h[0], h[1] - dy, np.interp(h[2], zs_t, zs_o)])
            d, D = t - h, T - H
            ld, lD = np.linalg.norm(d), np.linalg.norm(D)
            R = _turn(d / ld, D / lD)
            k = lD / ld if b[:-2] not in ("hand", "toe", "foot") else 1.0
            u = d / ld
            p = v - h
            p = p + np.outer(p @ u, u) * (k - 1)
            out += ((p @ R.T) + H) * w[:, None]
        self.v = out
        self.shape = v

    def bone(self):
        """The bone each vertex follows most, by name."""
        names = list(self.w)
        return np.array(names)[np.argmax(np.stack([self.w[b] for b in names]), 0)]

    def mesh(self, name, keep, material, grow=None, groups=("body",), smooth=0):
        """The faces whose vertices all pass keep(index), as a mesh with the MakeHuman unwrap and the rig's weights.
        grow(points, normals) -> points: swells cloth off the body."""
        fs = [(f, t) for g, f, t in self.faces if g in groups and all(keep[i] for i in f)]
        used = sorted({i for f, _ in fs for i in f})
        at = {i: k for k, i in enumerate(used)}
        me = bpy.data.meshes.new(name)
        me.from_pydata([tuple(self.v[i]) for i in used], [], [[at[i] for i in f] for f, _ in fs])
        uv = me.uv_layers.new(name="UVMap")
        k = 0
        for _, t in fs:
            for j in t:
                uv.data[k].uv = self.vt[j]
                k += 1
        me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
        me.update()
        if grow:
            p = np.array([v.co for v in me.vertices]); nr = np.array([v.normal for v in me.vertices])
            for v, q in zip(me.vertices, grow(p, nr)):
                v.co = q
        me.materials.append(material)
        o = bpy.data.objects.new(name, me)
        bpy.context.scene.collection.objects.link(o)
        o["bone"] = "="
        for b, w in self.w.items():
            idx = [k for k, i in enumerate(used) if w[i] > 0.004]
            if idx:
                vg = o.vertex_groups.new(name=b)
                for k in idx:
                    vg.add([k], float(w[used[k]]), "REPLACE")
        return o
