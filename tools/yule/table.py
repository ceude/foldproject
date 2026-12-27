"""A table by the window, for the films about the brown parcel. table.py <work folder> <shot> <what> <scale> <samples> …, as shots.py.
The work folder holds mesh/ from `foldtool mesh <folder> parcel` and ui-en.png, ui-tr.png, a picture of the app with the free gift box."""
from shots import *
from PIL import Image, ImageDraw, ImageFont
import room
from shapely.geometry import Polygon, box as rect
from shapely.ops import unary_union
import shapely
FONT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../Foldsmith/Fonts/FunnelDisplay-Medium.ttf")
room.SCENT[:] = "linen", "sage + salt"
LANG = os.environ.get("LANG_OF_FILM", "en")

def texture(name, im):
    px = np.asarray(im.convert("RGBA"), np.float32)[::-1] / 255; g = bpy.data.images.new(name, *im.size); g.pixels.foreach_set(np.ascontiguousarray(px).ravel()); g.pack(); return g
def group(name, *parts):
    top = bpy.data.objects.new(name, None); link(top)
    for o in parts: o.parent = top
    return top
def room2():
    oak_ = oak("oak table", (.30, .185, .100), (.62, .44, .27), .42); v, f, uv, rnd = [], [], [], []; y = -1.3
    while y < BACK2 - .01: # the boards of the table
        w = .118; m = slab(3.4, w - .0008, .03, .0012, 2); b = len(v); r = R.random(); v += [(q.co.x + r * .1, q.co.y + y, q.co.z - .03) for q in m.vertices]
        for p in m.polygons: f.append([b + i for i in p.vertices]); uv += [(m.vertices[i].co.x, m.vertices[i].co.y) for i in p.vertices]; rnd += [r] * len(p.vertices)
        y += w; bpy.data.meshes.remove(m)
    m = mesh("table", v, f); m.uv_layers.new(name="UVMap").data.foreach_set("uv", np.array(uv, np.float32).ravel()); m.attributes.new("rnd", "FLOAT", "CORNER").data.foreach_set("value", rnd); obj("table", m, oak_)
    g = Mat("wall green", Roughness=.86); n = g.n("TexNoise", Vector=g.n("TexCoord", 3), Scale=240.0, Detail=3.0); b = g.n("TexNoise", Vector=g.n("TexCoord", 3), Scale=2.2, Detail=3.0); g.set(g.b, "Base_Color", g.mix(b, (.012, .098, .076, 1), (.018, .125, .098, 1))); g.bump(n, .25, .0008)
    obj("wall", slab(5, .1, 3, 0), g.m, (0, BACK2 + .05, -.6))
BACK2 = .62
def bars():
    """The sash of the window, only there for its shadow."""
    m = paint("sash", (.5, .5, .5)); t = Vector((-1.5, -.55, .95)); top = group("sash", *[obj("bar", slab(.06 if k else .06, .03, 1.7, 0), m, (x, 0, -.85)) for k, x in enumerate((-.62, 0, .62))], *[obj("bar", slab(1.3, .03, .06, 0), m, (0, 0, z)) for z in (-.85, -.28, .30, .85)])
    top.location = t; top.rotation_euler = (0, 0, math.radians(-68))
    for o in top.children: o.visible_camera = False; o.visible_diffuse = False; o.visible_glossy = False
def vase(at=(-.24, .40, 0)):
    c = Mat("stoneware", Roughness=.6); n = c.n("TexNoise", Vector=c.n("TexCoord", 3), Scale=260.0, Detail=3.0); c.set(c.b, "Base_Color", c.ramp(n, (.35, (.74, .69, .60)), (.7, (.62, .56, .47)))); c.bump(n, .2, .0008)
    top = group("vase", obj("vase", lathe([(0, 0), (.036, 0), (.045, .006), (.062, .05), (.060, .09), (.036, .135), (.022, .160), (.024, .176), (.020, .176), (.018, .160), (0, .15)], 72), c.m)); g = random.Random(5); leaf = Mat("leaf", Roughness=.55); r = leaf.n("ObjectInfo", 5); leaf.set(leaf.b, "Base_Color", leaf.mix(r, (.10, .19, .12, 1), (.22, .30, .20, 1))); stem = paint("stem", (.16, .12, .06), .7)
    q = lathe([(0, 0)] + [(.013 * math.sin(a) ** .8, .0135 * (1 - math.cos(a))) for a in [math.pi * i / 10 for i in range(1, 10)]] + [(0, .027)], 12); q.transform(Matrix.Diagonal((1, .06, 1, 1)))
    q.materials.append(leaf.m)
    for k in range(6):
        a = g.uniform(-.2, 2 * math.pi); lean = g.uniform(.10, .30); L = g.uniform(.20, .34); pts = [Vector((math.cos(a) * lean * L * (i / 9) ** 1.4 * 1.6, math.sin(a) * lean * L * (i / 9) ** 1.4 * 1.2, .15 + L * i / 9)) for i in range(10)]; o = obj("stem", tube(pts, .0013, 6), stem); o.parent = top
        for i in range(2, 10):
            for s in (-1, 1):
                l = bpy.data.objects.new("leaf", q); link(l); d = (pts[i] - pts[i - 1]).normalized(); z = (d * .6 + Vector((math.cos(a + s * 1.3 + i), math.sin(a + s * 1.3 + i), .25))).normalized(); k2 = g.uniform(.75, 1.15) * (1.1 - .05 * i); l.matrix_world = Matrix.Translation(pts[i]) @ (z.to_track_quat("Z", "Y").to_matrix() @ Matrix.Rotation(g.uniform(0, 6), 3, "Z")).to_4x4() @ Matrix.Scale(k2, 4); l.parent = top
    top.location = at; return top

# MARK: things
def carton(w=.30, d=.215, h=.155):
    """A used brown parcel: taped, a label nobody can read, one corner pushed in."""
    import bmesh
    k = Mat("carton", Roughness=.83); u = k.n("TexCoord", 3); f = k.n("TexNoise", Vector=k.n("Mapping", Vector=u, Scale=(1, 1, .25)), Scale=900.0, Detail=4.0); b = k.n("TexNoise", Vector=u, Scale=14.0, Detail=5.0); fl = k.n("TexWave", 1, {"bands_direction": "X"}, Vector=u, Scale=52.0, Distortion=.4)
    c = k.mix(f, (.330, .205, .110, 1), (.420, .275, .155, 1)); c = k.mix(k.math("MULTIPLY", k.ramp(b, (.52, (0, 0, 0)), (.74, (1, 1, 1))), .35), c, (.235, .14, .075, 1)); k.set(k.b, "Base_Color", c); k.bump(k.math("ADD", k.math("MULTIPLY", f, .4), k.math("MULTIPLY", fl, .5)), .35, .0006)
    def body(w, d, h, cut=26):
        b = bmesh.new(); bmesh.ops.create_cube(b, size=1); bmesh.ops.subdivide_edges(b, edges=list(b.edges), cuts=cut, use_grid_fill=True)
        for v in b.verts:
            p = v.co.copy(); x, y, z = p.x * w, p.y * d, (p.z + .5) * h; side = .5 - max(abs(p.x), abs(p.y))
            wob = .0016 * math.sin(p.x * 7 + p.z * 5) + .0013 * math.sin(p.y * 9 - p.z * 4 + 1); x += math.copysign(1, p.x) * wob * (abs(p.x) > .49); y += math.copysign(1, p.y) * (wob + .0030 * (1 - (2 * p.x) ** 2) * math.sin(math.pi * (p.z + .5))) * (abs(p.y) > .49)
            e = Vector((p.x - .5, p.y + .5, p.z - .5)); q = max(0, 1 - e.length / .17); x -= .016 * q ** 1.6; y += .013 * q ** 1.6; z -= .012 * q ** 1.4 # the corner somebody dropped it on
            v.co = (x, y, z)
        bmesh.ops.bevel(b, geom=[e for e in b.edges if e.calc_face_angle(0) > 1.0], offset=.0016, segments=2, affect="EDGES"); m = bpy.data.meshes.new("carton"); b.to_mesh(m); b.free(); m.polygons.foreach_set("use_smooth", [True] * len(m.polygons)); m.set_sharp_from_angle(angle=.7); return m
    parts = [obj("carton", body(w, d, h), k.m)]
    seam = paint("seam", (.06, .035, .02), .9); parts.append(obj("seam", slab(w - .03, .0016, .0004, 0), seam, (0, 0, h - .0001)))
    t = Mat("tape", Base_Color=(.40, .24, .11, 1), Roughness=.16, Coat_Weight=.8, Coat_Roughness=.08); n = t.n("TexNoise", Vector=t.n("Mapping", Vector=t.n("TexCoord", 3), Scale=(.3, 3, 1)), Scale=60.0, Detail=3.0); t.bump(n, .35, .0012); W = .048
    prof = [(-w / 2 - .0022, h - .052), (-w / 2 - .0022, h - .004), (-w / 2 + .002, h + .0009), (0, h + .0011), (w / 2 - .002, h + .0009), (w / 2 + .0022, h - .004), (w / 2 + .0022, h - .046)]
    v = [(x, s * W / 2 + .002 * math.sin(i * 2 + s), z) for i, (x, z) in enumerate(prof) for s in (-1, 1)]; parts.append(obj("tape", mesh("tape", v, [(2 * i, 2 * i + 2, 2 * i + 3, 2 * i + 1) for i in range(len(prof) - 1)]), t.m))
    im = Image.new("RGB", (900, 600), (236, 234, 228)); q = ImageDraw.Draw(im); g = random.Random(2); x = 60; q.rectangle((12, 12, 887, 587), outline=(30, 30, 30), width=5); q.line((12, 330, 887, 330), fill=(30, 30, 30), width=5)
    while x < 820: a = g.choice((4, 4, 7, 11, 15)); q.rectangle((x, 370, x + a, 540), fill=(20, 20, 20)); x += a + g.choice((4, 6, 9, 13))
    for i, l in enumerate((420, 520, 360, 460)): q.rectangle((60, 60 + i * 62, 60 + l, 60 + i * 62 + 26), fill=(70, 70, 72))
    q.rectangle((640, 60, 830, 270), fill=(25, 25, 25)); q.rectangle((672, 92, 798, 238), fill=(236, 234, 228)); q.rectangle((708, 128, 762, 202), fill=(25, 25, 25)); l = Mat("shipping label", Roughness=.5); l.set(l.b, "Base_Color", l.n("TexImage", 0, {"image": texture("label2", im)}, Vector=l.n("UVMap")))
    m = mesh("shipping label", [(-.052, 0, -.035), (.052, 0, -.035), (.052, 0, .035), (-.052, 0, .035)], [(0, 1, 2, 3)]); m.uv_layers.new(name="UVMap").data.foreach_set("uv", [0, 0, 1, 0, 1, 1, 0, 1]); m.transform(Matrix.Rotation(math.radians(-3), 4, "Y"))
    parts.append(obj("shipping label", m, l.m, (-.062, -d / 2 - .0058, h * .47)))
    # which way is up, printed on it
    ink = paint("stamp", (.05, .035, .03), .85)
    for s in (0, 1): m = mesh("arrow", [(x, 0, z) for x, z in ((-.004, 0), (.004, 0), (.004, .016), (.011, .016), (0, .030), (-.011, .016), (-.004, .016))], [(0, 1, 2, 3, 4, 5, 6)]); parts.append(obj("arrow", m, ink, (.072 + s * .030, -d / 2 - .0050, h * .30)))
    parts.append(obj("line", mesh("line", [(-.032, 0, 0), (.032, 0, 0), (.032, 0, .003), (-.032, 0, .003)], [(0, 1, 2, 3)]), ink, (.087, -d / 2 - .0050, h * .25))); return group("parcel", *parts)
def ribbon(pts, wide, name="ribbon"):
    """A strip along a line: for every point where it is and which way it is wide."""
    v = [Vector(p) + Vector(s) * wide * k for p, s in pts for k in (-.5, -.17, .17, .5)]; n = len(pts); return mesh(name, v, [(4 * i + j, 4 * i + 4 + j, 4 * i + 5 + j, 4 * i + 1 + j) for i in range(n - 1) for j in range(3)])
def bow():
    """A ready-made bow that has seen better days."""
    r = Mat("satin", Base_Color=(.50, .018, .035, 1), Roughness=.34, Sheen_Weight=.4, Anisotropic=.5); w = r.n("TexWave", 1, {"bands_direction": "Y"}, Vector=r.n("TexCoord", 3), Scale=420.0); r.bump(w, .10, .0003); out = []
    for s, L, H, droop in ((1, .058, .024, .004), (-1, .050, .015, .008)): # two loops, one flatter than the other
        pts = []
        for i in range(33):
            a = 2 * math.pi * i / 32; x = s * L * (1 - math.cos(a)) / 2; z = .012 + H * math.sin(a) * (.35 + .65 * (1 - math.cos(a)) / 2) - droop * (1 - math.cos(a)) / 2; tw = .35 * math.sin(a) + s * .2; pts.append(((x, .010 * s * (1 - math.cos(a)) / 2, max(.0012, z)), (math.sin(tw) * .3, math.cos(tw), .22 * math.sin(a * 2))))
        out.append(obj("loop", ribbon(pts, .022), r.m, smooth=True))
    for s, a0, L in ((1, -58, .075), (-1, -118, .085)):
        d = Vector((math.cos(math.radians(a0)), math.sin(math.radians(a0)), 0)); sd = d.cross(Vector((0, 0, 1))); pts = [(d * L * i / 14 + sd * .006 * math.sin(i * .5) + Vector((0, 0, .0012 + .010 * (1 - i / 14) ** 2 + .0042 * math.sin(i * .8) ** 2)), sd + Vector((0, 0, .12 * math.sin(i * .9)))) for i in range(15)]; out.append(obj("tail", ribbon(pts, .020), r.m, smooth=True))
    out.append(obj("knot", slab(.017, .024, .017, .006, 4), r.m, (0, 0, .004), smooth=True))
    for o in out: o.modifiers.new("thick", "SOLIDIFY").thickness = .0004
    return group("bow", *out)
def baked(o):
    """The mesh as it looks with its modifiers."""
    m = bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get())); o.modifiers.clear(); o.data = m
def perfume():
    """A small bottle that lies on its back."""
    glass = paint("glass", (.96, .98, .97), 0.02, Alpha=.10, Coat_Weight=1.0, Coat_Roughness=0.0, Specular_IOR_Level=1.0); juice = paint("perfume", (.80, .30, .055), .12, Subsurface_Weight=.5, Subsurface_Radius=(.012, .006, .002), Coat_Weight=.6); cap = paint("cap gold", (.86, .62, .34), .22, Metallic=1.0); w, h, d = .046, .050, .021
    b = obj("bottle", slab(w, h, d, .0055, 5), glass, smooth=True); i = obj("juice", slab(w - .006, h - .012, d - .0045, .0035, 4), juice, (0, -.0028, .0036), smooth=True); n = obj("neck", slab(.013, .008, .013, .002, 3), cap, (0, h / 2 + .0036, (d - .013) / 2), smooth=True); c = lathe([(0, 0), (.0090, 0), (.0096, .0006), (.0096, .0152), (.0088, .0160), (0, .0160)], 48); c.transform(Matrix.Rotation(-math.pi / 2, 4, "X"))
    k = obj("cap", c, cap, (0, h / 2 + .0076, d / 2)); im = Image.new("RGB", (420, 420), (240, 232, 216)); q = ImageDraw.Draw(im); q.rectangle((14, 14, 405, 405), outline=(40, 32, 26), width=4); a, s = ImageFont.truetype(FONT, 132), ImageFont.truetype(FONT, 44)
    for t, y, ft in (("fig", 92, a), ("+ cedar", 268, s)): q.text((210 - q.textlength(t, font=ft) / 2, y), t, font=ft, fill=(40, 32, 26))
    l = Mat("scent label", Roughness=.7); l.set(l.b, "Base_Color", l.n("TexImage", 0, {"image": texture("scent", im)}, Vector=l.n("UVMap"))); e = .0125; m = mesh("scent label", [(-e, -e, 0), (e, -e, 0), (e, e, 0), (-e, e, 0)], [(0, 1, 2, 3)]); m.uv_layers.new(name="UVMap").data.foreach_set("uv", [0, 0, 1, 0, 1, 1, 0, 1])
    return group("perfume", b, i, n, k, obj("scent label", m, l.m, (0, -.004, d + .0002), (0, 0, math.pi / 2)))
def macaron(c, r=.0212):
    m = Mat("macaron", Roughness=.55, Subsurface_Weight=.15, Subsurface_Radius=(.003, .002, .001)); n = m.n("TexNoise", Vector=m.n("TexCoord", 3), Scale=300.0, Detail=3.0); m.set(m.b, "Base_Color", (*c, 1)); m.bump(n, .12, .0004); rough = Mat("feet", Base_Color=(*[x * .92 for x in c], 1), Roughness=.8); rough.bump(rough.n("TexNoise", Vector=rough.n("TexCoord", 3), Scale=900.0, Detail=4.0), .9, .0012); fill = paint("cream", (.88, .80, .66), .45)
    dome = [(0, .0088)] + [(r * math.sin(a), .0024 + .0064 * math.cos(a) ** .9) for a in [math.pi / 2 * i / 12 for i in range(1, 12)]] + [(r, .0024), (r * .995, .0016)]; feet = [(r * .985, .0018), (r * 1.02, .0008), (r * 1.01, .0002), (r * .9, 0)]; up = Matrix.Translation((0, 0, .0125)); dn = Matrix.Translation((0, 0, .0090)) @ Matrix.Rotation(math.pi, 4, "X"); out = []
    for M in (up, dn):
        for p, q in ((dome[::-1], m.m), (feet[::-1], rough.m)): a = lathe(p, 48); a.transform(M); out.append(obj("shell", a, q))
    out.append(obj("filling", lathe([(0, .0088), (r * .90, .0088), (r * .95, .0100), (r * .95, .0115), (r * .90, .0127), (0, .0127)], 40), fill)); return group("macaron", *out)
def truffle(kind, r=.0118):
    g = random.Random(kind); dark = Mat("truffle", Roughness=(.95, .32, .9)[kind % 3]); n = dark.n("TexNoise", Vector=dark.n("TexCoord", 3), Scale=(500.0, 90.0, 380.0)[kind % 3], Detail=5.0); c = ((.085, .036, .018), (.80, .69, .50), (.055, .022, .012))[kind % 3]; dark.set(dark.b, "Base_Color", dark.mix(n, (*[x * .7 for x in c], 1), (*[min(1, x * 1.35) for x in c], 1))); dark.bump(n, (.8, .05, .5)[kind % 3], .0012)
    ball = lathe([(0, -r)] + [(r * math.sin(a) * (1 + .03 * math.sin(5 * a + kind)), -r * math.cos(a)) for a in [math.pi * i / 22 for i in range(1, 22)]] + [(0, r * .97)], 40); out = [obj("truffle", ball, dark.m, (0, 0, r + .0006))]
    if kind % 3 == 1: out.append(obj("drizzle", tube([(r * .95 * math.sin(a) * math.cos(b), r * .95 * math.sin(a) * math.sin(b), .0006 + r + r * 1.01 * math.cos(a)) for a, b in [(.95 - .02 * i + .55 * abs(math.sin(i * .55)) * .4, i * .33) for i in range(38)]], .00075, 6), paint("chocolate", (.07, .028, .014), .28)))
    if kind % 3 == 2:
        nut = paint("pistachio", (.32, .42, .12), .8); q = slab(.0016, .0013, .0011, .0003, 1); q.materials.append(nut)
        for _ in range(46): a, b = g.uniform(0, 1.0), g.uniform(0, 6.28); o = bpy.data.objects.new("crumb", q); link(o); o.location = (r * math.sin(a) * math.cos(b), r * math.sin(a) * math.sin(b), .0004 + r + r * math.cos(a)); o.rotation_euler = (g.uniform(0, 3), g.uniform(0, 3), 0); out.append(o)
    cup = paint("paper cup", (.13, .06, .035), .85); N = 60; v = []
    for i in range(N): a = 2 * math.pi * i / N; k = .0006 * (-1) ** i; v += [((.0084 + k * .4) * math.cos(a), (.0084 + k * .4) * math.sin(a), .0002), ((.0124 + k) * math.cos(a), (.0124 + k) * math.sin(a), .0118)]
    out.append(obj("cup", mesh("cup", v + [(0, 0, .0002)], [(2 * i, 2 * ((i + 1) % N), 2 * ((i + 1) % N) + 1, 2 * i + 1) for i in range(N)] + [(2 * ((i + 1) % N), 2 * i, 2 * N) for i in range(N)]), cup)); return group("truffle", *out)
def phone(ui):
    w, h, d = .0715, .1476, .0078; frame = paint("phone", (.03, .035, .035), .28, Metallic=.9); im = Image.open(ui).convert("RGB"); H = round(im.width * h / w); im = im.crop((0, 0, im.width, H)) if im.height >= H else im.resize((im.width, H)); iw, ih = im.size; mask = Image.new("L", im.size, 0); ImageDraw.Draw(mask).rounded_rectangle((0, 0, iw - 1, ih - 1), iw * .13, fill=255); im = Image.composite(im, Image.new("RGB", im.size, (3, 4, 4)), mask)
    s = Mat("screen", Roughness=.07, Coat_Weight=1.0, Base_Color=(0, 0, 0, 1)); t = s.n("TexImage", 0, {"image": texture("ui", im)}, Vector=s.n("UVMap")); s.set(s.b, "Emission_Color", t); s.set(s.b, "Emission_Strength", 1.0); e = .0026; x, y = w / 2 - e, h / 2 - e; r = .0085; pts = [(sx * (x - r) + r * math.cos(a), sy * (y - r) + r * math.sin(a)) for sx, sy, a0 in ((1, 1, 0), (-1, 1, 90), (-1, -1, 180), (1, -1, 270)) for a in [math.radians(a0 + 9 * i) for i in range(11)]]
    m = mesh("screen", [(a, b, d + .00012) for a, b in pts], [tuple(range(len(pts)))]); m.uv_layers.new(name="UVMap").data.foreach_set("uv", np.array([((a + x) / (2 * x), (b + y) / (2 * y)) for a, b in pts], np.float32).ravel())
    q = 14; out = [(sx * (w / 2 - .0110) + .0110 * math.cos(a), sy * (h / 2 - .0110) + .0110 * math.sin(a)) for sx, sy, a0 in ((1, 1, 0), (-1, 1, 90), (-1, -1, 180), (1, -1, 270)) for a in [math.radians(a0 + 90 * i / q) for i in range(q + 1)]]; c = biscuit(out, d, .0016, True); c.transform(Matrix.Translation((0, 0, d / 2))); return group("phone", obj("phone", c, frame), obj("screen", m, s.m))
def flat(P, z, thick):
    """A shape cut out of card, with its holes, lying at that height."""
    v, f = [], []; polys = [P] if P.geom_type == "Polygon" else list(P.geoms)
    for q in polys:
        for t in shapely.constrained_delaunay_triangles(q).geoms:
            c = list(t.exterior.coords)[:3]; c = c if (c[1][0] - c[0][0]) * (c[2][1] - c[0][1]) - (c[1][1] - c[0][1]) * (c[2][0] - c[0][0]) > 0 else c[::-1]; b = len(v); v += [(x * .001, y * .001, z) for x, y in c]; f.append((b, b + 1, b + 2))
        for l in [q.exterior, *q.interiors]:
            c = list(l.coords); b = len(v); v += [(x * .001, y * .001, k) for x, y in c for k in (z - thick, z)]; f += [(b + 2 * i, b + 2 * i + 2, b + 2 * i + 3, b + 2 * i + 1) for i in range(len(c) - 1)]
    return v, f
class Page:
    """A sheet as it comes out of the printer: the templates of a box in colour, with the lines to cut. What is left over can be pulled away."""
    K = 9
    def __init__(self, box, size, places, thick=.0004, lines=True):
        d = box.d; k = self.K; W, H = size; im = Image.new("RGB", (W * k, H * k), (250, 249, 246)); self.nets = []; self.lines = []; dr = ImageDraw.Draw(im); at = lambda p: (p[0] * k, (H - p[1]) * k)
        for i, (x, y, turn) in places.items():
            p = d["pieces"][i]; b = p["box"]; cx, cy = (b[0] + b[2]) / 2, (b[1] + b[3]) / 2; a = math.radians(turn); put = lambda q: (x + (q[0] - cx) * math.cos(a) - (q[1] - cy) * math.sin(a), y + (q[0] - cx) * math.sin(a) + (q[1] - cy) * math.cos(a))
            net = unary_union([Polygon([put(v) for v in q["poly"]], [[put(v) for v in h] for h in q["holes"]]).buffer(.03, join_style="mitre") for q in p["panels"]]); net = net if net.geom_type == "Polygon" else max(net.geoms, key=lambda g: g.area); self.nets.append((i, net, put))
            # what is printed on it, seen from the printed side: the templates are drawn from inside, so they are mirrored
            t = box.parts[i]["o"].data.materials[0].node_tree; g = next(n for n in t.nodes if n.type == "TEX_IMAGE").image; px = np.empty(g.size[0] * g.size[1] * 4, np.float32); g.pixels.foreach_get(px); q = Image.fromarray((px.reshape(g.size[1], g.size[0], 4) * 255).astype(np.uint8)).convert("RGB") # row 0 is the lowest one
            q = q.transpose(Image.FLIP_TOP_BOTTOM); m = Image.new("L", im.size, 0); md = ImageDraw.Draw(m); md.polygon([at(v) for v in net.exterior.coords], fill=255); [md.polygon([at(v) for v in h.coords], fill=0) for h in net.interiors]; q = q.rotate(turn, expand=True, resample=Image.BICUBIC); lay = Image.new("RGB", im.size, (255, 255, 255)); lay.paste(q, (round(x * k - q.width / 2), round((H - y) * k - q.height / 2))); im.paste(lay, (0, 0), m)
            if lines:
                for j, s in enumerate(p["panels"]):
                    if s["parent"] < 0 or not s["folds"]: continue
                    u, v = put(s["hinge"][0]), put(s["hinge"][1]); n = max(3, int(math.dist(u, v) / 4) | 1)
                    for e in range(0, n, 2): dr.line([at((u[0] + (v[0] - u[0]) * e / n, u[1] + (v[1] - u[1]) * e / n)), at((u[0] + (v[0] - u[0]) * (e + 1) / n, u[1] + (v[1] - u[1]) * (e + 1) / n))], fill=(150, 60, 76), width=5)
            dr.line([at(v) for v in net.exterior.coords], fill=(40, 36, 36), width=6)
        page = rect(0, 0, W, H); rest = page
        for _, net, _ in self.nets: rest = rest.difference(net.buffer(.12, join_style="mitre"))
        m = Mat("printed page", Roughness=.62, Specular_IOR_Level=.35); m.set(m.b, "Base_Color", m.n("TexImage", 0, {"image": texture("page", im)}, Vector=m.n("UVMap"))); m.bump(m.n("TexNoise", Vector=m.n("TexCoord", 3), Scale=900.0, Detail=3.0), .16, .00016)
        def make(name, P): v, f = flat(P, thick, thick); q = mesh(name, v, f); q.uv_layers.new(name="UVMap").data.foreach_set("uv", np.array([(v[i][0] * 1000 / W, v[i][1] * 1000 / H) for c in f for i in c], np.float32).ravel()); q.transform(Matrix.Translation((-W * .0005, -H * .0005, 0))); return obj(name, q, m.m)
        self.rest = make("left over", rest); self.net = [make("net", n) for _, n, _ in self.nets]; self.size = (W, H); self.thick = thick
    def way(self, i):
        """The line around one template, in metres on the page."""
        return [Vector((x * .001 - self.size[0] * .0005, y * .001 - self.size[1] * .0005, self.thick)) for x, y in self.nets[i][1].exterior.coords]
class Cut:
    """The cut that a blade leaves behind. It grows."""
    def __init__(self, way, wide=.0008):
        self.way = way; self.far = [0]
        for a, b in zip(way, way[1:]): self.far.append(self.far[-1] + (b - a).length)
        self.wide = wide; n = len(way); self.o = obj("cut", mesh("cut", [(0, 0, 0)] * (4 * (n - 1)), [(4 * i, 4 * i + 1, 4 * i + 2, 4 * i + 3) for i in range(n - 1)]), paint("cut", (.02, .02, .02), .9)); self.to(1)
    def at(self, k):
        d = k * self.far[-1]; i = min(len(self.way) - 2, max(0, int(np.searchsorted(self.far, d)) - 1)); l = self.far[i + 1] - self.far[i]; return self.way[i].lerp(self.way[i + 1], (d - self.far[i]) / l if l else 0), (self.way[i + 1] - self.way[i]).normalized()
    def to(self, k):
        d = k * self.far[-1]; v = []
        for i, (a, b) in enumerate(zip(self.way, self.way[1:])):
            e = min(1, max(0, (d - self.far[i]) / max(1e-9, self.far[i + 1] - self.far[i]))); q = a.lerp(b, e); s = (b - a).normalized().cross(Vector((0, 0, 1))) * self.wide / 2; z = Vector((0, 0, .00006)); v += [a - s + z, a + s + z, q + s + z, q - s + z]
        self.o.data.vertices.foreach_set("co", np.array(v, np.float32).ravel()); self.o.data.update()
def knife():
    """A scalpel with its tip at the origin, the edge towards -x, leaning back."""
    steel = paint("steel", (.62, .63, .65), .22, Metallic=1.0); alu = Mat("knurled", Base_Color=(.70, .71, .73, 1), Metallic=1.0, Roughness=.32); u = alu.n("TexCoord", 3); a = alu.n("TexWave", 1, {"bands_direction": "DIAGONAL"}, Vector=u, Scale=330.0); alu.bump(a, .35, .0004)
    blade = mesh("blade", [(0, s, 0) if i == 0 else (x, s * 1.0, z) for s in (-.00022, .00022) for i, (x, z) in enumerate(((0, 0), (.0062, .0230), (.0062, .0330), (.0, .0330), (-.0002, .0150)))], [(0, 1, 2, 3, 4), (9, 8, 7, 6, 5), (0, 5, 6, 1), (1, 6, 7, 2), (2, 7, 8, 3), (3, 8, 9, 4), (4, 9, 5, 0)]); body = lathe([(0, .028), (.0028, .028), (.0036, .032), (.0040, .044), (.0040, .062)], 32); grip = lathe([(.0040, .062), (.0044, .063), (.0044, .098), (.0040, .099)], 32); rest = lathe([(.0040, .099), (.0040, .150), (.0034, .152), (0, .152)], 32)
    for m in (body, grip, rest): m.transform(Matrix.Translation((.0031, 0, 0)))
    top = group("scalpel", obj("blade", blade, steel), obj("holder", body, steel), obj("grip", grip, alu.m), obj("handle", rest, steel)); return top
def mat(at=(0, 0, 0), w=.36, d=.30):
    """A cutting mat with its grid."""
    k = 5; W, H = int(w * 1000 * k), int(d * 1000 * k); im = Image.new("RGB", (W, H), (20, 74, 62)); q = ImageDraw.Draw(im)
    for i in range(0, int(w * 100) + 1): q.line((i * 10 * k, 0, i * 10 * k, H), fill=(74, 128, 114) if i % 5 == 0 else (38, 94, 81), width=3 if i % 5 == 0 else 2)
    for i in range(0, int(d * 100) + 1): q.line((0, i * 10 * k, W, i * 10 * k), fill=(74, 128, 114) if i % 5 == 0 else (38, 94, 81), width=3 if i % 5 == 0 else 2)
    m = Mat("cutting mat", Roughness=.55); m.set(m.b, "Base_Color", m.n("TexImage", 0, {"image": texture("grid", im)}, Vector=m.n("UVMap"))); m.bump(m.n("TexNoise", Vector=m.n("TexCoord", 3), Scale=1400.0), .3, .0002); q = slab(w, d, .003, .0008, 2); q.uv_layers.new(name="UVMap").data.foreach_set("uv", np.array([(q.vertices[i].co.x / w + .5, q.vertices[i].co.y / d + .5) for f in q.polygons for i in f.vertices], np.float32).ravel()); return obj("mat", q, m.m, at)

# MARK: the shots
FALL = lambda t, t0, h: h - 4.9 * max(0, t - t0) ** 2 # nothing falls faster than it does
class Table(Shot):
    GROUPS = ("steady",); LAMPS = [Vector((-1.5, -.45, 1.35)), Vector((-60, -24, 44))]; LONG = {"hook": 3.3, "plain": .9, "get": 2.3, "cut": 2.3, "fold": 3.4, "hexcut": .62, "hex": 1.7, "drawercut": .62, "drawer": 1.7, "roundcut": .62, "round": 1.7, "all": 2.3, "stars": 2.9, "card": 3.4}
    def __init__(self, name):
        self.name = name; s = self.s = clean(); self.boxes = {}; self.moving = []; self.tree = []; room2(); bars(); w = s.world.node_tree.nodes["Background"]; w.inputs[0].default_value = (1, .95, .88, 1); w.inputs[1].default_value = .30
        light("AREA", self.LAMPS[0], (0, 0, 0), 20, (.93, .97, 1), .9); l = bpy.data.lights.new("sun", "SUN"); l.energy = 3.4; l.angle = .022; l.color = (1, .86, .68); o = link(bpy.data.objects.new("sun", l)); o.rotation_euler = (-self.LAMPS[1]).to_track_quat("-Z", "Y").to_euler()
        getattr(self, name)()
        for o in bpy.data.objects: o.lightgroup = "steady"
        s.world.lightgroup = "steady"; bpy.context.view_layer.lightgroups.add(name="steady")
    def near(self, d=.44, up=.215, to=.052, lens=40, f=4.0, x=0): self.cam((x + .012, -d, up), (x, .06, to), lens, f, (x, -.01, .02))
    def goods(self, n):
        """What goes into each box."""
        b = self.boxes[n]
        if n == "gift":
            c = paint("satin inside", (.90, .86, .80), .8); q = cushion([(-.0375, -.0255), (.0375, -.0255), (.0375, .0255), (-.0375, .0255)], .010, c); q.location.z = .0052; p = perfume(); p.location = (-.0115, 0, .0104); p.rotation_euler = (0, 0, -math.pi / 2); return group("gift inside", q, p)
        if n == "hex": return group("in hex", candle((0, 0, 0), .031, .072))
        if n == "drawer":
            out = []; cols = ((.78, .28, .34), (.60, .66, .34), (.88, .70, .28), (.60, .46, .70), (.86, .62, .52), (.28, .14, .09)); g = random.Random(4)
            for i, c in enumerate(cols): m = macaron(c); m.location = ((-.0232, .0232)[i % 2], (i // 2 - 1) * .0452, 0); m.rotation_euler = (0, 0, g.uniform(0, 6)); out.append(m)
            return group("in drawer", *out)
        out = []
        for i in range(7): m = truffle(i); a = 2 * math.pi * i / 6; m.location = (0, 0, 0) if i == 6 else (.0262 * math.cos(a), .0262 * math.sin(a), 0); out.append(m)
        return group("in round", *out)
    def hook(self): self.parcel = carton(); self.bow = bow(); [baked(o) for o in self.bow.children]; self.move(self.parcel, self.bow); self.hook_()
    def hook_(self): vase((-.40, .47, 0)); self.cam((.02, -1.02, .56), (0, .06, .135), 38, 5.6, (0, -.1, .1))
    def plain(self): self.parcel = carton(); self.move(self.parcel); self.hook_()
    def get(self):
        self.box("gift", False); b = self.boxes["gift"]; self.page = Page(b, (210, 297), {0: (105, 210, 0), 1: (105, 74, 0)}); b.show(False); self.sheet = group("sheet", self.page.rest, *self.page.net); p = phone(f"{work}/ui-{LANG}.png"); p.location = (-.054, -.050, .0008); p.rotation_euler = (0, 0, math.radians(7)); self.move(self.sheet); vase((-.27, .47, 0)); self.cam((.010, -.47, .37), (.012, .160, 0), 40, 5.6, (0, .02, 0))
    def cut(self):
        self.box("gift", False); b = self.boxes["gift"]; self.page = Page(b, (210, 297), {0: (105, 210, 0), 1: (105, 74, 0)}); b.show(False); self.mat = mat((0, .07, 0), .44, .36); self.sheet = group("sheet", *self.page.net); self.waste = group("waste", self.page.rest); self.line = Cut(self.page.way(0)); self.line.o.parent = self.sheet; self.knife = knife(); self.move(self.waste, self.knife, self.line.o); self.pose(0); vase((-.30, .50, 0)); self.cam((.03, -.42, .36), (.0, .235, 0), 42, 4.0, (0, .07, 0))
    def packed(self, n, turn, d=.44, up=.215, to=.052):
        self.b = self.box(n, False); self.turn = turn; self.gift = self.goods(n); self.move(self.gift, *[p["o"] for p in self.b.parts]); vase((-.27, .45, 0)); self.near(d, up, to)
    def fold(self): self.packed("gift", -24, d=.365, up=.21, to=.050)
    def hex(self): self.packed("hex", 12, d=.44, up=.225, to=.066)
    def drawer(self): self.packed("drawer", 28, d=.47, up=.26, to=.045)
    def round(self): self.packed("round", 0, d=.39, up=.215, to=.045)
    def left(self, n, size, places):
        """What is left over of the printed sheet is pulled away."""
        b = self.box(n, False); self.page = Page(b, size, places, lines=False); b.show(False); self.nets = group("nets", *self.page.net); self.waste = group("waste", self.page.rest); self.nets.matrix_world = self.P = Matrix.Translation((0, .075, .0003)) @ Matrix.Rotation(math.radians(5), 4, "Z"); self.move(self.waste); vase((-.33, .47, 0)); k = max(size[0], size[1] * .9) / 300
        self.cam((.015, .075 - .60 * k, .47 * k), (0, .075 + .19 * k, 0), 40, 5.6, (0, .06, 0))
    def hexcut(self): self.left("hex", (250, 252), {0: (125, 126, 0)})
    def drawercut(self): self.left("drawer", (190, 232), {1: (95, 116, 0)})
    def roundcut(self): self.left("round", (300, 196), {0: (150, 170, 0), 2: (150, 134, 0), 1: (88, 58, 0), 3: (204, 58, 0)})
    PLACES = {"gift": ((-.030, -.055, 0), -22), "hex": ((.085, .045, 0), 10), "drawer": ((-.085, .060, 0), 24), "round": ((.075, -.075, 0), 0)}
    def all(self):
        for n, p in self.PLACES.items(): self.box(n, False); self.boxes[n].place(*p)
        vase((-.27, .45, 0)); self.near(.55, .29, .050)
    def card(self): self.all(); self.near(.56, .235, .088, 40, 2.4)
    def stars(self):
        self.b = self.box("gift", False); self.turn = -24; self.gift = self.goods("gift"); self.b.show(False, [1]); vase((-.27, .45, 0)); self.near(.365, .21, .062); M = self.b.place((0, 0, 0), self.turn); self.gift.matrix_world = Matrix.Translation((0, 0, .0006)) @ Matrix.Rotation(math.radians(self.turn), 4, "Z"); gold = Mat("gold paper", Base_Color=(.98, .60, .085, 1), Metallic=.35, Roughness=.34); gold.bump(gold.n("TexNoise", Vector=gold.n("TexCoord", 3), Scale=600.0), .2, .0002); self.stars_ = []
        for i in range(5): o = obj("star", biscuit(star2(.0128, .5), .0010, .0002), gold.m); self.stars_.append(o)
        self.move(*self.stars_)
    def pose(self, t):
        n = self.name
        if n in ("hook", "plain"):
            # it falls the last 12 cm, tips over one edge, and lies; the bow comes after it
            z = FALL(t, 0, .12); hit = math.sqrt(.12 / 4.9); r = 0
            if z < 0: u = t - hit; z = 0; r = math.radians(3.4) * abs(math.sin(math.pi * u / .16)) * math.exp(-u * 9) if u < .48 else 0
            w = .15; edge = Matrix.Translation((w, 0, 0)) @ Matrix.Rotation(r, 4, "Y") @ Matrix.Translation((-w, 0, 0)); self.parcel.matrix_world = Matrix.Translation((0, 0, z)) @ Matrix.Rotation(math.radians(-17), 4, "Z") @ edge
            if n == "plain": return
            z = FALL(t, .98, .26); hit = .98 + math.sqrt(.26 / 4.9)
            if z < 0: u = t - hit; z = .006 * abs(math.sin(math.pi * u / .13)) * math.exp(-u * 12) if u < .39 else 0
            self.bow.matrix_world = Matrix.Translation((-.010, -.012, .1570 + z)) @ Matrix.Rotation(math.radians(20 + 26 * (1 - part(t, .98, hit))), 4, "Z")
            for o in self.bow.children: o.hide_render = t < .8
        if n == "get": g = 1 - (1 - part(t, .45, 1.15)) ** 3; self.sheet.matrix_world = Matrix.Translation((.066 + .44 * (1 - g), .165 + .05 * (1 - g), .0004)) @ Matrix.Rotation(math.radians(-9 - 16 * (1 - g)), 4, "Z") @ Matrix.Scale(1, 4)
        if n == "cut":
            M = Matrix.Translation((0, .085, .0032)) @ Matrix.Rotation(math.radians(4), 4, "Z") @ Matrix.Translation((0, -.0315, 0)); self.sheet.matrix_world = M; k = .74 + .26 * soft(part(t, 0, 1.45)); self.line.to(k); p, d = self.line.at(k); self.kd = getattr(self, "kd", d); a = 0; w = 0
            for j in range(-6, 7): q = self.line.at(min(1, max(0, k + j * .011)))[1]; a += q.x; w += q.y # it turns long before the corner, not in it
            a = math.atan2(w, a); lift = part(t, 1.47, 1.8); self.knife.matrix_world = M @ Matrix.Translation(p + Vector((0, 0, -.0002 + .16 * lift ** 1.5))) @ Matrix.Rotation(a, 4, "Z") @ Matrix.Rotation(math.radians(28), 4, "X") @ Matrix.Rotation(math.radians(-38), 4, "Y") @ Matrix.Rotation(math.pi, 4, "Z")
            for o in self.knife.children: o.hide_render = lift >= 1
            g = part(t, 1.72, 2.25) ** 1.8; self.waste.matrix_world = M @ Matrix.Translation((.55 * g, 0, .0005 + .035 * min(1, g * 12))) @ Matrix.Rotation(math.radians(-7 * min(1, g * 6)), 4, "Y")
        if n in ("fold", "hex", "drawer", "round"): self.pack(n, t)
        if n.endswith("cut") and n != "cut": g = part(t, .03, .50) ** 1.5; self.waste.matrix_world = self.P @ Matrix.Translation((.62 * g, 0, .0004 + .04 * min(1, g * 10))) @ Matrix.Rotation(math.radians(-6 * min(1, g * 6)), 4, "Y")
        if n == "stars": # five stars lie in the box; one after the other they fly up and stand in a row
            C = Vector((self.s.camera.location)); g = random.Random(6)
            for i, o in enumerate(self.stars_):
                side, turn, spin = g.uniform(-.016, .016), g.uniform(0, 6), g.choice((-1, 1)) * g.uniform(3, 5); a = .10 + .20 * (4 - i); u = part(t, a, a + .75); k = 1 - (1 - u) ** 2.6; A = Vector((.010 * (i - 2) * .8, side * .5, .0338 + .0013 * (4 - i) * 0 + .0013 * i)); B = Vector((-.0045 + .0252 * (i - 2), .012, .1460 + .0012 * math.sin(t * 2.4 + i * 1.3) * u))
                P = A.lerp(B, k); P.z = A.z + (B.z - A.z) * (1 - (1 - min(1, u * 1.15)) ** 2.2); F = (C - P).normalized().to_track_quat("Z", "Y"); q = Matrix.Rotation(turn, 3, "Z").to_quaternion(); w = soft(min(1, u * 1.1)); o.matrix_world = Matrix.Translation(P) @ (q.slerp(F @ Matrix.Rotation(math.radians((-6, 4, -3, 5, -4)[i]), 3, "Z").to_quaternion(), w) @ Matrix.Rotation(spin * (1 - w) * w * 4 * .35, 3, "Y").to_quaternion()).to_matrix().to_4x4()
    def pack(self, n, u):
        """The box folds around what is in it, and the lid lands."""
        M = self.b.place((0, 0, 0), self.turn); self.gift.matrix_world = Matrix.Translation((0, 0, .0006 if n != "round" else .0022)) @ Matrix.Rotation(math.radians(self.turn), 4, "Z")
        def lid(a, b, parts, high=.20):
            k = pow(1 - part(u, a, b), 2.2); s = max(0, k * high - .045) / high; W = Matrix.Translation((.04 * s, 0, high * k)) @ M @ Matrix.Rotation(math.radians(11) * s, 4, "Y")
            for q in parts: self.b.parts[q]["o"].matrix_world = W
            self.b.show(u > a, parts)
        if n == "fold": self.b.pose(0, .6 * soft(part(u, .15, 1.75)), True); lid(1.80, 2.45, [1])
        if n == "hex": self.b.pose(0, .5 * (.25 + .75 * soft(part(u, 0, .82))), True); lid(.80, 1.28, [1])
        if n == "round": self.b.pose(0, .48 * (.25 + .75 * soft(part(u, 0, .72))), True); lid(.74, 1.24, [2, 3])
        if n == "drawer":
            self.b.pose(1, .5 * (.25 + .75 * soft(part(u, 0, .62))), True); k = pow(1 - part(u, .60, 1.28), 2.2); slide = Matrix.Rotation(math.radians(self.turn), 4, "Z") @ Matrix.Translation((0, .30 * k, 0)) @ Matrix.Rotation(-math.radians(self.turn), 4, "Z"); self.b.parts[0]["o"].matrix_world = slide @ M; self.b.show(u > .60, [0])
if __name__ == "__main__": run(Table)
