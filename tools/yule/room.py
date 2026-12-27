"""The room of the New Year film. Run with the Python that has Blender in it:
  python room.py <work folder> <shot> [scale] [samples] [what]
The work folder holds mesh/ from `foldtool mesh` and dl/ with ToyCar.glb and SheenChair.glb (Khronos sample assets, CC0)."""
import math, os, random, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
import numpy as np
from mathutils import Matrix, Vector
from things import *

work = sys.argv[1]; R = random.Random(11)
def clean():
    bpy.ops.wm.read_factory_settings(use_empty=True); s = bpy.context.scene; s.render.engine = "CYCLES"; c = s.cycles; c.device = "CPU"; s.render.resolution_x, s.render.resolution_y = 1080, 1920
    c.use_adaptive_sampling = True; c.adaptive_threshold = .02; c.max_bounces = 7; c.diffuse_bounces = 3; c.glossy_bounces = 4; c.transmission_bounces = 6; c.sample_clamp_indirect = 4; c.caustics_reflective = False; c.caustics_refractive = False
    s.render.use_persistent_data = True; w = s.world = bpy.data.worlds.new("w"); w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (.35, .45, .75, 1); w.node_tree.nodes["Background"].inputs[1].default_value = .012
    return s

BACK, LEFT = 1.02, -1.72
def night():
    """What is seen through the window: a town in the snow, far away and out of focus."""
    W, H = 900, 1300; g = np.random.default_rng(3); y, x = np.mgrid[0:H, 0:W] / H; a = np.zeros((H, W, 3), np.float32); a += np.array([.010, .016, .040]) * (1 - y)[..., None] * 1.6 + np.array([.030, .022, .030]) * np.clip(y * 1.4 - .3, 0, 1)[..., None]
    def spot(cx, cy, r, c, k): i0, i1, j0, j1 = max(0, int((cy - r) * H) - 2), int((cy + r) * H) + 3, max(0, int((cx - r) * H) - 2), int((cx + r) * H) + 3; d = np.hypot(x[i0:i1, j0:j1] - cx, y[i0:i1, j0:j1] - cy); a[i0:i1, j0:j1] += np.clip((r - d) * H / 2, 0, 1)[..., None] * (.75 + .5 * (d / r) ** 3)[..., None] * np.array(c) * k
    for _ in range(330):
        cy = g.normal(.72, .085); spot(g.uniform(0, .7), min(cy, .95), g.uniform(.006, .016), [(1, .55, .2), (1, .72, .42), (.55, .72, 1), (1, .3, .15), (1, .85, .6)][g.integers(5)], g.uniform(.05, .8) ** 1.6)
    img = bpy.data.images.new("night", W, H, float_buffer=True); p = np.ones((H, W, 4), np.float32); p[..., :3] = a[::-1]; img.pixels.foreach_set(p.ravel()); img.pack(); return img
def room(s):
    # the floor: boards of oak, each a little different
    v, f, uv, rnd = [], [], [], []; w, y = .135, -3.4
    while y < BACK + .1:
        x = -3.2 - R.random() * 1.2
        while x < 3.2:
            l = R.uniform(.8, 1.6); m = slab(l - .0012, w - .0010, .02, .0011, 2); b = len(v); r = R.random(); v += [(q.co.x + x + l / 2, q.co.y + y, q.co.z - .02) for q in m.vertices]
            for p in m.polygons: f.append([b + i for i in p.vertices]); uv += [(m.vertices[i].co.x, m.vertices[i].co.y) for i in p.vertices]; rnd += [r] * len(p.vertices)
            x += l; bpy.data.meshes.remove(m)
        y += w
    m = mesh("floor", v, f); m.uv_layers.new(name="UVMap").data.foreach_set("uv", np.array(uv, np.float32).ravel()); m.attributes.new("rnd", "FLOAT", "CORNER").data.foreach_set("value", rnd); obj("floor", m, oak("oak"))
    # walls with panels, a skirting board
    wall = Mat("wall", Roughness=.82); n = wall.n("TexNoise", Vector=wall.n("TexCoord", 3), Scale=220.0, Detail=4.0); wall.set(wall.b, "Base_Color", (.36, .30, .235, 1)); wall.bump(n, .22, .0008); wall = wall.m; white = paint("white wood", (.62, .57, .49), .42)
    obj("back", slab(7, .1, 3.2, 0), wall, (0, BACK + .05, 0)); obj("side", slab(.1, 6, 3.2, 0), wall, (LEFT - .05, -1.9, 0)); obj("skirt", slab(7, .022, .13, .004), white, (0, BACK - .011, 0)); obj("skirt2", slab(.022, 6, .13, .004), white, (LEFT + .011, -1.9, 0)); obj("rail", slab(7, .030, .045, .008), white, (0, BACK - .015, .92))
    def frame(cx, z0, w, h, y=BACK, r=.030):
        for (a, b, x, z) in ((w, r, 0, 0), (w, r, 0, h - r), (r, h, -w / 2 + r / 2, 0), (r, h, w / 2 - r / 2, 0)): obj("mould", slab(a, .020, b, .007), white, (cx + x, y - .010, z0 + z))
    for i in range(-2, 4): frame(i * .86 + .12, .22, .74, .60)
    # the window, with the town behind it
    wx, wz, ww, wh = LX, .62, .92, 1.75; e = Mat("night", Roughness=1.0); t = e.n("TexImage", 0, {"image": night()}, Vector=e.n("TexCoord", 2)); e.set(e.b, "Base_Color", (0, 0, 0, 1)); e.set(e.b, "Emission_Color", t); e.set(e.b, "Emission_Strength", 2.2)
    q = mesh("pane", [(-ww / 2, 0, 0), (ww / 2, 0, 0), (ww / 2, 0, wh), (-ww / 2, 0, wh)], [(0, 1, 2, 3)]); q.uv_layers.new(name="UVMap").data.foreach_set("uv", [0, 0, 1, 0, 1, 1, 0, 1]); obj("pane", q, e.m, (wx, BACK - .004, wz), group="window")
    for x in (-ww / 2, 0, ww / 2): obj("sash", slab(.05 if x else .034, .055, wh, .006), white, (wx + x, BACK - .025, wz))
    for z in (0, .62, 1.18, wh): obj("sash", slab(ww + .05, .055 if z in (0, wh) else .045, .05 if z in (0, wh) else .030, .006), white, (wx, BACK - .025, wz + z - .02))
    obj("sill", slab(ww + .24, .16, .035, .008), white, (wx, BACK - .07, wz - .05))
    # curtains
    c = Mat("linen", Roughness=.9); u = c.n("UVMap"); weave = c.math("MULTIPLY", c.n("TexWave", 1, {"bands_direction": "X"}, Vector=u, Scale=190.0), c.n("TexWave", 1, {"bands_direction": "Y"}, Vector=u, Scale=190.0)); c.set(c.b, "Base_Color", (.52, .43, .33, 1)); c.set(c.b, "Sheen_Weight", .3); c.bump(weave, .3, .0008)
    for side in (-1, 1):
        W, H = 90, 12; pts = []; uvs = []
        for j in range(H + 1):
            for i in range(W + 1):
                k, h = i / W, j / H; g = 1 + .25 * (1 - h); pts.append((wx + side * (ww / 2 + .02) + side * (k - .2) * .40 * (1 + .10 * (1 - h)), BACK - .10 + .030 * g * math.sin(k * 34 + .6 * math.sin(h * 3)) + .008 * math.sin(k * 71 + h * 2), .03 + h * 2.75)); uvs.append((k * .7, h * 2.7))
        fs = [(j * (W + 1) + i, j * (W + 1) + i + 1, (j + 1) * (W + 1) + i + 1, (j + 1) * (W + 1) + i) for j in range(H) for i in range(W)]; q = mesh("curtain", pts, fs); q.uv_layers.new(name="UVMap").data.foreach_set("uv", np.array([uvs[i] for ff in fs for i in ff], np.float32).ravel()); obj("curtain", q, c.m, smooth=True)
LX = -1.02
def chair():
    before = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=f"{work}/dl/SheenChair.glb"); new = [o for o in bpy.data.objects if o not in before]; top = bpy.data.objects.new("chair", None); link(top)
    for o in new:
        if o.parent is None: o.parent = top
    top.scale = (1.0,) * 3; top.location = (1.08, .50, 0); top.rotation_euler = (0, 0, math.radians(-38))
    felt = Mat("boucle", Base_Color=(.105, .16, .135, 1), Roughness=.95, Sheen_Weight=.35); felt.bump(felt.n("TexNoise", Vector=felt.n("TexCoord", 3), Scale=420.0, Detail=3.0), .6, .002)
    for o in new:
        for k, m in enumerate(o.data.materials if o.type == "MESH" else []):
            if m and "fabric" in m.name.lower(): o.data.materials[k] = felt.m
    return new
def light(kind, at, to, energy, colour, size=.4, group=None):
    l = bpy.data.lights.new("light", kind); l.energy = energy; l.color = colour
    if kind == "AREA": l.size = size
    else: l.shadow_soft_size = size
    o = bpy.data.objects.new("light", l); o.location = at; o.rotation_euler = (Vector(to) - Vector(at)).to_track_quat("-Z", "Y").to_euler(); o.visible_camera = False; return link(o, group)
def camera(s, at, to, lens, fstop, focus, shift=(0, 0)):
    c = bpy.data.cameras.new("cam"); c.sensor_fit = "VERTICAL"; c.sensor_height = 36; c.lens = lens; c.dof.use_dof = fstop > 0; c.dof.aperture_fstop = fstop or 8; c.dof.focus_distance = (Vector(focus) - Vector(at)).length; c.shift_x, c.shift_y = shift; c.clip_start = .02
    o = bpy.data.objects.new("cam", c); o.location = at; o.rotation_euler = (Vector(to) - Vector(at)).to_track_quat("-Z", "Y").to_euler(); link(o); s.camera = o; return o

# MARK: presents
def car(at, turn, long=.118):
    before = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=f"{work}/dl/ToyCar.glb"); new = [o for o in bpy.data.objects if o not in before]
    for o in [o for o in new if "abric" in o.name or o.type in ("CAMERA", "LIGHT")]: new.remove(o); bpy.data.objects.remove(o)
    bpy.context.view_layer.update(); q = [o.matrix_world @ Vector(c) for o in new if o.type == "MESH" for c in o.bound_box]; lo, hi = [Vector([f(p[i] for p in q) for i in range(3)]) for f in (min, max)]; size = hi - lo; k = long / max(size.x, size.y); top = bpy.data.objects.new("car", None); link(top); mid = (lo + hi) / 2
    fix = Matrix.Scale(k, 4) @ Matrix.Translation((-mid.x, -mid.y, -lo.z))
    for o in new:
        if o.parent is None: o.matrix_world = fix @ o.matrix_world; o.parent = top
    top.location = at; top.rotation_euler = (0, 0, math.radians(turn)); print("car", [round(x * k * 1000) for x in size], [o.name for o in new]); return top
def cookies():
    """Gingerbread with icing. Each one alone, lying at the origin."""
    d = Mat("gingerbread", Roughness=.72); n = d.n("TexNoise", Vector=d.n("TexCoord", 3), Scale=170.0, Detail=6.0); b = d.n("TexNoise", Vector=d.n("TexCoord", 3), Scale=38.0, Detail=3.0); d.set(d.b, "Base_Color", d.ramp(b, (.3, (.20, .075, .022)), (.7, (.36, .15, .048)))); d.set(d.b, "Subsurface_Weight", .06); d.set(d.b, "Subsurface_Radius", (.004, .002, .001)); d.bump(n, .55, .0009)
    ice = paint("icing", (.90, .87, .82), .35, Subsurface_Weight=.2, Subsurface_Radius=(.002, .002, .002)); out = []; H = .0085
    def make(outline, lines, dots=()):
        top = bpy.data.objects.new("cookie", None); link(top); o = obj("dough", biscuit(soft2(outline), H, .0032), d.m); o.location.z = H / 2; o.parent = top
        for l, close in lines: q = obj("line", tube([(x, y, H + .0004) for x, y in l], .0013, 8, close=close), ice); q.parent = top
        for x, y in dots: q = obj("dot", lathe([(0, -.001), (.0016, 0), (.0019, .0008), (.0012, .0019), (0, .0022)], 14), ice, (x, y, H - .0002)); q.parent = top
        out.append(top); return top
    s = star2(.034, .52); make(s, [(soft2(star2(.0255, .52), 2), True)], [(.011 * math.cos(a), .011 * math.sin(a)) for a in [2 * math.pi * i / 5 + math.pi / 2 for i in range(5)]] + [(0, 0)])
    h = [(.0021 * 16 * math.sin(a) ** 3 * .95, .0021 * (13 * math.cos(a) - 5 * math.cos(2 * a) - 2 * math.cos(3 * a) - math.cos(4 * a) + 2)) for a in [2 * math.pi * i / 28 for i in range(28)]]; make(h, [([(x * .76, y * .76) for x, y in h], True)])
    fir = [(0, .040), (.016, .018), (.009, .018), (.024, -.004), (.013, -.004), (.030, -.026), (.007, -.026), (.007, -.036), (-.007, -.036), (-.007, -.026), (-.030, -.026), (-.013, -.004), (-.024, -.004), (-.009, .018), (-.016, .018)]
    make(fir, [([(-.009, .017 - .003), (-.003, .011), (.004, .012), (.010, .0155)], False), ([(-.015, -.006), (-.005, -.011), (.006, -.010), (.016, -.0045)], False), ([(-.020, -.0235), (-.007, -.0205), (.007, -.0205), (.020, -.0235)], False)], [(0, .027), (-.006, .002), (.007, .003), (.001, -.015)])
    m = [(.0105 * math.cos(a), .027 + .0115 * math.sin(a)) for a in [math.radians(x) for x in (-50, -10, 30, 70, 110, 150, 190, 230)]]; body = [(.008, .015), (.028, .013), (.029, .002), (.011, .000), (.012, -.012), (.022, -.034), (.010, -.039), (0, -.020)]
    man = body[::-1][:-1] + [body[0]]; man = [(0, -.020), (.010, -.039), (.022, -.034), (.012, -.012), (.011, .000), (.029, .002), (.028, .013), (.008, .015)] + m[0:] + [(-.008, .015), (-.028, .013), (-.029, .002), (-.011, .000), (-.012, -.012), (-.022, -.034), (-.010, -.039)]
    make(man, [([(-.0045, .0235), (-.002, .0215), (.002, .0215), (.0045, .0235)], False), ([(.0235, .012), (.0225, .003)], False), ([(-.0235, .012), (-.0225, .003)], False), ([(.0165, -.0285), (.010, -.0315)], False), ([(-.0165, -.0285), (-.010, -.0315)], False)], [(-.0035, .0305), (.0035, .0305), (0, .009), (0, .001), (0, -.007)])
    return out
SCENT = ["winter", "orange + clove"]
def candle(at, r=.033, h=.074):
    top = bpy.data.objects.new("candle", None); link(top); top.location = at; cup = Mat("clay", Roughness=.38, Coat_Weight=.4); n = cup.n("TexNoise", Vector=cup.n("TexCoord", 3), Scale=700.0, Detail=2.0); cup.set(cup.b, "Base_Color", cup.ramp(n, (.60, (.74, .68, .58)), (.68, (.30, .22, .16)))); w = Mat("wax", Base_Color=(.88, .74, .52, 1), Roughness=.45, Subsurface_Weight=.5, Subsurface_Radius=(.012, .007, .004), Subsurface_Scale=1.0).m
    for m, q in ((lathe([(0, .0005), (r - .004, .0005), (r - .001, .002), (r, .006), (r, h - .002), (r - .001, h), (r - .0028, h - .0006), (r - .0034, h - .003), (r - .0034, .006), (0, .006)], 72), cup.m), (lathe([(0, h - .0125), (r * .3, h - .0128), (r - .006, h - .012), (r - .0036, h - .0112)], 64), w), (tube([(0, 0, h - .014), (.0004, 0, h - .006), (.0016, .0004, h - .0015)], .0009, 7), paint("wick", (.60, .52, .40), .9))): obj("candle", m, q).parent = top
    # a paper label, a third of the way round
    lab = Mat("label", Roughness=.7); from PIL import Image, ImageDraw, ImageFont
    im = Image.new("RGB", (760, 420), (238, 228, 208)); d = ImageDraw.Draw(im); F = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../Foldsmith/Fonts/FunnelDisplay-Medium.ttf"); a, b = ImageFont.truetype(F, 128), ImageFont.truetype(F, 50); ink = (60, 38, 24); d.rectangle((16, 16, 743, 403), outline=ink, width=5)
    for t, y, ft in ((SCENT[0], 82, a), (SCENT[1], 262, b)): d.text((380 - d.textlength(t, font=ft) / 2, y), t, font=ft, fill=ink)
    px = np.asarray(im.convert("RGBA"), np.float32)[::-1] / 255; g = bpy.data.images.new("label", *im.size); g.pixels.foreach_set(np.ascontiguousarray(px).ravel()); g.pack(); lab.set(lab.b, "Base_Color", lab.n("TexImage", 0, {"image": g}, Vector=lab.n("UVMap"))); N = 40; wide = 1.55
    v = [((r + .00025) * math.sin(wide * (i / N - .5)), -(r + .00025) * math.cos(wide * (i / N - .5)), z) for i in range(N + 1) for z in (.022, .022 + r * wide * 420 / 760)]; fs = [(2 * i, 2 * i + 2, 2 * i + 3, 2 * i + 1) for i in range(N)]; m = mesh("label", v, fs); m.uv_layers.new(name="UVMap").data.foreach_set("uv", np.array([(i // 2 / N, i % 2) for ff in fs for i in ff], np.float32).ravel()); obj("label", m, lab.m, smooth=True).parent = top; return top
def ring(at, r=.0088):
    """A ring with one stone, standing in a slit of a small cushion."""
    top = bpy.data.objects.new("ring", None); link(top); top.location = at; gold = paint("ring gold", (1.0, .72, .34), .09, Metallic=1.0); band = tube([(r * math.sin(a), 0, r * math.cos(a)) for a in [2 * math.pi * i / 72 for i in range(72)]], .00095, 12, close=True); obj("band", band, gold).parent = top
    # a brilliant: table, crown, girdle, point
    s = .0031; n = 16; v = [(0, 0, 0)]; v += [(s * .56 * math.cos(2 * math.pi * (i + .5) / 8), s * .56 * math.sin(2 * math.pi * (i + .5) / 8), s * .34) for i in range(8)]; v += [(s * math.cos(2 * math.pi * i / n), s * math.sin(2 * math.pi * i / n), s * .03) for i in range(n)]; v += [(s * math.cos(2 * math.pi * i / n), s * math.sin(2 * math.pi * i / n), -s * .03) for i in range(n)]; v += [(0, 0, -s * .88)]
    f = [tuple(range(1, 9))]; G, D, P = 9, 9 + n, 9 + 2 * n
    for i in range(8): a, b = 1 + i, 1 + (i + 1) % 8; g = [G + (2 * i + k) % n for k in range(1, 4)]; f += [(a, g[0] - 0 if False else G + (2 * i) % n, g[0]), (a, g[0], g[1]), (a, g[1], b)]
    for i in range(n): j = (i + 1) % n; f += [(G + i, D + i, D + j, G + j), (D + i, P, D + j)]
    m = mesh("stone", v, f); import bmesh; b = bmesh.new(); b.from_mesh(m); bmesh.ops.recalc_face_normals(b, faces=b.faces); b.to_mesh(m); b.free()
    d = obj("stone", m, paint("diamond", (1, 1, 1), 0.0, IOR=2.42, Transmission_Weight=1.0), (0, 0, r + s * .88 + .0006)); d.parent = top
    # the room is too dark for real fire in so small a stone: a few of its faces shine by themselves
    fire = Mat("fire", Base_Color=(1, 1, 1, 1), Emission_Color=(1, .93, .82, 1), Emission_Strength=3.2); m.materials.append(fire.m)
    for k, q in enumerate(m.polygons): q.material_index = 1 if k in (0, 4, 9, 15, 20) else 0
    for i in range(4): a = math.pi / 4 + i * math.pi / 2; c, q = math.cos(a), math.sin(a); obj("claw", tube([(0, 0, r), (s * .5 * c, s * .5 * q, r + s * .42), (s * 1.03 * c, s * 1.03 * q, r + s * .95), (s * .90 * c, s * .90 * q, r + s * 1.12)], .00038, 8), gold).parent = top
    return top
def cushion(outline, h, mat):
    c = biscuit(soft2(outline), h, h * .36, False); return obj("cushion", c, mat)
def mug(at, turn=0):
    top = bpy.data.objects.new("mug", None); link(top); top.location = at; top.rotation_euler = (0, 0, math.radians(turn)); m = paint("glaze", (.40, .045, .06), .16, Coat_Weight=1.0); inn = paint("glaze in", (.82, .77, .68), .2); r, h = .041, .092
    obj("mug", lathe([(0, .002), (r * .72, .002), (r * .78, .0005), (r * .84, .003), (r, .016), (r, h - .001), (r - .0015, h)], 80), m).parent = top; obj("mug in", lathe([(r - .0015, h), (r - .004, h - .003), (r - .004, .018), (r * .7, .008), (0, .008)], 80), inn).parent = top
    obj("handle", tube([(r - .002 + .027 * math.sin(a) * 1.05, 0, h * .52 + .028 * math.cos(a) * 1.05) for a in [math.pi * i / 22 for i in range(23)]], lambda k: .0052, 14), m).parent = top; return top
def book(at, turn=0):
    top = bpy.data.objects.new("book", None); link(top); top.location = at; top.rotation_euler = (0, 0, math.radians(turn)); w, d, h = .125, .185, .026; c = Mat("cloth", Base_Color=(.035, .085, .11, 1), Roughness=.8); c.bump(c.n("TexNoise", Vector=c.n("TexCoord", 3), Scale=1500.0), .4, .0003); p = Mat("pages", Roughness=.85); wv = p.n("TexWave", 1, {"bands_direction": "Z"}, Vector=p.n("TexCoord", 3), Scale=620.0, Distortion=2.0); p.set(p.b, "Base_Color", p.mix(wv, (.66, .58, .44, 1), (.80, .73, .60, 1))); g = paint("foil", (.95, .62, .25), .25, Metallic=1.0)
    for m, q, z, x in ((slab(w, d, .0026, .0008), c.m, 0, 0), (slab(w, d, .0026, .0008), c.m, h - .0026, 0), (slab(w - .008, d - .008, h - .0052, .0005), p.m, .0026, 0), (slab(.004, d, h, .0015), c.m, 0, -w / 2 + .001)): obj("book", m, q, (x, 0, z)).parent = top
    for r, k in ((.036, .5), (.012, .5)): s = star2(r, k); q = obj("stamp", mesh("stamp", [(x, y, h + .0002) for x, y in s], [tuple(range(10))]), g); q.parent = top
    return top
def plate(at, r=.098):
    m = paint("porcelain", (.80, .77, .71), .14, Coat_Weight=.6); return obj("plate", lathe([(0, .004), (r * .55, .004), (r * .6, .0015), (r * .64, .004), (r * .97, .0155), (r, .0172), (r * .99, .0186), (r * .66, .0085), (r * .58, .0072), (0, .0072)], 96), m, at)

# MARK: rendering
GROUPS = {"white": "steady", "gold": "gold", "green": "gold", "red": "red", "pink": "red", "blue": "blue"} # which lamps blink together
def go(s, path, scale=1.0, samples=64, size=(1080, 1920), border=None, groups=(), layers=False):
    """Draws what is there now. `groups`: the light of each group of lamps in a file of its own, cleaned one by one."""
    r = s.render; r.resolution_x, r.resolution_y = size; r.resolution_percentage = round(scale * 100); c = s.cycles; c.samples = samples; c.use_denoising = not groups; c.denoiser = "OPENIMAGEDENOISE"; s.cycles.use_auto_tile = False
    r.use_border = bool(border); r.use_crop_to_border = bool(border)
    if border: r.border_min_x, r.border_max_x, r.border_min_y, r.border_max_y = border
    f = r.image_settings; f.media_type = "MULTI_LAYER_IMAGE" if layers else "IMAGE"; f.file_format = "OPEN_EXR_MULTILAYER" if layers else "OPEN_EXR"; f.color_depth = "32" if layers else "16"; f.color_mode = "RGBA" if layers else "RGB"; r.filepath = path; r.use_compositing = bool(groups); v = bpy.context.view_layer
    if groups:
        have = {g.name for g in v.lightgroups}
        for g in groups:
            if g not in have: v.lightgroups.add(name=g)
        v.cycles.denoising_store_passes = True; t = bpy.data.node_groups.new("clean", "CompositorNodeTree"); s.compositing_node_group = t; l = t.nodes.new("CompositorNodeRLayers"); o = t.nodes.new("CompositorNodeOutputFile"); o.directory = os.path.dirname(path); o.file_name = os.path.basename(path)[:-4]; o.format.media_type = "MULTI_LAYER_IMAGE"; o.format.file_format = "OPEN_EXR_MULTILAYER"; o.format.color_depth = "16"
        for g in groups: d = t.nodes.new("CompositorNodeDenoise"); o.file_output_items.new("RGBA", g); t.links.new(l.outputs["Combined_" + g], d.inputs["Image"]); t.links.new(l.outputs["Denoising Albedo"], d.inputs["Albedo"]); t.links.new(l.outputs["Denoising Normal"], d.inputs["Normal"]); t.links.new(d.outputs[0], o.inputs[g])
    t = time.time(); bpy.ops.render.render(write_still=not groups); print(f"{os.path.basename(path)} {time.time() - t:.1f} s", flush=True)
