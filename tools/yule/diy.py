"""The DIY film from the pictures of craft.py: seven boxes, one after the other, no words but what they are called.
  diy.py <folder with the pictures> <out.mp4> [scale] [every so many frames]        diy.py <folder> <out.png> <scale> at <seconds> …"""
import json, math, os, subprocess, sys
from concurrent.futures import ProcessPoolExecutor
import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy.ndimage import gaussian_filter
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(1, HERE + "/..")
import sound
from develop import picture, read
from plan import ALL, BEAT, CARD, END, FPS, HOOK, ORDER, SHOTS, STILL, drawn, start
work, out = sys.argv[1:3]; K = float(sys.argv[3]) if len(sys.argv) > 3 else 1; STEP = int(sys.argv[4]) if len(sys.argv) > 4 and sys.argv[4].isdigit() else 1
W, H = round(1080 * K), round(1920 * K); N = int(END * BEAT * FPS); WHITE, YELLOW = (255, 253, 247), (255, 214, 92); HUGE, BIG, SMALL, TINY = 200, 134, 60, 34
part = lambda t, a, b: min(1, max(0, (t - a) / (b - a)))
# before anything else: all seven, as they close
PEEK = HOOK * BEAT / 7; SHUT = {"gift": 4.80, "pillow": 3.12, "popcorn": 3.30, "pyramid": 2.52, "cracker": 3.10, "milk": 3.94, "house": 3.56}; FIRST = ["popcorn", "pyramid", "house", "cracker", "milk", "pillow", "gift"]
A, C = END - CARD - ALL, END - CARD
CUTS = [(n, i * PEEK, SHUT[n]) for i, n in enumerate(FIRST)] + [(n, start(n) * BEAT, 0) for n in ORDER] + [("all", A * BEAT, 0), ("card", C * BEAT, 0)]
WORDS = [(0, HOOK, 168, HUGE, WHITE, "7 DIY boxes"), (0, HOOK, 372, BIG, YELLOW, "1 sheet each")] # from beat, to beat, y, size, colour, line
for i, n in enumerate(ORDER): b = start(n); e = b + SHOTS[n]["long"]; WORDS += [(b, e, 168, BIG, YELLOW, f"{i + 1}"), (b, e, 168, BIG, WHITE, SHOTS[n]["title"], 118)]
WORDS += [(A, C, 168, BIG, WHITE, "Which one first?"), (C, END, 150, BIG + 10, WHITE, "50+ templates"), (C + 1, END, 312, BIG + 10, YELLOW, "Foldsmith"), (C + 2.5, END, 500, TINY, WHITE, "Free on the App Store, with the gift box."), (C + 2.5, END, 544, TINY, WHITE, "All others: one purchase, no subscription.")]
faces = {}
def font(size):
    if size not in faces: faces[size] = ImageFont.truetype(f"{HERE}/../../Foldsmith/Fonts/FunnelDisplay-{'Medium' if size > 40 else 'Regular'}.ttf", round(size * K))
    return faces[size]
def fit(size, text, room=944):
    while font(size).getlength(text) > room * K: size -= 1
    return font(size)
def light(n, f):
    """One drawn picture. The two last shots stand still."""
    f = drawn(n, f)
    while not os.path.exists(f"{work}/{n}/{f:03d}.exr") and f > 0: f -= 1 # in a draft not every one is there
    c = read(f"{work}/{n}/{f:03d}.exr"); return next(iter(c.values()))[..., :3]
def page(img):
    """The page in the App Store on the phone, as sharp as it is."""
    q = [(x * img.width, y * img.height) for x, y in json.load(open(f"{work}/screen.json"))]; s = Image.open(f"{work}/store.png").convert("RGB"); w, h = s.size; M, v = [], []
    for (X, Y), (x, y) in zip(q, ((0, 0), (w, 0), (w, h), (0, h))): M += [[X, Y, 1, 0, 0, 0, -x * X, -x * Y], [0, 0, 0, X, Y, 1, -y * X, -y * Y]]; v += [x, y]
    c = np.linalg.solve(np.array(M, float), np.array(v, float)); m = Image.new("L", (w, h), 0); ImageDraw.Draw(m).rounded_rectangle((3, 3, w - 4, h - 4), 143, fill=255)
    near = max(1.0, w / math.dist(q[0], q[1])); s = Image.fromarray(np.stack([gaussian_filter(np.asarray(s, np.float32)[..., k], near * .42) for k in range(3)], -1).round().astype(np.uint8)); m = m.filter(__import__("PIL.ImageFilter", fromlist=["x"]).GaussianBlur(near * .5)); img = img.copy(); img.paste(s.transform(img.size, Image.PERSPECTIVE, c, Image.BICUBIC), (0, 0), m.transform(img.size, Image.PERSPECTIVE, c, Image.BICUBIC)); return img
def frame(f):
    t = f / FPS; i = max(j for j, c in enumerate(CUTS) if c[1] <= t + 1e-6); n, t0, a0 = CUTS[i]; d = t - t0; long = (CUTS[i + 1][1] if i + 1 < len(CUTS) else END * BEAT) - t0
    last = 0 if n in ("all", "card") else int(SHOTS[n]["long"] * BEAT * FPS + .5) - 1; a = light(n, min(last, int(round((a0 + d) * FPS)))); y = np.linspace(0, 1920, a.shape[0])[:, None, None]; a = a * (1 - .20 * np.clip(1 - (y - 420) / 330, 0, 1) ** 1.2).astype(np.float32)
    img = Image.fromarray(picture(a.astype(np.float32), .42, k=.6, sat=1.16)); img = page(img) if n == "card" else img; k = img.height / H
    z = 1.010 + (.045 * part(d, 0, long) if n in ("all", "card") else .03 * part(d, 0, long) if i < 7 else .045 * part(d, STILL[n], long) ** .8 if d > STILL[n] else 0); cx, cy = W / 2, H * .6; ox = 1.4 * K * math.sin(t * 1.7 + i); oy = 1.2 * K * math.sin(t * 1.3 + 1 + i); img = img.transform((W, H), Image.AFFINE, (k / z, 0, (cx - (cx + ox) / z) * k, 0, k / z, (cy - (cy + oy) / z) * k), Image.BICUBIC)
    g = gaussian_filter(np.random.default_rng(f).normal(0, 1, (H, W)).astype(np.float32), .6) * 2.6; b = np.asarray(img, np.float32); l = b.mean(2) / 255; img = Image.fromarray(np.clip(b + (g * (.4 + 2.4 * l * (1 - l)))[..., None], 0, 255).astype(np.uint8)).convert("RGBA")
    for s, e, y, size, col, text, *x in WORDS:
        s *= BEAT; e *= BEAT; x = 76 + (x[0] if x else 0)
        if not s - 1e-6 <= t < e - 1e-6: continue
        u = 1 if s == 0 else 1 - (1 - min(1, (t - s + 1 / FPS) / .2)) ** 3; ft = fit(size, text, 1080 - 60 - x)
        lay = Image.new("RGBA", (W, round((size * 1.5 + 120) * K)), (0, 0, 0, 0)); ImageDraw.Draw(lay).text((x * K, (size * .1 + 60) * K), text, font=ft, fill=col + (255,)); al = np.asarray(lay)[..., 3].astype(np.float32); sh = np.maximum(gaussian_filter(al, 7 * K) * .34, np.minimum(gaussian_filter(al, 18 * K) * .8, 255 * .26))
        black = Image.fromarray(np.dstack([np.zeros_like(al)] * 3 + [np.clip(sh * u, 0, 255)]).astype(np.uint8), "RGBA"); lay.putalpha(Image.fromarray((al * u).astype(np.uint8))); at = (0, max(0, round((y - 60 + 22 * (1 - u)) * K))); img.alpha_composite(black, at); img.alpha_composite(lay, at)
    return img.convert("RGB").tobytes()

def score(path):
    s = sound; T = s.Track(END * BEAT); b0 = HOOK; T.bed(BEAT, END, [(0, "pk"), (HOOK, "pbs"), (start("pillow"), "pbskc"), (start("milk"), "pbskc"), (A, "pbs"), (C, "pbskc"), (END - 3, "p")], 62, .62)
    for i in range(7): T.put(i * PEEK, s.knock(.55, 190 + 34 * i)); T.put(i * PEEK, s.pluck(79 + (0, 2, 4, 7, 9, 12, 16)[i], .26)); T.put(max(0, i * PEEK - .05), s.swish(.16, 900, 6000, .16))
    for n in ORDER:
        b, P = start(n) * BEAT, SHOTS[n]
        if "cut" in P: T.put(b, s.knife(P["cut"][1], .36))
        T.put(b + P["waste"], s.swish(.42, 900, 7000, .34), .4)
        for (u, x), (v, y) in zip(P["fold"], P["fold"][1:]): # paper whenever it folds, and a tap when the fold is done
            if y > x: T.put(b + u, s.paper(v - u, .52)); T.put(b + v - .06, s.knock(.30, 260))
        for q in ("glue", "roof"):
            if q in P: a, e, _ = P[q]; T.put(b + a, s.swish(e - a, 1800, 5200, .10)); T.put(b + a + .02, s.tick(.14))
        g = b + P["goods"]
        if n == "gift": T.put(g + .13, s.thud(.7, 110)); T.put(g + .15, s.pluck(84, .22))
        if n == "pillow": T.put(g, s.swish(.5, 500, 3800, .24)); T.put(g + .46, s.knock(.4, 240))
        if n == "popcorn":
            r = np.random.default_rng(2)
            for k in range(60): T.put(g + .20 + 1.15 * (k / 60) ** .8, s.knock(float(r.uniform(.10, .26)), float(r.uniform(420, 900))), float(r.uniform(-.4, .4)))
        if n == "pyramid": T.put(g + .15, s.thud(.45, 150)); T.put(g + .16, s.pluck(86, .2))
        if n == "cracker":
            for k in range(3): T.put(g + .15 * k, s.swish(.5, 200, 1200, .16), -.3); T.put(g + .15 * k + .46, s.knock(.42, 330 + 60 * k))
        if n in ("milk", "house"):
            for k in range(3): T.put(g + (.13 if n == "milk" else .15) * k + .17, s.knock(.40, 210 + 45 * k))
        if "tie" in P: T.put(b + P["tie"], s.swish(.22, 1200, 7000, .18)); T.put(b + P["tie"] + .10, s.pluck(88, .22)); T.put(b + P["tie"] + .18, s.pluck(91, .2))
        done = P["fold"][-1][0]; T.put(b + done, s.thud(.75, 92)); T.put(b + done + .02, s.pluck(84, .30)); T.put(b + done + .10, s.pluck(88, .24))
    T.put(A * BEAT, s.swish(.3, 400, 3000, .16)); T.put(C * BEAT, s.swish(.35, 500, 4200, .2)); T.put(C * BEAT + .03, s.pluck(84, .3)); T.put((C + 1) * BEAT, s.pluck(88, .26)); T.put((C + 1) * BEAT + .1, s.pluck(91, .24)); T.write(path, .8)

if __name__ == "__main__":
    if len(sys.argv) > 4 and sys.argv[4] == "at":
        at = [float(q) for q in sys.argv[5:]]
        with ProcessPoolExecutor(4) as pool: im = [Image.frombytes("RGB", (W, H), b) for b in pool.map(frame, [int(round(q * FPS)) for q in at])]
        n = min(len(im), 9); s = Image.new("RGB", (W * n, H * -(-len(im) // n))); [s.paste(q, (W * (i % n), H * (i // n))) for i, q in enumerate(im)]; s.save(out); sys.exit()
    wav = out[:-4] + ".wav"; score(wav)
    if out.endswith(".wav"): sys.exit()
    enc = subprocess.Popen(["ffmpeg", "-y", "-loglevel", "error", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", f"{W}x{H}", "-r", str(FPS / STEP), "-i", "-", "-i", wav, "-vf", "scale=out_color_matrix=bt709:out_range=tv", "-c:v", "libx264", "-profile:v", "high", "-pix_fmt", "yuv420p",
        "-crf", "17", "-preset", "medium", "-colorspace", "bt709", "-color_primaries", "bt709", "-color_trc", "bt709", "-color_range", "tv", "-af", "loudnorm=I=-15:TP=-1.5:LRA=11", "-ar", "48000", "-c:a", "aac", "-b:a", "192k", "-shortest", "-movflags", "+faststart", out], stdin=subprocess.PIPE)
    with ProcessPoolExecutor(4) as pool:
        for b in pool.map(frame, range(0, N, STEP), chunksize=8): enc.stdin.write(b)
    enc.stdin.close(); assert enc.wait() == 0; print(out, os.path.getsize(out) // 1024, "KB", round(N / FPS, 2), "s")
