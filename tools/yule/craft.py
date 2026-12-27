"""Seven boxes that fold themselves on coloured paper, for the DIY film. craft.py <work folder> <shot> <what> <scale> <samples> …
  look <seconds> …: quick pictures        frames <first> <step>: every picture        check [step]: does anything pass through something else
The work folder holds mesh/ from `foldtool mesh <folder> diy` and store.png, the page in the App Store."""
from table import *
from plan import BEAT, SHOTS, ORDER, drawn
#        backdrop            how the box lies  camera on the sheet (width seen, how steep)  camera on the box
LOOK = {"gift": ((.010, .120, .125), -28, 350, 58, 158, 40), "pillow": ((.50, .030, .040), 34, 315, 58, 172, 44), "popcorn": ((.050, .290, .56), -26, 345, 58, 158, 36), "pyramid": ((.42, .055, .20), -20, 320, 58, 146, 34),
        "cracker": ((.17, .085, .36), 14, 315, 58, 204, 42), "milk": ((.80, .150, .085), -30, 340, 58, 166, 30), "house": ((.028, .165, .085), -32, 350, 58, 146, 33), "all": ((.010, .120, .125), 0, 0, 0, 420, 27), "card": ((.010, .120, .125), 0, 0, 0, 200, 70)}
ease = lambda k: k * k * (3 - 2 * k)
def ground(c):
    """A big sheet of coloured paper, a little uneven."""
    m = Mat("backdrop", Roughness=.86, Specular_IOR_Level=.25); u = m.n("TexCoord", 3); a = m.n("TexNoise", Vector=u, Scale=3.0, Detail=3.0); f = m.n("TexNoise", Vector=u, Scale=1300.0, Detail=4.0); m.set(m.b, "Base_Color", m.mix(a, (*[x * .90 for x in c], 1), (*[min(1, x * 1.10) for x in c], 1))); m.bump(f, .30, .00025)
    q = mesh("backdrop", [(-3, -3, 0), (3, -3, 0), (3, 3, 0), (-3, 3, 0)], [(0, 1, 2, 3)]); return obj("backdrop", q, m.m)
def lines(b):
    """The template as it is printed on the inside: where to cut, and dashes where to fold."""
    for i, p in enumerate(b.d["pieces"]):
        x0, y0, x1, y1 = p["box"]; k = 9; W, H = max(8, round((x1 - x0) * k)), max(8, round((y1 - y0) * k)); im = Image.new("RGB", (W, H), tuple(round(255 * x) for x in b.d["inside"])); dr = ImageDraw.Draw(im); at = lambda q: ((q[0] - x0) * k, (q[1] - y0) * k); grey = (150, 156, 168)
        for q in p["panels"]:
            if q["parent"] < 0 or not q["folds"] or q["soft"]: continue
            u, v = q["hinge"]; l = math.dist(u, v); n = max(1, int(l / 2.6) | 1)
            for e in range(0, n, 2): dr.line([at((u[0] + (v[0] - u[0]) * z / n, u[1] + (v[1] - u[1]) * z / n)) for z in (e, e + 1)], fill=grey, width=5)
        net = b.net(i)
        for r in [net.exterior, *net.interiors]: dr.line([at(v) for v in r.coords], fill=(60, 62, 70), width=6)
        px = np.asarray(im.transpose(Image.FLIP_TOP_BOTTOM).convert("RGBA"), np.float32) / 255; g = bpy.data.images.new(f"inside{i}", W, H); g.pixels.foreach_set(np.ascontiguousarray(px).ravel()); g.pack()
        m = Mat(f"inside {i}", Roughness=.62, Specular_IOR_Level=.35); m.set(m.b, "Base_Color", m.n("TexImage", 0, {"image": g}, Vector=m.n("UVMap"))); m.bump(m.n("TexNoise", Vector=m.n("TexCoord", 3), Scale=900.0, Detail=3.0), .16, .00016); b.parts[i]["m"].materials[1] = m.m
class Net(Box):
    """A box that also knows its flat sheet."""
    def net(self, i):
        n = unary_union([Polygon(q["poly"], q["holes"]).buffer(.03, join_style="mitre") for q in self.d["pieces"][i]["panels"]]); return n if n.geom_type == "Polygon" else max(n.geoms, key=lambda g: g.area)
    def flat(self, i):
        """From the drawing of a piece to where it lies on the sheet."""
        F = np.array(self.d["frames"][0][i][self.parts[i]["root"]]); return lambda q: (F[0][0] + F[1][0] * q[0] + F[2][0] * q[1], F[0][1] + F[1][1] * q[0] + F[2][1] * q[1])
    def pose(self, part, t, rest=False):
        """What lies one layer further in or out does so only once it is folded: on the sheet everything is one piece of paper."""
        q = self.parts[part]; pan = self.d["pieces"][part]["panels"]; F = np.array(self.frame(t)[part]); q.setdefault("P0", q["P"].copy()); q.setdefault("arcs0", list(q["arcs"]))
        off = np.array([0 if p["parent"] < 0 else p["layer"] * self.t * (min(1, math.degrees(math.acos(max(-1, min(1, float(F[j][3] @ F[p["parent"]][3]) / (np.linalg.norm(F[j][3]) * np.linalg.norm(F[p["parent"]][3])))))) / 25) - 1) for j, p in enumerate(pan)])
        P = q["P0"].copy(); real = np.array([k[0] != "a" for k in q["N"]]); P[real, 3] += off[P[real, 0].astype(int)]; q["P"] = P; q["arcs"] = [(o, p, c, a, b, z + off[c]) for o, p, c, a, b, z in q["arcs0"]]; return super().pose(part, t, rest)
    def panel(self, i, j, t):
        """Where one panel is at a moment, as a matrix from the drawing."""
        F = np.array(self.frame(t)[i][j]); return Matrix([[F[1][k], F[2][k], F[3][k], F[0][k] * .001] for k in range(3)] + [[0, 0, 0, 1]])

def tie(c, L=.017, H=.008, w=.0065, tails=((-62, .020), (-118, .022)), fall=.35):
    """A small bow of satin ribbon: its knot at the origin, z away from what it is tied to, the loops along x."""
    r = Mat("ribbon", Base_Color=(*c, 1), Roughness=.36, Sheen_Weight=.35); r.bump(r.n("TexWave", 1, {"bands_direction": "Y"}, Vector=r.n("TexCoord", 3), Scale=900.0), .10, .0002); out = []
    for s in (1, -1):
        pts = []
        for i in range(33): a = 2 * math.pi * i / 32; k = (1 - math.cos(a)) / 2; pts.append(((s * L * k, .0012 * s * k, .0022 + H * math.sin(a) * (.3 + .7 * k) * .5 + H * .55 * k), (math.sin(.2 * math.sin(a)) * .3, 1, .10 * math.sin(2 * a))))
        out.append(obj("loop", ribbon(pts, w), r.m, smooth=True))
    for a0, l in tails:
        d = Vector((math.cos(math.radians(a0)), math.sin(math.radians(a0)), 0)); sd = d.cross(Vector((0, 0, 1))); out.append(obj("tail", ribbon([(d * l * i / 14 + Vector((0, 0, .0016 - fall * l * (i / 14) ** 1.3 + .0008 * math.sin(i * .8))), sd + Vector((0, 0, .15 * math.sin(i * .6)))) for i in range(15)], w * .9), r.m, smooth=True))
    out.append(obj("knot", slab(w * .85, w * 1.12, .0044, .0016, 3), r.m, (0, 0, .0004), smooth=True))
    for o in out[:-1]: q = o.modifiers.new("thick", "SOLIDIFY"); q.thickness = .0003; q.offset = 0; baked(o)
    return group("tie", *out), r.m
def corn(kind):
    """A popped kernel."""
    g = random.Random(kind); import bmesh; b = bmesh.new(); n = 7
    for i in range(n):
        a, e = g.uniform(0, 6.28), g.uniform(-.7, 1); r = g.uniform(.0036, .0050); p = Vector((math.cos(a) * math.sqrt(1 - min(1, e * e)), math.sin(a) * math.sqrt(1 - min(1, e * e)), e)) * g.uniform(.0030, .0046); q = bmesh.ops.create_icosphere(b, subdivisions=3, radius=r)
        for v in q["verts"]: v.co += p
    m = bpy.data.meshes.new("corn"); b.to_mesh(m); b.free(); o = obj("corn", m); d = o.modifiers.new("one", "REMESH"); d.mode = "VOXEL"; d.voxel_size = .00062; s = o.modifiers.new("soft", "SMOOTH"); s.iterations = 4; s.factor = .5; baked(o); m = o.data; bpy.data.objects.remove(o)
    p = Mat("popcorn", Roughness=.75, Subsurface_Weight=.25, Subsurface_Radius=(.004, .003, .0015)); x = p.n("TexNoise", Vector=p.n("TexCoord", 3), Scale=210.0, Detail=3.0); p.set(p.b, "Base_Color", p.ramp(x, (.30, (.80, .47, .10)), (.42, (.90, .76, .44)), (.55, (.92, .88, .76)))); p.bump(p.n("TexNoise", Vector=p.n("TexCoord", 3), Scale=420.0, Detail=3.0), .5, .0007); m.materials.clear(); m.materials.append(p.m); m.polygons.foreach_set("use_smooth", [True] * len(m.polygons)); return m
def choc(r=.0185, h=.0062, seed=1):
    """A biscuit with pieces of chocolate."""
    g = random.Random(seed); d = Mat("biscuit", Roughness=.8); n = d.n("TexNoise", Vector=d.n("TexCoord", 3), Scale=260.0, Detail=5.0); d.set(d.b, "Base_Color", d.ramp(n, (.3, (.36, .17, .055)), (.7, (.60, .34, .13)))); d.bump(n, .7, .0012); c = paint("chips", (.045, .016, .008), .35)
    out = [obj("biscuit", lathe([(0, 0), (r * .92, 0), (r, h * .3), (r * .97, h * .6), (r * .8, h * .93), (r * .4, h), (0, h * .98)], 56), d.m)]
    for i in range(11): a, k = g.uniform(0, 6.28), math.sqrt(g.random()) * .80; out.append(obj("chip", slab(.0036, .0030, .0024, .0008, 2), c, (r * k * math.cos(a), r * k * math.sin(a), h * (.93 - .22 * k ** 4) - .0010), (g.uniform(-.3, .3), g.uniform(-.3, .3), a)))
    return group("choc", *out)

# MARK: the shots
class Craft(Shot):
    GROUPS = ("steady",); LONG = {**{n: q["long"] * BEAT for n, q in SHOTS.items()}, "all": 2.5, "card": 5.0}
    def __init__(self, name):
        self.name = name; s = self.s = clean(); self.boxes = {}; self.moving = []; self.tree = []; c, self.turn, w0, up0, w1, up1 = LOOK[name]; ground(c); bars(); w = s.world.node_tree.nodes["Background"]; w.inputs[0].default_value = (1, .96, .90, 1); w.inputs[1].default_value = .42
        light("AREA", (-1.1, -.65, 1.15), (0, 0, 0), 11, (.95, .97, 1), 1.0); l = bpy.data.lights.new("sun", "SUN"); l.energy = 3.3; l.angle = .03; l.color = (1, .89, .74); o = link(bpy.data.objects.new("sun", l)); o.rotation_euler = Vector((60, 24, -58)).to_track_quat("-Z", "Y").to_euler()
        self.cam((0, -1, 1), (0, 0, 0), 60, 7, (0, 0, 0)); self.gifts = []; self.beads = []; self.ribbons = []; self.sheet = None
        if name in SHOTS: self.single(name)
        else: getattr(self, name)()
        bpy.context.view_layer.update()
    def see(self, wide, steep, to, low=.60, f=7):
        """The camera so that `wide` millimetres fill the picture, looking down that steeply; what it looks at is at `low` of the height."""
        c = self.c.data; d = wide * .001 * c.lens / (36 * 1080 / 1920); a = math.radians(steep); to = Vector(to); at = to + Vector((0, -math.cos(a), math.sin(a))) * d; self.c.location = at; self.c.rotation_euler = (to - at).to_track_quat("-Z", "Y").to_euler(); c.shift_y = low - .5; c.dof.focus_distance = d; c.dof.aperture_fstop = f
    def make(self, n):
        b = self.boxes[n] = Net(work + "/mesh", n); lines(b); b.finish(); lo, hi = b.bounds(); b.hi = float(hi[2]) * .001; b.centre = [0, 0, 0]; return b
    def single(self, n):
        P = SHOTS[n]; b = self.b = self.make(n); self.move(*[p["o"] for p in b.parts])
        # the sheet around it: A4, and what is left of it goes away
        lay = lambda i, n: Polygon([b.flat(i)(q) for q in n.exterior.coords], [[b.flat(i)(q) for q in r.coords] for r in n.interiors]); nets = [lay(i, b.net(i)) for i in range(len(b.parts))]; nets = unary_union(nets); x0, y0, x1, y1 = nets.bounds; cx, cy = (x0 + x1) / 2, (y0 + y1) / 2; W, H = (210, 297) if x1 - x0 <= 202 else (297, 210); page = rect(cx - W / 2, cy - H / 2, cx + W / 2, cy + H / 2); assert page.buffer(-4).contains(nets); self.middle = (cx, cy)
        white = paint("sheet", tuple(x ** 2.2 for x in b.d["inside"]), .62); v, f = flat(page.difference(nets.buffer(.10, join_style="mitre")), 0, b.t * .001); rest = obj("left over", mesh("left over", v, f), white); ink = paint("line", (.045, .048, .06), .8); out = [rest]
        for g in ([nets] if nets.geom_type == "Polygon" else nets.geoms):
            for r in [g.exterior, *g.interiors]: c = Cut([Vector((x * .001, y * .001, .00002)) for x, y in r.coords], .0009); c.o.data.materials.clear(); c.o.data.materials.append(ink); out.append(c.o)
        self.sheet = group("sheet", *out); self.move(self.sheet)
        if "cut" in P: # both pieces are cut round, one after the other
            self.cuts = []
            for g in (nets.geoms if nets.geom_type != "Polygon" else [nets]): self.cuts.append(Cut([Vector((x * .001, y * .001, .00006)) for x, y in g.exterior.coords], .0011))
            self.cuts.sort(key=lambda c: -c.way[0].y); self.knife = knife(); self.move(self.knife, *[c.o for c in self.cuts])
        # glue on the tabs, on the side that goes against the wall
        flaps = [(i, j) for i, p in enumerate(b.d["pieces"]) for j, q in enumerate(p["panels"]) if q["part"] == "glue"]; gl = paint("glue", (.93, .95, .97), .12, Coat_Weight=1.0, Subsurface_Weight=.2, Subsurface_Radius=(.002, .002, .002))
        when = {"gift": lambda i, j: P["glue"], "popcorn": lambda i, j: P["glue"], "pillow": lambda i, j: P["glue"] if j == 126 else None, "cracker": lambda i, j: P["glue"], "milk": lambda i, j: P["glue"] if j == 4 else None, "house": lambda i, j: P["glue"] if j in flapsof[0] else P["roof"]}.get(n)
        flapsof = [[j for _, j in flaps[:0]]]
        if n == "house": # those of the walls fold first, the two under the roof later
            q = b.d["pieces"][0]["panels"]; low = lambda j: max(max(v[1] for v in q[j]["poly"]) - min(v[1] for v in q[j]["poly"]), max(v[0] for v in q[j]["poly"]) - min(v[0] for v in q[j]["poly"])); upright = [j for _, j in flaps if abs(np.dot(np.array(b.d["frames"][-1][0][j][3]), (1, 0, 0))) > .95]; flapsof[0] = upright
        for i, j in flaps if when else []:
            w = when(i, j)
            if not w: continue
            q = b.d["pieces"][i]["panels"][j]; u, v = (np.array(x) for x in q["hinge"]); c = np.mean(q["poly"], 0); l = np.linalg.norm(v - u); e = (v - u) / l; m = np.array([-e[1], e[0]]); m = m if m @ (c - u) > 0 else -m; high = max((np.array(x) - u) @ m for x in q["poly"]); y = high * .48; side = [(np.array(x) - u) @ e for x in q["poly"] if (np.array(x) - u) @ m > high * .5]; a0, a1 = min(side) + 2.4, max(side) - 2.4
            if a1 - a0 < 5: continue
            k = max(12, int((a1 - a0) / 1.1)); r = min(.8, high * .10); way = [(*(u + e * (a0 + (a1 - a0) * z / k) + m * (y + high * .15 * math.sin(z * 1.15))) * .001, (q["layer"] * b.t - b.t - r * .55) * .001) for z in range(k + 1)]; o = obj("glue", mesh("glue", [], []), gl); self.beads.append((o, i, j, way, r * .001, w)); self.move(o)
        self.put(n)
    def put(self, n):
        """What goes in, and the ribbons."""
        P = SHOTS[n]; b = self.b; g = random.Random(3)
        if n == "gift": o = Table.goods(self, "gift"); self.gifts = [(o, Matrix.Translation((0, 0, .0006)), P["goods"], .085, (0, 0))]
        if n == "pillow":
            foil = paint("gold foil", (.95, .62, .26), .26, Metallic=1.0); foil2 = Mat("wrapper", Roughness=.55); im = Image.new("RGB", (440, 620), (228, 92, 104)); q = ImageDraw.Draw(im); q.rectangle((22, 22, 417, 597), outline=(255, 244, 230), width=5); a, s = ImageFont.truetype(FONT, 150), ImageFont.truetype(FONT, 58)
            for t, y, ft in (("dark", 170, a), ("70 %", 330, a), ("sea salt", 512, s)): q.text((220 - q.textlength(t, font=ft) / 2, y), t, font=ft, fill=(255, 244, 230))
            foil2.set(foil2.b, "Base_Color", foil2.n("TexImage", 0, {"image": texture("wrapper", im)}, Vector=foil2.n("UVMap"))); m = slab(.0405, .050, .0082, .0016, 3); m.uv_layers.new(name="UVMap").data.foreach_set("uv", np.array([(m.vertices[i].co.x / .0405 + .5, m.vertices[i].co.y / .050 + .5) for f in m.polygons for i in f.vertices], np.float32).ravel())
            o = group("bar", obj("wrapper", m, foil2.m, smooth=True), obj("foil", slab(.0395, .060, .0074, .0018, 3), foil, (0, 0, .0004), smooth=True)); self.gifts = [(o, Matrix.Translation((0, 0, .0062)), P["goods"], 0, (0, -.19))]
        if n == "popcorn": # each one falls straight down onto those that are there: how high they reach is kept for every half millimetre
            kinds = [corn(k) for k in range(5)]; pts = [np.array([q.co for q in m.vertices]) * 1000 for m in kinds]; w0, w1, h, c = 23.0, 36.0, 72.0, .5; N = 180; top = np.full((N, N), .3); there = []; q = np.random.default_rng(5); from scipy.ndimage import maximum_filter
            while len(there) < 130:
                best = None
                for _ in range(70):
                    k = int(q.integers(5)); T = Matrix.Rotation(q.uniform(0, 6.28), 4, "Z") @ Matrix.Rotation(q.uniform(0, 6.28), 4, "X"); v = pts[k] @ np.array(T.to_3x3()).T; x, y = q.uniform(-31, 31, 2); a = np.floor((v[:, 0] + x) / c).astype(int) + N // 2; b_ = np.floor((v[:, 1] + y) / c).astype(int) + N // 2
                    if min(a.min(), b_.min()) < 1 or max(a.max(), b_.max()) > N - 2: continue
                    z = float(np.max(top[a, b_] - v[:, 2])) + .15; u = v + (x, y, z); lim = w0 + (w1 - w0) * np.clip(u[:, 2] / h, 0, 1) - .8
                    if np.any((np.abs(u[:, :2]).max(1) > lim) & (u[:, 2] < h + 1)) or z > 73 + 15 * (1 - (x * x + y * y) / 800): continue
                    if best is None or z < best[0]: best = z, x, y, k, T, a, b_, u
                if best is None: break
                z, x, y, k, T, a, b_, u = best; new = np.zeros((N, N)); np.maximum.at(new, (a, b_), u[:, 2]); top = np.maximum(top, maximum_filter(new, 3)); there.append((x, y, z, k, T))
            for i, (x, y, z, k, T) in enumerate(there): o = bpy.data.objects.new("corn", kinds[k]); link(o); self.gifts.append((o, Matrix.Translation((x * .001, y * .001, z * .001)) @ T, P["goods"] + 1.15 * (i / len(there)) ** .8, .20, (0, 0)))
            print("popcorn", len(there))
        if n == "pyramid": o = macaron((.86, .34, .40), .0172); self.gifts = [(o, Matrix.Translation((0, 0, .0006)), P["goods"], .11, (0, 0))]
        if n == "cracker":
            foil = Mat("gold foil", Base_Color=(.95, .62, .26, 1), Metallic=1.0, Roughness=.24); foil.bump(foil.n("TexVoronoi", Vector=foil.n("TexCoord", 3), Scale=260.0), .8, .0012); r = .0140
            for k in range(3): m = lathe([(0, -r)] + [(r * math.sin(a), -r * math.cos(a)) for a in [math.pi * i / 26 for i in range(1, 26)]] + [(0, r)], 48); self.gifts.append((obj("ball", m, foil.m), Matrix.Translation(((.031, 0, -.031)[k], 0, r + .0005)), P["goods"] + .22 * k, -r, (-.168 - (.031, 0, -.031)[k], 0)))
        if n == "milk":
            for k in range(3): self.gifts.append((choc(seed=k), Matrix.Translation((.002 * (k - 1), .0015 * (1 - k), .0022 + .0083 * k)) @ Matrix.Rotation(k * 1.3, 4, "Z"), P["goods"] + .13 * k, .16, (0, 0)))
        if n == "house":
            q = cookies(); pick = [q[2], q[3], q[0]]; [([bpy.data.objects.remove(c) for c in o.children_recursive], bpy.data.objects.remove(o)) for o in q if o not in pick]
            for k, o in enumerate(pick): self.gifts.append((o, Matrix.Translation((0, 0, .0010 + .0066 * k)) @ Matrix.Rotation((.3, 1.7, 2.6)[k], 4, "Z") @ Matrix.Scale(.56, 4), P["goods"] + .15 * k, .14, (0, 0)))
        for o, *_ in self.gifts: self.move(o)
        red, gold, white, sea = (.62, .03, .06), (.86, .50, .10), (.88, .86, .82), (.02, .22, .24)
        def ring_(pts, r, mat): return obj("twine", tube(pts, r, 10, close=True), mat)
        if n == "pillow":
            v = np.concatenate([b.pose(i, 1) for i in range(1)]); j = b.parts[0]["P"][:, 0].astype(int); face = np.array([q["part"] == "face" for q in b.d["pieces"][0]["panels"]]); v = v[face[j]]; hull = shapely.MultiPoint([(x, z) for x, _, z in v]).convex_hull.buffer(.75); way = list(hull.exterior.coords)[:-1]; sm = [(x * .001, z * .001) for x, z in shapely.get_coordinates(shapely.segmentize(hull.exterior, 2.0))[:-1]]; top, rm = tie(gold, .022, .011, .0085, ((-64, .025), (-119, .028)), -.05); k = len(sm); w = .0045
            band = obj("band", mesh("band", [(x, y, max(-.00045, z)) for x, z in sm for y in (-w, w)], [(2 * i, 2 * ((i + 1) % k), 2 * ((i + 1) % k) + 1, 2 * i + 1) for i in range(k)]), rm, smooth=True); hi = max(z for _, z in sm); self.ribbons = [(band, Matrix(), P["tie"], 1), (top, Matrix.Translation((0, 0, hi + .0002)), P["tie"] + .10, 0)]
        if n == "pyramid":
            top, rm = tie(gold, .016, .009, .0062, ((-52, .024), (-128, .026)), .75); up = Vector((0, 0, b.hi + .0026))
            for j, p in enumerate(b.d["pieces"][0]["panels"]): # it goes through the holes of the four walls
                if not p["holes"]: continue
                F = b.panel(0, j, 1); h = F @ Vector((*(np.mean(p["holes"][0], 0) * .001), 0)); out = -Vector((F[0][2], F[1][2], F[2][2])); self.ribbons.append((obj("thread", tube([h - out * .0012, h + out * .0008, h.lerp(up, .3) + out * .0019, h.lerp(up, .7) + out * .0016, up], .0009, 8), rm), Matrix(), P["tie"] + .12, 2))
            self.ribbons.append((top, Matrix.Translation((0, 0, b.hi + .0016)), P["tie"], 0))
        if n == "cracker":
            x = self.neck()
            for k, s in enumerate((-1, 1)):
                top, rm = tie(red, .014, .008, .0050, ((-20, .017), (200, .018)), -.55); hull, high = self.round_(s * x[0] * 1000, 1.3); way = [(s * x[0], y * .001, z * .001) for y, z in hull]; self.ribbons += [(ring_(way, .0010, rm), Matrix(), P["tie"] + .22 * k, 2), (top, Matrix.Translation((s * x[0], 0, high * .001 + .0012)) @ Matrix.Rotation(math.pi / 2, 4, "Z"), P["tie"] + .22 * k + .04, 0)]
        if n == "milk":
            q = b.d["pieces"][0]["panels"]; hole = next(j for j, p in enumerate(q) if p["holes"]); c = np.mean(q[hole]["holes"][0], 0); F = b.panel(0, hole, 1); at = F @ Vector((c[0] * .001, c[1] * .001, 0)); print("hole", [round(x * 1000, 1) for x in at]); top, rm = tie(red, .017, .009, .0068, ((-58, .021), (-122, .023)), -.95); self.ribbons = [(top, Matrix.Translation((at.x, -.0016, at.z)) @ Matrix.Rotation(math.pi / 2, 4, "X"), P["tie"], 0)]
        for o, *_ in self.ribbons: self.move(o)
    def round_(self, x, near):
        """The way a string takes round the closed box at `x`: it lies on the corners and touches nothing."""
        v = self.b.pose(0, 1); pts = []
        for e in self.b.parts[0]["m"].edges:
            a, c = (v[i] for i in e.vertices); lo, hi = sorted((a[0], c[0]))
            if hi < x - near or lo > x + near: continue
            for w in np.linspace(max(lo, x - near), min(hi, x + near), 3): k = 0 if hi - lo < 1e-6 else (w - a[0]) / (c[0] - a[0]); pts.append(tuple((a + (c - a) * k)[1:]))
        g = shapely.segmentize(shapely.MultiPoint(pts).convex_hull.buffer(1.12).exterior, .9); return list(g.coords)[:-1], max(q[1] for q in g.coords)
    def neck(self):
        """Where the ends of the sweet are thinnest: how far out, how high."""
        v = self.b.pose(0, 1) * .001; j = self.b.parts[0]["P"][:, 0].astype(int); mid = (v[:, 2].max() + v[:, 2].min()) / 2; r = np.hypot(v[:, 1], v[:, 2] - mid); i = np.argmin(np.where(v[:, 0] > 0, r, 9)); print("neck", v[i] * 1000, "thick", r[i] * 1000); return float(v[i][0]), float(mid)
    def way(self, u):
        """How far it is folded."""
        K = SHOTS[self.name]["fold"]
        for (a, x), (b, y) in zip(K, K[1:]):
            if u < b: return x + (y - x) * ease(part(u, a, b))
        return K[-1][1]
    def pose(self, u):
        if self.name not in SHOTS: return
        P = SHOTS[self.name]; b = self.b; t = self.way(u); a, e = P.get("zoom", (P["waste"] + .1, P["long"] * BEAT * .74)); near = ease(part(u, a, e))
        M = Matrix.Translation((0, 0, b.t * .001 + .00005)) @ Matrix.Rotation(math.radians(self.turn * (.30 + .70 * near)), 4, "Z") # it is turned a little while it is worked on
        for i, p in enumerate(b.parts): b.pose(i, t); p["o"].matrix_world = M
        g = part(u, P["waste"], P["waste"] + .42) ** 1.6; self.sheet.matrix_world = Matrix.Translation((.62 * g, .04 * g, .0004 * (g > 0) + .045 * min(1, g * 9))) @ Matrix.Rotation(math.radians(-7 * min(1, g * 6)), 4, "Y") @ M
        for o in self.sheet.children: o.hide_render = g >= 1
        if "cut" in P: # the knife comes in on the last quarter of the way round
            a, e = P["cut"]; k = .58 + .42 * ease(part(u, a, e)); n = len(self.cuts); q = min(n - 1, int(k * n)); x = min(1, k * n - q) if k < 1 else 1; lift = part(u, e, e + .30)
            for i, c in enumerate(self.cuts): c.to(1 if i < q else x if i == q else 0); c.o.matrix_world = M; c.o.hide_render = u >= P["waste"]
            p, _ = self.cuts[q].at(x); s = c_ = 0
            for j in range(-6, 7): d = self.cuts[q].at(min(1, max(0, x + j * .012)))[1]; c_ += d.x; s += d.y
            self.knife.matrix_world = M @ Matrix.Translation(p + Vector((0, 0, -.0002 + .20 * lift ** 1.5))) @ Matrix.Rotation(math.atan2(s, c_), 4, "Z") @ Matrix.Rotation(math.radians(28), 4, "X") @ Matrix.Rotation(math.radians(-38), 4, "Y") @ Matrix.Rotation(math.pi, 4, "Z")
            for o in self.knife.children: o.hide_render = lift >= 1
        for o, i, j, way, r, (a, e, z) in self.beads:
            k = part(u, a, e); o.hide_render = k <= .04 or u >= z
            if o.hide_render: continue
            n = max(2, int(round(k * (len(way) - 1))) + 1); m = tube(way[:n], lambda q, n=n: r * min(1, .35 + 4 * min(q, 1 - q)), 8, "glue"); old = o.data; m.materials.append(old.materials[0]); o.data = m; bpy.data.meshes.remove(old); o.matrix_world = M @ b.panel(i, j, t)
        base = M @ self.root(t)
        for o, at, a, h, (dx, dy) in self.gifts:
            hide = u < a; q = Matrix()
            if h > 0: # falls, and hops once, a little
                z = FALL(u, a, h); hit = a + math.sqrt(h / 4.9)
                if z < 0: v = u - hit; T = .11; z = .0035 * math.sin(math.pi * v / T) if v < T and self.name != "popcorn" else 0
                q = Matrix.Translation((0, 0, z))
            else:
                k = 1 - (1 - part(u, a, a + .55)) ** 1.7; q = Matrix.Translation((dx * (1 - k), dy * (1 - k), 0))
                if h < 0: at = at @ Matrix.Rotation(dx * (1 - k) / -h, 4, "Y") # rolls
            o.matrix_world = base @ q @ at
            for c in [o] + o.children_recursive: c.hide_render = hide
        for o, at, a, how in self.ribbons:
            k = 1 - (1 - part(u, a, a + .16)) ** 2; hide = u < a; s = 1 + (.10 if how == 1 else .0) * (1 - k); o.matrix_world = M @ (Matrix.Diagonal((s, 1, 1, 1)) if how == 1 else Matrix()) @ at @ (Matrix() if how else Matrix.Translation((0, 0, .014 * (1 - k))))
            for c in [o] + o.children_recursive: c.hide_render = hide
        _, _, w0, up0, w1, up1 = LOOK[self.name]; k = near; a, e, wide = P.get("closer", (0, 1, w0)); w0 += (wide - w0) * ease(part(u, a, e)); m = M @ Vector((self.middle[0] * .001, self.middle[1] * .001, 0)); to = m.lerp(Vector((0, 0, b.hi * .45)), k); w = w0 * (w1 / w0) ** k; a, e, x, y = P.get("aside", (0, 9, 0, 1)); q = ease(part(u, a, a + .6)) * (1 - ease(part(u, e, e + .5))); to.x -= x * .001 * q; w *= 1 + (y - 1) * q; self.see(w, up0 + (up1 - up0) * k, to)
    def root(self, t):
        """Where the bottom of the box has gone."""
        b = self.b; i = b.parts[0]["root"]
        if self.name != "milk": return Matrix() if self.name != "pillow" else Matrix()
        return Matrix()
    def everyone(self, places):
        for n, (at, turn) in places.items(): # each box as it was at the end of its own picture
            self.name = n; self.turn = turn; before = set(bpy.data.objects); self.gifts, self.beads, self.ribbons = [], [], []; self.single(n); self.pose(SHOTS[n]["long"] * BEAT); T = Matrix.Translation(at)
            for o in set(bpy.data.objects) - before:
                if o.hide_render: bpy.data.objects.remove(o)
                else:
                    o["of"] = n
                    if o.parent is None: o.matrix_world = T @ o.matrix_world
        self.beads = []; self.sheet = None; self.moving = []
    ROW = {"milk": ((-.088, .122, 0), 24), "house": ((.000, .132, 0), -24), "popcorn": ((.090, .108, 0), -16), "pyramid": ((-.106, .012, 0), 14), "gift": ((-.012, .030, 0), -14), "pillow": ((.100, -.006, 0), -30), "cracker": ((-.034, -.082, 0), 9)}
    FLAT = {"house": ((-.092, .022, 0), 28), "popcorn": ((.094, .046, 0), -20), "pyramid": ((-.078, -.050, 0), 20), "pillow": ((.084, -.060, 0), 6), "cracker": ((-.072, -.150, 0), 62), "gift": ((.094, -.176, 0), 64)}
    def all(self): self.everyone(self.ROW); self.name = "all"; self.see(318, 36, (0, .02, .02), .60, 9)
    def card(self):
        """The phone lies between the boxes, seen from above. Its page is put in later, as sharp as it is."""
        from bpy_extras.object_utils import world_to_camera_view as seen
        self.everyone(self.FLAT); self.name = "card"; p = phone(work + "/store.png"); p.matrix_world = Matrix.Translation((0, 0, .0004)); self.see(130, 78, (0, .004, .006), .625, 11); bpy.context.view_layer.update(); o = next(c for c in p.children if c.name.startswith("screen")); v = [q.co for q in o.data.vertices]; x, y, z = max(q.x for q in v), max(q.y for q in v), v[0].z
        m = o.data.materials[0].node_tree.nodes["Principled BSDF"]; [o.data.materials[0].node_tree.links.remove(l) for l in list(m.inputs["Emission Color"].links)]; m.inputs["Emission Strength"].default_value = 0
        json.dump([(q.x, 1 - q.y) for q in (seen(self.s, self.c, o.matrix_world @ Vector(k)) for k in ((-x, y, z), (x, y, z), (x, -y, z), (-x, -y, z)))], open(work + "/screen.json", "w"))
    def check(self, step=.05):
        """Does anything pass through something else, at any time, or into the table?"""
        from mathutils.bvhtree import BVHTree
        def tree(objs, near=0):
            v, f, low = [], [], 9
            for o in objs:
                if o.type != "MESH" or o.hide_render: continue
                b = len(v); w = [o.matrix_world @ q.co for q in o.data.vertices]; v += w; low = min([low] + [q.z for q in w]); f += [[b + i for i in p.vertices] for p in o.data.polygons if p.area > 1e-10]
            return (BVHTree.FromPolygons(v, f), low) if f else None
        if self.name not in SHOTS:
            tops = {n: [o for o in bpy.data.objects if o.get("of") == n] for n in ORDER}; t = {n: tree(q) for n, q in tops.items() if q}; t["phone"] = tree([o for o in bpy.data.objects if o.parent and o.parent.name.startswith("phone")]); t = {k: q for k, q in t.items() if q}; print(self.name, "standing in each other:", [(a, b) for i, (a, x) in enumerate(t.items()) for b, y in list(t.items())[:i] if x[0].overlap(y[0])], "boxes", len(t), flush=True); return
        bad = {}; u = 0; long = self.LONG[self.name]
        while u < long:
            self.pose(u); bpy.context.view_layer.update(); box = [("box", tree([p["o"]])) for p in self.b.parts]; goods = [(f"goods{k}", tree([q[0]] + q[0].children_recursive)) for k, q in enumerate(self.gifts)]; rib = [(f"ribbon{k}", tree([q[0]] + q[0].children_recursive)) for k, q in enumerate(self.ribbons)]; rest = [("sheet", tree(self.sheet.children))] if u > SHOTS[self.name]["waste"] + .06 else []
            pairs = [(a, b) for a in goods + rib + rest for b in box] + [(a, b) for i, a in enumerate(goods) for b in goods[:i]] + [(a, b) for a in rib for b in goods]
            for (a, x), (b, y) in pairs:
                if x and y:
                    h = x[0].overlap(y[0])
                    if h: k = (a, b); q = bad.setdefault(k, [u, u, 0]); q[1] = u; q[2] = max(q[2], len(h))
            for a, x in box + goods + rib:
                if x and x[1] < -.0002: q = bad.setdefault((a, "table"), [u, u, 0]); q[1] = u; q[2] = max(q[2], round(-x[1] * 1000, 2))
            u += step
        print(self.name, "passes through:", len(bad), [(k, [round(x, 2) for x in v]) for k, v in sorted(bad.items(), key=lambda q: -q[1][2])][:9], flush=True)
def frames(s, shot, scale, spp, first, step):
    """Every picture as a whole, since the camera moves."""
    if os.environ.get("THREADS"): s.s.render.threads_mode = "FIXED"; s.s.render.threads = int(os.environ["THREADS"])
    os.makedirs(f"{work}/{shot}", exist_ok=True); c = s.s.cycles; c.max_bounces = 3; c.diffuse_bounces = c.glossy_bounces = 2; c.adaptive_threshold = .02 if shot not in SHOTS else .15; c.adaptive_min_samples = 0 if shot not in SHOTS else 4; c.denoising_prefilter = "ACCURATE" if shot not in SHOTS else "FAST"; all_ = sorted({drawn(shot, f) for f in range(int(s.LONG[shot] * FPS + .5))})
    for f in all_[first::step]:
        out = f"{work}/{shot}/{f:03d}.exr"
        if os.path.exists(out): continue
        c.seed = f; s.blur(f / FPS); tmp = f"{work}/{shot}/tmp{first}.exr"; go(s.s, tmp, scale, spp); os.replace(tmp, out)
if __name__ == "__main__":
    if sys.argv[3] == "frames": shot, _, scale, spp, first, step = sys.argv[2:8]; frames(Craft(shot), shot, float(scale), int(spp), int(first), int(step))
    else: run(Craft)
