"""What stands in the room of the New Year film: materials, the tree, the furniture, the presents and the boxes. Used by room.py, inside Blender."""
import bpy, json, math, random
import numpy as np
from mathutils import Matrix, Vector
from mathutils.geometry import tessellate_polygon

def lin(h): return tuple(((h >> s & 255) / 255) ** 2.2 for s in (16, 8, 0)) + (1,)
def link(o, group=None):
    bpy.context.scene.collection.objects.link(o)
    if group: o.lightgroup = group
    return o
def obj(name, mesh, mat=None, at=(0, 0, 0), turn=(0, 0, 0), smooth=False, group=None):
    if mat: mesh.materials.append(mat)
    if smooth: mesh.polygons.foreach_set("use_smooth", [True] * len(mesh.polygons))
    o = bpy.data.objects.new(name, mesh); o.location = at; o.rotation_euler = turn; return link(o, group)
def mesh(name, v, f): m = bpy.data.meshes.new(name); m.from_pydata([tuple(p) for p in v], [], f); m.update(); return m

# MARK: materials
class Mat:
    """A material, written as one line for each node."""
    def __init__(self, name, **p):
        self.m = bpy.data.materials.new(name); self.m.use_nodes = True; self.t = self.m.node_tree; self.b = self.t.nodes["Principled BSDF"]
        for k, v in p.items(): self.set(self.b, k, v)
    def set(self, n, k, v):
        s = n.inputs[k] if isinstance(k, int) else n.inputs[k.replace("_", " ")]
        if isinstance(v, bpy.types.NodeSocket): self.t.links.new(v, s)
        else: s.default_value = v
    def n(self, kind, out=0, props={}, **p):
        n = self.t.nodes.new("ShaderNode" + kind)
        for k, v in props.items(): setattr(n, k, v)
        for k, v in p.items(): self.set(n, int(k[1:]) if k[0] == "i" and k[1:].isdigit() else k, v)
        return n.outputs[out]
    def ramp(self, f, *stops):
        n = self.t.nodes.new("ShaderNodeValToRGB"); self.t.links.new(f, n.inputs[0]); e = n.color_ramp.elements
        while len(e) < len(stops): e.new(0.5)
        for q, (x, c) in zip(e, stops): q.position = x; q.color = c if len(c) == 4 else (*c, 1)
        return n.outputs[0]
    def math(self, op, a, b=0.0): return self.n("Math", props={"operation": op}, i0=a, i1=b)
    def mix(self, f, a, b, how="MIX"):
        n = self.t.nodes.new("ShaderNodeMix"); n.data_type = "RGBA"; n.blend_type = how; self.set(n, 0, f); self.set(n, 6, a); self.set(n, 7, b); return n.outputs[2]
    def bump(self, h, strength, dist): self.set(self.b, "Normal", self.n("Bump", Height=h, Strength=strength, Distance=dist))

def paint(name, c, rough=.6, **p): return Mat(name, Base_Color=c if len(c) == 4 else (*c, 1), Roughness=rough, **p).m
def oak(name, dark=(.085, .046, .024), light=(.30, .185, .105), rough=.38, long=1.0):
    m = Mat(name); uv = m.n("UVMap"); r = m.n("Attribute", 2, {"attribute_name": "rnd"}); off = m.n("CombineXYZ", X=m.math("MULTIPLY", r, 37.0), Y=m.math("MULTIPLY", r, 91.0))
    p = m.n("VectorMath", props={"operation": "ADD"}, i0=uv, i1=off)
    def noise(sx, sy, det, dis, rough=.6): return m.n("TexNoise", Vector=m.n("Mapping", Vector=p, Scale=(sx, sy, 1)), Scale=1.0, Detail=det, Distortion=dis, Roughness=rough)
    big = noise(1.1 * long, 9, 3, 1.1); rings = m.math("FRACT", m.math("MULTIPLY", big, 11.0)); rings = m.ramp(rings, (0, (.15,) * 3), (.55, (.6,) * 3), (.9, (1,) * 3), (1, (.15,) * 3))
    fine = noise(5, 260, 5, .2, .7); pore = m.ramp(noise(16, 420, 2, 0), (.60, (0, 0, 0)), (.72, (1, 1, 1)))
    f = m.math("ADD", m.math("MULTIPLY", rings, .32), m.math("ADD", m.math("MULTIPLY", fine, .55), m.math("MULTIPLY", r, .30)))
    c = m.ramp(f, (.22, dark), (.85, light)); c = m.mix(m.math("MULTIPLY", pore, .45), c, (*[x * .45 for x in dark], 1))
    m.set(m.b, "Base_Color", c); m.set(m.b, "Roughness", m.math("ADD", rough - .06, m.math("MULTIPLY", fine, .16))); m.set(m.b, "Coat_Weight", .25); m.set(m.b, "Coat_Roughness", .22)
    m.bump(m.math("SUBTRACT", m.math("MULTIPLY", fine, .5), m.math("MULTIPLY", pore, .5)), .25, .0006); return m.m

# MARK: shapes
def slab(w, d, h, r=.002, seg=2, rnd=None):
    """A box with rounded edges, its middle at the bottom."""
    import bmesh
    b = bmesh.new(); bmesh.ops.create_cube(b, size=1)
    for v in b.verts: v.co = Vector((v.co.x * w, v.co.y * d, (v.co.z + .5) * h))
    if r: bmesh.ops.bevel(b, geom=list(b.edges), offset=r, segments=seg, affect="EDGES", profile=.6)
    m = bpy.data.meshes.new("slab"); b.to_mesh(m); b.free(); return m
def lathe(prof, n=64, name="lathe"):
    """Turned on a wheel: radius and height, from below to above."""
    v, f = [], []
    for i in range(n):
        a = 2 * math.pi * i / n; v += [(r * math.cos(a), r * math.sin(a), z) for r, z in prof]
    k = len(prof)
    for i in range(n):
        j = (i + 1) % n; f += [(i * k + q, j * k + q, j * k + q + 1, i * k + q + 1) for q in range(k - 1)]
    m = mesh(name, v, f); m.polygons.foreach_set("use_smooth", [True] * len(m.polygons)); return m
def tube(pts, r, n=6, name="tube", close=False):
    pts = [Vector(p) for p in pts]; v, f = [], []; up = Vector((0, 0, 1)); k = len(pts); rr = r if callable(r) else (lambda q: r)
    for i, p in enumerate(pts):
        d = (pts[(i + 1) % k] - pts[i - 1]) if close else (pts[min(k - 1, i + 1)] - pts[max(0, i - 1)]); d.normalize()
        s = d.cross(up); s = d.cross(Vector((1, 0, 0))) if s.length < 1e-3 else s; s.normalize(); t = s.cross(d); up = t
        for j in range(n): a = 2 * math.pi * j / n; v.append(p + (s * math.cos(a) + t * math.sin(a)) * rr(i / max(1, k - 1)))
    for i in range(k if close else k - 1):
        for j in range(n): a, b = i * n + j, i * n + (j + 1) % n; c, d = ((i + 1) % k) * n + j, ((i + 1) % k) * n + (j + 1) % n; f.append((a, b, d, c))
    m = mesh(name, v, f); m.polygons.foreach_set("use_smooth", [True] * len(m.polygons)); return m
def biscuit(outline, h, r, inset=True):
    """An outline that was cut out of dough: rounded above."""
    c = bpy.data.curves.new("dough", "CURVE"); c.dimensions = "2D"; c.fill_mode = "BOTH"; c.extrude = max(0, h / 2 - r); c.bevel_depth = r; c.bevel_resolution = 3; c.offset = -r if inset else 0
    s = c.splines.new("POLY"); s.points.add(len(outline) - 1); s.use_cyclic_u = True
    for p, q in zip(s.points, outline): p.co = (q[0], q[1], 0, 1)
    o = bpy.data.objects.new("dough", c); m = bpy.data.meshes.new_from_object(o); bpy.data.objects.remove(o); m.polygons.foreach_set("use_smooth", [True] * len(m.polygons)); return m
def star2(r, k=.5, n=5, turn=math.pi / 2): return [((r if i % 2 == 0 else r * k) * math.cos(math.pi * i / n + turn), (r if i % 2 == 0 else r * k) * math.sin(math.pi * i / n + turn)) for i in range(2 * n)]
def soft2(p, times=2):
    for _ in range(times): p = [q for a, b in zip(p, p[1:] + p[:1]) for q in ((a[0] * .75 + b[0] * .25, a[1] * .75 + b[1] * .25), (a[0] * .25 + b[0] * .75, a[1] * .25 + b[1] * .75))]
    return p

# MARK: the tree
LIGHTS = {"white": (1.0, .50, .17), "red": (1.0, .035, .02), "gold": (1.0, .33, .03), "green": (.05, .85, .16), "blue": (.04, .20, 1.0), "pink": (1.0, .07, .32)}
def tree(at=(0, 0, 0), H=1.56, z0=.33, R=.60, seed=4, watt=.075, glow=13, groups=None):
    """A fir with needles, a string of lights and glass balls. Each kind of light is in a group of its own, so that it can blink afterwards."""
    g = random.Random(seed); at = Vector(at)
    n = Mat("needles"); rnd = n.n("ObjectInfo", 5); h = n.n("Attribute", 2, {"attribute_name": "tip"})
    c = n.mix(rnd, (.010, .040, .016, 1), (.028, .085, .026, 1)); n.set(n.b, "Base_Color", n.mix(n.math("MULTIPLY", h, .55), c, (.075, .16, .045, 1))); n.set(n.b, "Roughness", .42); n.set(n.b, "Specular_IOR_Level", .45)
    bark = paint("bark", (.055, .032, .018), .85); sprigs = []
    for k in range(7): # a little twig, 8 cm long, full of needles
        v, f, tip = [], [], []; N = 150
        for i in range(N):
            z = (i + g.random()) / N; a = g.uniform(0, 2 * math.pi); l = (.0165 - .005 * z) * g.uniform(.8, 1.15); lean = .55 + .5 * z + g.uniform(-.1, .1)
            d = Vector((math.cos(a), math.sin(a) * .75 + .22, lean)).normalized(); s = d.cross(Vector((0, 0, 1))).normalized() * .00062; o = Vector((0, 0, z * .08)); b = len(v)
            v += [o - s, o + s, o + d * l * .7 + s * .9, o + d * l, o + d * l * .7 - s * .9]; f.append((b, b + 1, b + 2, b + 3, b + 4)); tip += [0, 0, .7, 1, .7] if z < .8 else [.5, .5, 1, 1, 1]
        b = len(v); v += [(.0012, 0, 0), (-.0006, .001, 0), (-.0006, -.001, 0), (.0004, 0, .08), (-.0002, .0003, .08), (-.0002, -.0003, .08)]; f += [(b, b + 1, b + 4, b + 3), (b + 1, b + 2, b + 5, b + 4), (b + 2, b, b + 3, b + 5)]; tip += [0] * 6
        m = mesh("sprig", v, f); m.attributes.new("tip", "FLOAT", "POINT").data.foreach_set("value", tip); m.materials.append(n.m); sprigs.append(m)
    def put(p, d, s, roll):
        o = bpy.data.objects.new("sprig", g.choice(sprigs)); d = d.normalized(); o.matrix_world = Matrix.Translation(at + p) @ (d.to_track_quat("Z", "Y").to_matrix() @ Matrix.Rotation(roll, 3, "Z")).to_4x4() @ Matrix.Diagonal((s, s, s, 1)); link(o)
    def along(p, d, long, roll, thin=1.0):
        steps = max(1, round(long / .062)); q = Vector(p)
        for i in range(steps): s = long / steps / .068 * thin; put(q, d, s, roll + g.uniform(-.5, .5)); q = q + d * (long / steps); d = (d + Vector((0, 0, .05))).normalized()
    obj("trunk", tube([(0, 0, .05), (0, 0, H * .5), (0, 0, H - .05)], lambda k: .026 * (1 - k) + .004, 10), bark, at); tips = []; z = z0; turn = 0
    while z < H - .05:
        e = (z - z0) / (H - z0); long = R * (1 - e) ** .92 + .045; count = max(5, round(8.5 - 3 * e)); turn += 2.4
        for i in range(count):
            a = turn + 2 * math.pi * (i + g.uniform(-.22, .22)) / count; L = long * g.choice([g.uniform(.86, 1.08), g.uniform(.86, 1.08), g.uniform(.5, .8)]); out = Vector((math.cos(a), math.sin(a), 0)); lift = .14 + .75 * e ** 2 + g.uniform(-.08, .10); sag = g.uniform(.22, .52) * (1 - e)
            def way(k): return out * (L * k) + Vector((0, 0, z + g_off + L * (lift * k - sag * k * k * .9 + .16 * k ** 4)))
            g_off = g.uniform(-.045, .045); steps = max(3, int(L / .05)); pts = [way(k / steps) for k in range(steps + 1)]
            obj("branch", tube(pts, lambda k, L=L: (.0045 * (1 - k) + .0012) * (.6 + L), 5), bark, at)
            for k in range(1, steps + 1):
                p, d = pts[k], (pts[k] - pts[k - 1]).normalized(); side = d.cross(Vector((0, 0, 1))).normalized(); f = k / steps
                if f > .22: along(pts[k - 1], d, (pts[k] - pts[k - 1]).length, 0, 1.05)
                for s in (-1, 1): # twigs to both sides, shorter towards the tip
                    if f < .16: continue
                    l = L * (.44 * (1 - f) + .12) * g.uniform(.7, 1.15); w = (d * .75 + side * s * g.uniform(.65, .95) + Vector((0, 0, g.uniform(-.34, .12)))).normalized(); along(p, w, l, 0 if s > 0 else math.pi)
                    if l > .1:
                        for q in (.35, .7): along(p + w * l * q, (w * .8 + side.cross(Vector((0, 0, 1))) * -s * .1 + d * .75).normalized(), l * .42, 0)
            along(pts[-1], (pts[-1] - pts[-2]).normalized(), .05, 0); tips.append((pts[-1], pts[-2], e))
        z += .054 - .016 * e
    along(Vector((0, 0, H - .09)), Vector((0, 0, 1)), .10, 0)
    # the string of lights goes round and round, a little inside the tips
    path = []; turns, N = 10.5, 235
    for i in range(N * 3):
        k = i / (N * 3); e = k ** 1.18; a = turns * 2 * math.pi * k; r = (R * (1 - e) ** .92 + .045) * (.90 + .07 * math.sin(i * .9) + .05 * math.sin(i * .37)); path.append(Vector((r * math.cos(a), r * math.sin(a), z0 + .02 + e * (H - z0 - .12) - .15 * (1 - e) * R + .012 * math.sin(i * 1.3))))
    obj("wire", tube(path, .0011, 5), paint("wire", (.01, .03, .015), .5), at); names = list(LIGHTS); lamps = []
    bulb = lathe([(0, 0), (.0032, .0004), (.0036, .004), (.0033, .009), (.0018, .0125), (0, .0136)], 10); data, shells = {}, {}
    for k, col in LIGHTS.items():
        big = max(col); m = Mat("bulb " + k, Base_Color=(*[.4 + .6 * x for x in col], 1), Emission_Color=(*[x * .93 + .07 * big for x in col], 1), Emission_Strength=glow * (1.8 if k == "white" else .62), Roughness=.2).m; m.cycles.emission_sampling = "NONE"; b = bulb.copy(); b.materials.append(m); shells[k] = b
        l = bpy.data.lights.new("lamp " + k, "POINT"); l.color = col; l.energy = watt * (1 if k == "white" else 1.9); l.shadow_soft_size = .005; data[k] = l
    for i in range(N):
        k = "white" if i % 2 == 0 else names[1 + (i // 2 * 3 + i // 10) % 5]; p = path[i * 3 + 1] + Vector((0, 0, .006)); grp = (groups or {}).get(k)
        o = obj("bulb", shells[k], None, at + p, (g.uniform(-.9, .9), g.uniform(-.9, .9), 0), group=grp); o.scale = (.95,) * 3 if k == "white" else (1.75,) * 3; o.visible_diffuse = False; o.visible_shadow = False
        q = bpy.data.objects.new("lamp", data[k]); q.location = at + p + Vector((0, 0, .008)) + Vector((p.x, p.y, 0)).normalized() * .006; q.visible_camera = False; q.visible_glossy = False; link(q, grp); lamps.append(at + p)
    # glass balls, some shiny, some matt
    kinds = [paint("gold", (.95, .58, .20), .13, Metallic=1.0), paint("rose", (.62, .045, .085), .10, Metallic=.85, Coat_Weight=1.0), paint("matt white", (.80, .74, .66), .45), paint("old gold", (.80, .50, .22), .38, Metallic=1.0), paint("teal", (.02, .16, .15), .10, Metallic=.8, Coat_Weight=1.0)]
    cap = paint("cap", (.75, .60, .35), .3, Metallic=1.0); balls = []
    for m in kinds:
        b = lathe([(0, -1)] + [(math.sin(a), -math.cos(a)) for a in [math.pi * i / 24 for i in range(1, 24)]] + [(0, 1)], 40); b.materials.append(m); balls.append(b)
    hold = lathe([(.0065, 0), (.0068, .007), (.004, .009), (0, .0095)], 16); hook = tube([(.004 * math.cos(a), 0, .013 + .0045 * math.sin(a)) for a in [2 * math.pi * i / 12 for i in range(12)]], .0005, 5, close=True)
    for m in (hold, hook): m.materials.append(cap)
    placed = []; order = sorted(tips, key=lambda q: g.random())
    for p, q, e in order:
        r = g.choice([.022, .027, .031]) * (1 - .3 * e); c = p * .93 + q * .07 - Vector((0, 0, r + .020))
        if e > .88 or any((c - x).length < .135 for x in placed): continue
        placed.append(c); k = len(placed) % len(kinds); o = obj("ball", balls[k], None, at + c); o.scale = (r,) * 3; obj("cap", hold, None, at + c + Vector((0, 0, r - .001))); obj("hook", hook, None, at + c + Vector((0, 0, r - .001)), (0, 0, g.uniform(0, 3)))
        if len(placed) > 54: break
    gold = paint("star", (.98, .66, .25), .25, Metallic=1.0, Emission_Color=(1, .55, .18, 1), Emission_Strength=.6); gold.cycles.emission_sampling = "NONE"; s = star2(.062, .46); v = [(x, y, 0) for x, y in s] + [(0, 0, .016), (0, 0, -.016)]
    obj("top", mesh("top", v, [(i, (i + 1) % 10, 10) for i in range(10)] + [((i + 1) % 10, i, 11) for i in range(10)]), gold, at + Vector((0, 0, H + .055)), (math.pi / 2, 0, .12))
    # it stands in a basket
    b = Mat("basket", Roughness=.75); u = b.n("TexCoord", 3); wv = b.n("TexWave", 0, {"wave_type": "BANDS", "bands_direction": "Z"}, Vector=u, Scale=26.0, Distortion=1.5, Detail=2.0); b.set(b.b, "Base_Color", b.ramp(wv, (.1, (.12, .062, .028)), (.9, (.40, .25, .13)))); b.bump(wv, .9, .004)
    obj("basket", lathe([(0, .002), (.110, .002), (.116, .01), (.135, .10), (.142, .185), (.148, .192), (.146, .200), (.137, .198), (.130, .17), (.122, .165), (0, .165)], 72), b.m, at); return lamps

# MARK: the boxes, from the templates of the app
class Box:
    """One of `foldtool mesh`: a sheet of card for every panel, round on the outside of its folds, with the pattern printed on it."""
    K = 9 # points of the print for a millimetre
    def __init__(self, path, name):
        from PIL import Image, ImageDraw
        d = self.d = json.load(open(f"{path}/{name}.json")); self.t = d["t"]; self.parts = []; self.n = len(d["frames"]) - 1; srgb = lambda c: tuple(round(255 * x) for x in c); line = lambda c: tuple(x ** 2.2 for x in c)
        def card(which, base):
            m = Mat(f"{name} {which}", Roughness=.62 if not d["kraft"] else .8, Specular_IOR_Level=.35); u = m.n("TexCoord", 3); f = m.n("TexNoise", Vector=u, Scale=900.0, Detail=3.0); g = m.n("TexNoise", Vector=u, Scale=60.0, Detail=5.0)
            c = base(m); c = m.mix(m.math("MULTIPLY", g, .10 if not d["kraft"] else .3), c, m.mix(1.0, c, (.62, .60, .56, 1), "MULTIPLY")); m.set(m.b, "Base_Color", c); m.bump(m.math("ADD", f, m.math("MULTIPLY", g, .6)), .16 if not d["kraft"] else .3, .00016); return m.m
        core = (.55, .33, .14, 1) if d["kraft"] else (.89, .86, .80, 1); inn = card("inside", lambda m: m.n("RGB") if False else m.mix(0.0, (*line(d["inside"]), 1), (0, 0, 0, 1))); edge = card("edge", lambda m: m.mix(0.0, core, (0, 0, 0, 1)))
        for i, p in enumerate(d["pieces"]):
            x0, y0, x1, y1 = p["box"]; k = self.K; W, H = max(8, round((x1 - x0) * k)), max(8, round((y1 - y0) * k)); im = Image.new("RGB", (W, H), srgb(d["paper"])); at = lambda q: [((x - x0) * k, (y - y0) * k) for x, y in q]
            if p["solid"]:
                dr = ImageDraw.Draw(im)
                for q in p["solid"]: dr.polygon(at(q), fill=srgb(d["ink"]))
            for q in ([] if not p["faint"] else [0, 1]): # two directions of bars, one over the other
                half = p["faint"][: len(p["faint"])]; ov = Image.new("L", (W, H), 0); dr = ImageDraw.Draw(ov); up = [s for s in half if abs(s[1][0] - s[0][0]) < abs(s[2][1] - s[1][1])]; other = [s for s in half if s not in up]
                for s in (up if q == 0 else other): dr.polygon(at(s), fill=118)
                im.paste(Image.new("RGB", (W, H), srgb(d["ink"])), (0, 0), ov)
            px = np.asarray(im.transpose(Image.FLIP_TOP_BOTTOM).convert("RGBA"), np.float32) / 255; img = bpy.data.images.new(f"{name}{i}", W, H); img.pixels.foreach_set(np.ascontiguousarray(px[::-1][::-1]).ravel()); img.pack()
            out = card(f"print {i}", lambda m: m.n("TexImage", 0, {"image": img}, Vector=m.n("UVMap")))
            self.parts.append(self._part(p, i, (out, inn, edge), (x0, y0, x1, y1)))
    def _part(self, p, i, mats, b):
        """What stays the same while it folds: corners as (panel, x, y, z) with the panel and place their normal comes from."""
        t = self.t; P, N, faces, mat, uv = [], [], [], [], []; kids = {}; pan = p["panels"]
        for j, q in enumerate(pan):
            if q["parent"] >= 0 and q["soft"]: kids.setdefault(j, []).append((q["parent"], q["hinge"])); kids.setdefault(q["parent"], []).append((j, q["hinge"]))
        flat = lambda v: ((v[0] - b[0]) / (b[2] - b[0]), 1 - (v[1] - b[1]) / (b[3] - b[1]))
        def near(j, v):
            for o, (a, c) in kids.get(j, []):
                l = math.dist(a, c)
                if l > 1e-6 and abs((c[0] - a[0]) * (v[1] - a[1]) - (c[1] - a[1]) * (v[0] - a[0])) / l < .05 and -.1 < ((v[0] - a[0]) * (c[0] - a[0]) + (v[1] - a[1]) * (c[1] - a[1])) / l < l + .1: return o
            return j
        # a round face is made of narrow strips: where two of them meet the sheet goes on, without an edge
        meet, key = {}, lambda a, c: tuple(sorted(tuple(round(x * 20) for x in v) for v in (a, c)))
        for j, q in enumerate(pan):
            for a, c in zip(q["poly"], q["poly"][1:] + q["poly"][:1]): meet.setdefault(key(a, c), []).append((j, a, c))
        def goes_on(j, k):
            if any(o == k for o, _ in kids.get(j, [])): return True
            u, v = pan[j]["parent"], pan[k]["parent"]; return u >= 0 and v >= 0 and any(o == v for o, _ in kids.get(u, []))
        meet = {e: q for e, q in meet.items() if len(q) == 2 and goes_on(q[0][0], q[1][0])}
        for j, q in enumerate(pan):
            zi = q["layer"] * t; loops = [q["poly"]] + q["holes"]; flatv = [v for l in loops for v in l]; tri = tessellate_polygon([[Vector((*v, 0)) for v in l] for l in loops])
            for z, sign, m in ((zi, 1, 1), (zi - t, -1, 0)):
                o = len(P); P += [(j, v[0], v[1], z) for v in flatv]; N += [("n", j, near(j, v), sign) for v in flatv]; uv += [flat(v) for v in flatv]
                for a, c, e in tri:
                    ar = (flatv[c][0] - flatv[a][0]) * (flatv[e][1] - flatv[a][1]) - (flatv[c][1] - flatv[a][1]) * (flatv[e][0] - flatv[a][0])
                    if abs(ar) > 1e-9: faces.append((o + a, o + c, o + e) if (ar > 0) == (sign > 0) else (o + a, o + e, o + c)); mat.append(m)
            for l in loops:
                area = sum(a[0] * c[1] - a[1] * c[0] for a, c in zip(l, l[1:] + l[:1])); turn = 1 if (area > 0) == (l is loops[0]) else -1
                for a, c in zip(l, l[1:] + l[:1]):
                    if math.dist(a, c) < .05 or key(a, c) in meet: continue
                    s = ((c[1] - a[1]) * turn / math.dist(a, c), -(c[0] - a[0]) * turn / math.dist(a, c)); o = len(P); P += [(j, *a, zi - t), (j, *c, zi - t), (j, *c, zi), (j, *a, zi)]; N += [("s", j, s, 0)] * 4; uv += [flat(a), flat(c), flat(c), flat(a)]; faces.append((o, o + 1, o + 2, o + 3)); mat.append(2)
        for (j, a, c), (k, e, g) in meet.values():
            if math.dist(a, e) > math.dist(a, g): e, g = g, e
            for sign, m in ((1, 1), (-1, 0)):
                o = len(P); P += [(i_, *v, pan[i_]["layer"] * t - (t if sign < 0 else 0)) for i_, v in ((j, a), (k, e), (k, g), (j, c))]; N += [("n", j, k, sign)] * 4; uv += [flat(v) for v in (a, e, g, c)]; faces.append((o, o + 1, o + 2, o + 3)); mat.append(m)
        arcs = []; S = 5
        for j, q in enumerate(pan):
            if q["parent"] < 0 or not q["folds"]: continue
            a, c = q["hinge"]; o = len(P); arcs.append((o, q["parent"], j, a, c, q["layer"] * t))
            for s in range(S + 2): P += [(j, *a, 0), (j, *c, 0)]; N += [("a", j, 0, 0)] * 2; uv += [flat(a), flat(c)]
            mid = np.mean(q["poly"], 0); left = (c[0] - a[0]) * (mid[1] - a[1]) - (c[1] - a[1]) * (mid[0] - a[0]) > 0 # its printed side has to face outwards, or the fold is black
            for s in range(S + 1): f = (o + 2 * s, o + 2 * s + 1, o + 2 * s + 3, o + 2 * s + 2); faces.append(f[::-1] if left else f); mat.append(0)
        m = bpy.data.meshes.new(p["name"]); m.from_pydata([(0, 0, 0)] * len(P), [], faces); [m.materials.append(x) for x in mats]; m.polygons.foreach_set("material_index", mat); m.polygons.foreach_set("use_smooth", [True] * len(faces)); loops = np.array([v for f in faces for v in f]); l = m.uv_layers.new(name="UVMap"); l.data.foreach_set("uv", np.array(uv, np.float32)[loops].ravel())
        o = bpy.data.objects.new(p["name"], m); link(o); return {"o": o, "m": m, "P": np.array(P, float), "N": N, "arcs": arcs, "loops": loops, "S": S, "i": i, "root": next(j for j, q in enumerate(pan) if q["parent"] < 0)}
    def frame(self, t):
        x = min(self.n, max(0, t * self.n)); a, b = int(math.floor(x)), int(math.ceil(x)); F = self.d["frames"]
        return F[a] if a == b else [[(np.array(u) * (1 - x + a) + np.array(v) * (x - a)) for u, v in zip(p, q)] for p, q in zip(F[a], F[b])]
    def pose(self, part, t, rest=False):
        """Folds one part. With `rest` its first panel stays where it is when the box is finished."""
        q = self.parts[part]; F = np.array(self.frame(t)[part], float); E = np.array(self.d["frames"][-1][part], float)
        if rest:
            r = q["root"]; A, B = F[r][1:].T, E[r][1:].T; M = B @ np.linalg.inv(A); s = E[r][0] - M @ F[r][0]; F = np.concatenate([(F[:, :1] @ M.T) + s, F[:, 1:] @ M.T], 1)
        j = q["P"][:, 0].astype(int); v = F[j, 0] + F[j, 1] * q["P"][:, 1:2] + F[j, 2] * q["P"][:, 2:3] + F[j, 3] * q["P"][:, 3:4]; n = np.zeros_like(v); e = F[:, 3]
        kind = [k[0] for k in q["N"]]
        for i, (k, p, x, s) in enumerate(q["N"]):
            if k == "n": w = e[p] + e[x] if x != p else e[p]; n[i] = w * s
            elif k == "s": n[i] = F[p, 1] * x[0] + F[p, 2] * x[1]
        T, S = self.t, q["S"]
        for (o, p, c, a, b, z) in q["arcs"]:
            h = [F[p, 0] + F[p, 1] * u[0] + F[p, 2] * u[1] for u in (a, b)]; pn, cn = e[p], e[c]; ang = math.acos(max(-1, min(1, float(pn @ cn))))
            for s in range(S + 2):
                k = min(1, s / S); d = -(pn * (1 - k) + cn * k) if math.sin(ang) < .02 else -(pn * math.sin((1 - k) * ang) + cn * math.sin(k * ang)) / math.sin(ang); d = d / (np.linalg.norm(d) + 1e-12)
                off = d * T * .995 + (cn * z if s == S + 1 else 0)
                for w in (0, 1): v[o + 2 * s + w] = h[w] + off; n[o + 2 * s + w] = d
        n /= np.linalg.norm(n, axis=1)[:, None] + 1e-12; m = q["m"]; m.vertices.foreach_set("co", (v * .001).astype(np.float32).ravel()); m.update()
        # a face whose shading looks the other way than the face itself would be black
        if "of" not in q: k = np.zeros(len(m.polygons), int); m.polygons.foreach_get("loop_total", k); q["of"] = np.repeat(np.arange(len(k)), k)
        g = np.zeros(len(m.polygons) * 3, np.float32); m.polygons.foreach_get("normal", g); g = g.reshape(-1, 3)[q["of"]]; l = n[q["loops"]]; w = np.bincount(q["of"], (g * l).sum(1)); l = l * np.where(w[q["of"]] < 0, -1, 1)[:, None]
        m.normals_split_custom_set(l.astype(np.float32)); m.update(); return v
    def finish(self):
        for i in range(len(self.parts)): self.pose(i, 1)
    def bounds(self): v = np.concatenate([self.pose(i, 1) for i in range(len(self.parts))]); return v.min(0), v.max(0)
    def place(self, at, turn=0, parts=None, centre=None):
        """Puts the finished box with the middle of its foot at a place on the floor."""
        if centre is None and hasattr(self, "centre"): centre = self.centre
        if centre is None: lo, hi = self.bounds() if self.d["style"] != "drawer" else (np.array([-49, -66, 0.]), np.array([49, 66, 42.])); centre = ((lo + hi) / 2)[:2].tolist() + [float(lo[2])]
        self.centre = centre; M = Matrix.Translation(at) @ Matrix.Rotation(math.radians(turn), 4, "Z") @ Matrix.Translation([-c * .001 for c in centre])
        for i, q in enumerate(self.parts):
            # the drawer of the app is shown half open: here it is pushed in
            if parts is None or i in parts: q["o"].matrix_world = M @ Matrix.Translation((0, .0554, 0)) if self.d["style"] == "drawer" and i == 1 else M
        return M
    def show(self, on, parts=None):
        for i, q in enumerate(self.parts):
            if parts is None or i in parts: q["o"].hide_render = not on
