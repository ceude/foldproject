"""The shots of the New Year film: what stands where, what moves, and from where it is seen. shots.py <work folder> <shot> <what> <scale> <samples> …
  plate: the still picture, the light of each kind of lamp by itself        empty: the same without tree and boxes on the move
  frames <first> <step>: what moves, to be laid over the plate               pane: which part is the window
  look <seconds> …: quick pictures to look at                                check [step]: does anything pass through something else"""
from room import *
FPS = 30
soft = lambda x: (lambda x: x * x * (3 - 2 * x))(min(1, max(0, x))); part = lambda t, a, b: min(1, max(0, (t - a) / (b - a)))
# where the boxes stand under the tree in the end
HOME = {"pyramid": ((-.300, -.640, 0), 24), "cookies": ((.055, -.545, 0), -14), "candle": ((.236, -.560, 0), 8), "car": ((-.160, -.505, 0), 16), "hex": ((-.070, -.735, 0), 4), "drawer": ((.128, -.775, 0), 22), "cracker": ((-.225, -.880, 0), -14), "chest": ((.315, -.835, 0), -20), "ring": ((.015, -.930, 0), -6)}
STAGE = Vector((0, -.80, 0))
class Shot:
    def __init__(self, name):
        self.name = name; s = self.s = clean(); self.boxes = {}; self.moving = []; self.room = []
        room(s); chair(); light("AREA", (1.9, -1.7, 1.9), (0, -.3, .3), 17, (1, .77, .54), .55); light("AREA", (-1.5, -2.3, 1.7), (0, -.6, .05), 15, (1, .88, .74), .8); light("AREA", (LX, .85, 1.5), (LX + .5, -1, .2), 3.0, (.45, .62, 1), .8, "window")
        a = set(bpy.data.objects); tree(groups=GROUPS); self.tree = [o for o in bpy.data.objects if o not in a and o.type == "MESH"]; getattr(self, name)()
        for o in bpy.data.objects: # everything else is the steady light
            if not o.lightgroup: o.lightgroup = "steady"
        s.world.lightgroup = "steady"
        try: bpy.context.view_layer.lightgroups.add(name="steady")
        except Exception: pass
    def box(self, n, home=True):
        b = self.boxes[n] = Box(work + "/mesh", n); b.finish(); lo, hi = b.bounds(); b.size = (hi - lo) * .001
        if home: b.place(*HOME[n])
        return b
    def move(self, *objects):
        for o in objects: self.moving += [o] + [c for c in o.children_recursive]
    def cam(self, at, to, lens, fstop, focus, shift=(0, 0)): self.c = camera(self.s, at, to, lens, fstop, focus, shift)
    def wide(self): self.cam((.03, -2.15, .86), (.0, 0, .385), 32, 2.8, (0, -.76, .05))
    # the presents, before
    def hook(self):
        car((-.25, -.80, 0), 40, .16); plate((-.02, -.72, 0), .115); q = cookies()
        for o, p, a in zip(q, [(-.055, -.735, .0085), (.015, -.76, .0085), (.025, -.68, .0085), (-.03, -.71, .0172)], (.3, 1.2, -.5, .1)): o.location = p; o.rotation_euler = (0, 0, a)
        candle((.19, -.84, 0), .040, .092); mug((-.18, -.55, 0), -30); book((.27, -.60, 0), 18); self.wide()
    # a box for the car, then a house for the gingerbread, a star for the candle: folded around what goes in, closed, and pushed under the tree
    def near(self, lens=46, up=.47, back=.80, to=.125, f=2.2, focus=(0, -.02, .03)): self.cam(STAGE + Vector((.03, -back, up)), STAGE + Vector((0, .02, to)), lens, f, STAGE + Vector(focus))
    def car(self): self.b = self.box("car", False); self.gift = car((0, 0, 0), 90, .118); self.move(self.gift, *[p["o"] for p in self.b.parts]); self.turn = -16; self.near()
    def cookies(self):
        self.box("car"); self.b = self.box("cookies", False); self.gift = top = bpy.data.objects.new("stack", None); link(top); q = cookies() + cookies()
        for k, o in enumerate(q[:6]): o.parent = top; o.location = (R.uniform(-.004, .004), R.uniform(-.004, .004), .0002 + k * .0111); o.rotation_euler = (0, 0, R.uniform(-.5, .5) + (0, .4, 0, .2, 1.2, 0)[k])
        for o in q[6:]: [bpy.data.objects.remove(c) for c in o.children_recursive]; bpy.data.objects.remove(o)
        self.move(top, *[p["o"] for p in self.b.parts]); self.turn = 24; self.near(37)
    def candle(self): self.box("car"); self.box("cookies"); self.b = self.box("candle", False); self.gift = candle((0, 0, 0)); self.move(self.gift, *[p["o"] for p in self.b.parts]); self.turn = 6; self.near(39)
    # the others are pushed under the tree, one after the other
    LATE = ["pyramid", "hex", "drawer", "cracker", "chest"]; BEAT = [.12, .54, .96, 1.38, 1.80]; FROM = {"pyramid": -.42, "hex": -.02, "drawer": .22, "cracker": -.36, "chest": .46}
    def rest(self):
        for n in ("car", "cookies", "candle"): self.box(n)
        for n in self.LATE: b = self.box(n); self.move(*[p["o"] for p in b.parts])
        self.cam((.05, -1.85, .76), (.01, -.66, .150), 32, 2.0, (0, -.72, .05))
    # the smallest one
    def ring(self):
        for n in ("car", "cookies", "candle", *self.LATE): self.box(n)
        self.b = self.box("ring", False); self.at = Vector(HOME["ring"][0]); self.gift = top = bpy.data.objects.new("inside", None); link(top)
        q = self.b.parts[1]; f = np.array(self.b.d["frames"][-1][1][0]); h = [(f[0] + f[1] * x + f[2] * y - np.array(self.b.bounds()).mean(0) * (1, 1, 0)) * .001 for x, y in self.b.d["pieces"][1]["panels"][0]["poly"]]; m = (0, 0)
        v = Mat("velvet", Base_Color=(.75, .66, .56, 1), Roughness=.95, Sheen_Weight=.6); c = cushion([((x - m[0]) * .60 + m[0], (y - m[1]) * .60 + m[1]) for x, y, z in h], .017, v.m); c.location = (0, 0, .0085); c.parent = top
        r = ring((0, -.001, .0195)); r.parent = top; r.rotation_euler = (math.radians(-14), 0, math.radians(14)); self.move(top, *[p["o"] for p in self.b.parts]); self.turn = -6; a = self.at; self.cam(a + Vector((.03, -.36, .30)), a + Vector((0, .012, .040)), 62, 4.0, a + Vector((0, -.004, .030)))
    # midnight: all of them, and the smallest stands open and empty
    def midnight(self):
        for n in ("car", "cookies", "candle", *self.LATE): self.box(n)
        b = self.box("ring"); M = b.parts[0]["o"].matrix_world.copy(); up = Matrix.Translation((.082, -.020, 0)) @ Matrix.Translation(HOME["ring"][0]) @ Matrix.Rotation(math.radians(-32), 4, "Z") @ Matrix.Rotation(math.pi, 4, "X") @ Matrix.Translation((-b.centre[0] * .001, -b.centre[1] * .001, -b.size[2] - b.centre[2] * .001))
        for k in (2, 3): b.parts[k]["o"].matrix_world = up
        self.wide()
    # behind the last words: the smallest box in front, everything else is only light
    def card(self):
        for n in ("car", "cookies", "candle", *self.LATE, "ring"): self.box(n)
        a = Vector(HOME["ring"][0]); self.cam(a + Vector((.035, -.44, .125)), a + Vector((-.005, .3, .135)), 38, .9, a + Vector((0, -.02, .02)))
    ROUND = {"candle": .48, "ring": .48} # when the strip has become the wall
    def pose(self, t):
        """Everything that moves, `t` seconds after the start of the shot."""
        n = self.name; up_ = lambda a, b: pow(1 - part(t, a, b), 2.2)
        def lid(M, a, b, parts, high=.34): # straight down for the last bit, or it would cut into the walls
            u = up_(a, b); s = max(0, u * high - .045) / high; W = Matrix.Translation((.07 * s, 0, high * u)) @ M @ Matrix.Rotation(math.radians(11) * s, 4, "Y")
            for k in parts: self.b.parts[k]["o"].matrix_world = W
            self.b.show(t > a, parts)
        def home(a, b):
            g = soft(part(t, a, b)); h, turn = HOME[n]; p = STAGE.lerp(Vector(h), g); p.x = STAGE.x + (h[0] - STAGE.x) * soft(part(t, a, a + (b - a) * .72)); w = self.turn + (turn - self.turn) * g; return p, w, self.b.place(p, w)
        def inside(p, w, more=0, high=.0006): self.gift.matrix_world = Matrix.Translation(p + Vector((0, 0, high))) @ Matrix.Rotation(math.radians(w + more), 4, "Z")
        if n == "car": p, w, M = home(2.75, 3.45); self.b.pose(0, .7 * part(t, .3, 1.45), True); self.b.pose(1, 1); lid(M, 1.55, 2.15, [1]); inside(p, w, 90)
        if n == "cookies": p, w, M = home(2.8, 3.5); self.b.pose(0, part(t, .25, 2.2), True); inside(p, w)
        if n == "candle": p, w, M = home(2.65, 3.3); self.b.pose(0, self.ROUND[n] * soft(part(t, .15, 1.35)), True); lid(M, 1.45, 2.05, [2, 3]); inside(p, w, 0, .0022)
        if n == "ring": M = self.b.place(self.at, self.turn); self.b.pose(0, self.ROUND[n] * soft(part(t, .1, 1.0)), True); lid(M, 2.5, 3.15, [2, 3], .16); inside(self.at, self.turn, 0, .0022)
        if n == "rest":
            for k, a in zip(self.LATE, self.BEAT):
                (p, w), b = HOME[k], self.boxes[k]; g = pow(1 - part(t, a, a + .5), 2.6); b.place(Vector(p).lerp(Vector((self.FROM[k], -1.50, 0)), g), w + 24 * g * (1 if p[0] > 0 else -1)); b.show(t > a)
    GROUPS = ("steady", "gold", "red", "blue", "window")
    LONG = {"car": 3.6, "cookies": 3.7, "candle": 3.45, "rest": 2.8, "ring": 3.9, "hook": 2.9, "midnight": 3.0, "card": 3.4}
    # What moves is drawn without the tree, once with and once without the moving things, and only the difference goes over the finished picture.
    LAMPS = [Vector((1.9, -1.7, 1.9)), Vector((-1.5, -2.3, 1.7))]
    def bare(self):
        for o in self.tree: o.hide_render = True
        for o in self.moving: o.hide_render = True
        # only the difference counts, so the grain of the floor may be missing, and a few strong lamps do for the many
        for i, o in enumerate([o for o in bpy.data.objects if o.type == "LIGHT" and o.data.type == "POINT"]): o.hide_render = i % 8 != 0
        for l in {o.data for o in bpy.data.objects if o.type == "LIGHT" and o.data.type == "POINT"}: l.energy *= 8
        for m in bpy.data.materials:
            if m.name.startswith(("oak", "wall")):
                for l in list(next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED").inputs["Normal"].links): m.node_tree.links.remove(l)
        c = self.s.cycles; c.max_bounces = 4; c.diffuse_bounces = 2; c.glossy_bounces = 2; c.adaptive_threshold = .06; c.adaptive_min_samples = 8
    def reach(self, w, h, margin=26):
        """The part of the picture that the moving things and their shadows take up, in points."""
        from bpy_extras.object_utils import world_to_camera_view as seen
        bpy.context.view_layer.update(); xs, ys = [], []
        for o in self.moving:
            if o.type != "MESH" or o.hide_render: continue
            c = [o.matrix_world @ q.co for q in o.data.vertices] if len(o.data.vertices) < 900 else [o.matrix_world @ Vector(q) for q in o.bound_box]
            for p in c:
                for q in [p] + [p + (p - l) * (p.z / (l.z - p.z)) for l in self.LAMPS] + [Vector((p.x, p.y - .5 * p.z - .01, 0))]: a = seen(self.s, self.c, q); xs.append(a.x * w); ys.append((1 - a.y) * h)
        if not xs: return None
        x0, x1, y0, y1 = int(min(xs)) - margin, int(max(xs)) + margin, int(min(ys)) - margin, int(max(ys)) + margin; x0, y0, x1, y1 = max(0, x0), max(0, y0), min(w, x1), min(h, y1); return (x0, y0, x1, y1) if x1 - x0 > 8 and y1 - y0 > 8 else None
    def blur(self, t, dt=.25 / FPS):
        """Where things are a little before and after, so that what is fast is not sharp."""
        tops = [o for o in self.moving if o.parent is None]; at = []
        for q in (t - dt, t + dt, t): self.pose(q); bpy.context.view_layer.update(); at.append([o.matrix_world.copy() for o in tops])
        fast = False
        for i, o in enumerate(tops):
            o.animation_data_clear(); o.rotation_mode = "QUATERNION"; d = (at[1][i].translation - at[0][i].translation).length
            if d < .0004: o.matrix_world = at[2][i]; continue
            fast = True
            for f, m in ((0, at[0][i]), (2, at[1][i])):
                l, r, _ = m.decompose(); o.location = l; o.rotation_quaternion = r; o.keyframe_insert("location", frame=f); o.keyframe_insert("rotation_quaternion", frame=f)
            for l in o.animation_data.action.layers:
                for st in l.strips:
                    for bag in st.channelbags:
                        for c in bag.fcurves:
                            for k in c.keyframe_points: k.interpolation = "LINEAR"
        r = self.s.render; r.use_motion_blur = fast; r.motion_blur_shutter = 2.0; r.motion_blur_position = "CENTER"; self.s.frame_set(1)
    def cover(self, path, c):
        """How much of each point is taken up by the moving things."""
        ids = self.ids(path); a = 0; assert len(ids) # else everything would shine through
        for q in c:
            if "CryptoObject" in q and q[-2:] in (".r", ".b"): a = a + np.where(np.isin(np.ascontiguousarray(c[q]).view(np.uint32), ids), c[q[:-1] + {"r": "g", "b": "a"}[q[-1]]], 0)
        return a
    def ids(self, path):
        """The numbers under which the moving things are found in the picture."""
        import OpenEXR, json
        man = next(v for k, v in OpenEXR.File(path).header().items() if k.startswith("cryptomatte/") and k.endswith("manifest")); man = json.loads(man); return np.array([int(man[o.name], 16) for o in self.moving if o.name in man], np.uint32)
    def check(self, step=.1):
        """Does anything pass through something else, at any time?"""
        from mathutils.bvhtree import BVHTree
        def tree_of(objs, shrink=0):
            v, f = [], []
            for o in objs:
                if o.type != "MESH" or o.hide_render: continue
                b = len(v); v += [o.matrix_world @ q.co for q in o.data.vertices]; f += [[b + i for i in p.vertices] for p in o.data.polygons if p.area > 1e-9]
            return BVHTree.FromPolygons(v, f) if f else None
        bpy.context.view_layer.update()
        still = {k: tree_of([p["o"] for p in b.parts]) for k, b in self.boxes.items() if b.parts[0]["o"] not in self.moving}; bad = set(); t = 0; hit = [(a, b) for i, (a, x) in enumerate(still.items()) for b, y in list(still.items())[:i] if x.overlap(y)]; print(self.name, "standing in each other:", hit)
        while t <= self.LONG[self.name] + 1e-6:
            self.pose(t); bpy.context.view_layer.update(); now = {}
            for k, b in self.boxes.items():
                if k in still: continue
                for i, p in enumerate(b.parts): now[f"{k} {p['o'].name}"] = tree_of([p["o"]])
            if getattr(self, "gift", None): now["what goes in"] = tree_of(self.gift.children_recursive)
            all_ = list(now.items()) + list(still.items())
            for i, (a, x) in enumerate(all_):
                for b, y in all_[:i]:
                    if x is None or y is None or (a in still and b in still) or (a.split()[0] == b.split()[0]): continue
                    h = x.overlap(y)
                    if h: bad.add((a, b, len(h), round(t, 2)))
            t += step
        print(self.name, "passes through:", len(bad), sorted(bad, key=lambda q: q[3])[:12], flush=True)
def run(kind):
    shot, what = sys.argv[2:4]; scale = float(sys.argv[4]); spp = int(sys.argv[5]); s = kind(shot); print("built", round(time.process_time(), 1), len(bpy.data.objects), flush=True)
    if what == "plate":
        for o in s.moving: o.hide_render = True
        s.s.cycles.adaptive_threshold = .03; go(s.s, f"{work}/{shot}-plate.exr", scale, spp, groups=s.GROUPS)
    if what == "pane": # which part of the picture is the window
        from develop import read
        s.moving = [o for o in bpy.data.objects if o.name.startswith("pane")]; bpy.context.view_layer.use_pass_cryptomatte_object = True; tmp = f"{work}/pane-tmp.exr"; s.s.cycles.max_bounces = 0; go(s.s, tmp, scale, spp, layers=True); a = s.cover(tmp, read(tmp)); np.savez(f"{work}/{shot}-pane.npz", a=a.astype(np.float16)); os.remove(tmp)
    if what == "empty": s.bare(); s.s.cycles.seed = 5; go(s.s, f"{work}/{shot}-empty.exr", scale, spp)
    if what == "frames": # every so many of them, from the first one on
        first, step = int(sys.argv[6]), int(sys.argv[7]); r = s.s.render; W, H = round(1080 * scale), round(1920 * scale); s.bare(); s.s.cycles.seed = 5; os.makedirs(f"{work}/{shot}", exist_ok=True); from develop import read
        bpy.context.view_layer.use_pass_cryptomatte_object = True; last = None
        for f in range(first, int(s.LONG[shot] * FPS + .5), step):
            out = f"{work}/{shot}/{f:03d}.npz"
            if os.path.exists(out): continue
            for o in s.moving: o.hide_render = False
            s.blur(f / FPS); box = s.reach(W, H); key = [tuple(round(x, 7) for row in o.matrix_world for x in row) + (o.hide_render, r.use_motion_blur) for o in s.moving] + [float(np.sum([v.co.x * (i % 7 + 1) + v.co.z * (i % 5 + 1) for i, v in enumerate(o.data.vertices)])) for o in s.moving if o.type == "MESH" and len(o.data.vertices) < 6000]
            if box is None: np.savez(out, none=1); continue
            if key == last: np.savez(out, same=1); continue # nothing has moved
            last = key; x0, y0, x1, y1 = box; tmp = f"{work}/{shot}/tmp{first}.exr"; go(s.s, tmp, scale, spp, border=((x0 + .01) / W, (x1 - .01) / W, 1 - (y1 - .01) / H, 1 - (y0 + .01) / H), layers=True); c = read(tmp); k = next(q for q in c if q.endswith("Combined")); a = s.cover(tmp, c)
            np.savez(out, at=np.array([x0, y0]), rgb=c[k][..., :3].astype(np.float16), a=np.clip(a, 0, 1).astype(np.float16)); os.remove(tmp)
    if what == "check": s.check(float(sys.argv[6]) if len(sys.argv) > 6 else .1)
    if what == "look":
        for t in sys.argv[6:]: s.pose(float(t)); go(s.s, f"{work}/{shot}-look{t}.exr", scale, spp)
if __name__ == "__main__": run(Shot)
