"""Puts the New Year film together: the drawn pictures, lamps that blink, fireworks, words and sound.
  film.py <folder with the pictures> <out.mp4> [scale] [every so many frames]        film.py <folder> <out.png> <scale> at <seconds> …"""
import math, os, subprocess, sys, wave
from concurrent.futures import ProcessPoolExecutor
import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy.ndimage import gaussian_filter
from develop import read, picture

HERE = os.path.dirname(os.path.abspath(__file__)); FONTS = HERE + "/../../Foldsmith/Fonts/FunnelDisplay-"; FPS = 30
work, out = sys.argv[1:3]; K = float(sys.argv[3]) if len(sys.argv) > 3 else 1; W, H = round(1080 * K), round(1920 * K); STEP = int(sys.argv[4]) if len(sys.argv) > 4 and sys.argv[4].isdigit() else 1
BEAT = 37 / 60 # everything changes on the music
CUTS = [("hook", 0), ("car", 5), ("cookies", 11), ("candle", 17), ("rest", 23), ("ring", 27), ("midnight", 33), ("card", 38)]; END = 43.6 * BEAT; N = int(END * FPS)
AT = {n: b * BEAT for n, b in CUTS}; STOPS = {"hook": 1.05, "midnight": 1.05, "car": .9, "cookies": .9, "candle": .9, "rest": .85, "ring": .8, "card": .4}
WHITE, YELLOW, BIG, SMALL = (255, 252, 245), (255, 214, 110), 136, 60
WORDS = [ # from, to (after the start of its picture; None: until the next one), y, size, colour, line
    ("hook", 0, None, 190, SMALL, YELLOW, "New Year's Eve, 6 pm."), ("hook", 0, None, 262, BIG, WHITE, "All the gifts."), ("hook", 0, None, 398, BIG, WHITE, "Not one box."),
    ("car", 0, None, 190, SMALL, YELLOW, "6:20 pm"), ("car", .08, None, 262, BIG, WHITE, "For Leo, 6."),
    ("cookies", 0, None, 190, SMALL, YELLOW, "7:05 pm"), ("cookies", .08, None, 262, BIG, WHITE, "For next door."),
    ("candle", 0, None, 190, SMALL, YELLOW, "7:40 pm"), ("candle", .08, None, 262, BIG, WHITE, "For Grandma."),
    ("rest", 0, None, 190, SMALL, YELLOW, "9:30 pm"), ("rest", .08, None, 262, BIG, WHITE, "For everyone"), ("rest", .16, None, 398, BIG, WHITE, "else."),
    ("ring", 0, None, 190, SMALL, YELLOW, "11:52 pm"), ("ring", .08, None, 262, BIG, WHITE, "One more."), ("ring", 2 * BEAT, None, 398, BIG, WHITE, "A tiny one."),
    ("midnight", 0, None, 190, SMALL, YELLOW, "Midnight"), ("midnight", 1.5 * BEAT, None, 262, BIG, WHITE, "She said yes."),
    ("card", .15, None, 190, 150, WHITE, "Foldsmith"), ("card", .35, None, 366, SMALL, WHITE, "Box templates in any size,"), ("card", .42, None, 432, SMALL, WHITE, "to print or cut."),
    ("card", 1.0 * BEAT + .1, None, 522, SMALL, YELLOW, "Free on the App Store"), ("card", 1.6 * BEAT, None, 612, 34, WHITE, "Most of these boxes come with the full version."), ("card", 1.6 * BEAT, None, 654, 34, WHITE, "One purchase, no subscription.")]
part = lambda t, a, b: min(1, max(0, (t - a) / (b - a)))

# MARK: the lamps. Each kind has its own slow rhythm, none of them ever goes out or jumps
def lamps(t):
    w = lambda p, q, lo: lo + (1 - lo) * (.5 + .5 * math.sin(2 * math.pi * (t / p + q))) ** 1.4
    on = lambda a: .03 + .97 * part(t, a, a + .09) # somebody has just plugged the tree in
    return {"steady": .42 + .58 * on(.40), "gold": 1.18 * w(2 * BEAT, .1, .35) * on(.40), "red": 1.18 * w(3 * BEAT, .55, .30) * on(.56), "blue": 1.25 * w(2.5 * BEAT, .8, .30) * on(.72), "window": 1}
_have = {}
def plate(n):
    if n not in _have:
        for k in list(_have): del _have[k]
        c = read(f"{work}/{n}-plate.exr"); p = {k: c[k][..., :3] for k in ("steady", "gold", "red", "blue", "window")}; e = f"{work}/{n}-empty.exr"
        _have[n] = p, (next(iter(read(e).values()))[..., :3] if os.path.exists(e) else None), {}, (np.load(f"{work}/{n}-pane.npz")["a"].astype(np.float32) if os.path.exists(f"{work}/{n}-pane.npz") else None)
    return _have[n]
def moving(n, f):
    """What moves in this picture: where, colour, how much of it covers. The last one that was drawn stays."""
    f0 = f
    while f >= 0:
        q = f"{work}/{n}/{f:03d}.npz"
        if os.path.exists(q):
            z = np.load(q)
            if "none" in z: return None
            if "rgb" in z: return z["at"], z["rgb"].astype(np.float32), z["a"].astype(np.float32)
        f -= 1
    return None

# MARK: midnight behind the window
ROCKETS = [(.02, .085, .20, 1.0, (1, .62, .22)), (.42, .135, .10, .85, (.95, .25, .35)), (.80, .045, .11, .8, (.45, .72, 1)), (1.22, .115, .23, 1.05, (1, .80, .42)), (1.65, .06, .07, .8, (.98, .35, .6)), (2.05, .13, .14, .95, (.5, 1, .68)), (2.42, .05, .22, .9, (1, .62, .25))]
def sky(t, shape):
    h, w = shape; a = np.zeros((h, w, 3), np.float32); light = np.zeros(3)
    for k, (t0, x, y, size, col) in enumerate(ROCKETS):
        d = t - t0
        if d <= 0 or d > 1.7: continue
        g = np.random.default_rng(k); n = 120; an = g.uniform(0, 2 * np.pi, n); up = g.uniform(-1, 1, n); sp = np.sqrt(1 - up ** 2) * g.uniform(.86, 1.05, n); c = np.array(col); light += c * math.exp(-d * 3.2)
        for back in range(9): # each spark with the trail behind it
            e = d - back * .022
            if e <= 0: continue
            r = .118 * size * (1 - math.exp(-e * 3.4)) / 1; px = (x + r * sp * np.cos(an)) * w; py = (y * h + r * w * sp * np.sin(an) * 1.0 + .035 * h * e * e * .55)
            b = 5.0 * math.exp(-d * 1.9) * (1 - back / 9) ** 1.5 * (1 - part(d, 1.2, 1.7)) * (g.uniform(.5, 1, n) if d < .9 else g.uniform(.1, 1.3, n)); v = c ** 1.5 * (1 - math.exp(-d * 16)) + np.ones(3) * math.exp(-d * 16)
            i, j = px.astype(int), py.astype(int); ok = (i >= 0) & (i < w - 1) & (j >= 0) & (j < h - 1); fx, fy = (px - i)[ok], (py - j)[ok]; i, j, b = i[ok], j[ok], b[ok] * (w / 1080 + .3)
            for di, dj, q in ((0, 0, (1 - fx) * (1 - fy)), (1, 0, fx * (1 - fy)), (0, 1, (1 - fx) * fy), (1, 1, fx * fy)): np.add.at(a, (j + dj, i + di), (b * q)[:, None] * v)
    s = w / 1080; a = np.stack([gaussian_filter(a[..., c], 1.1 * s) * 1.5 + gaussian_filter(a[..., c], 7 * s) * 2.6 for c in range(3)], -1); return a, light

# MARK: one picture
faces = {}
def font(size, heavy=True):
    if (size, heavy) not in faces: faces[size, heavy] = ImageFont.truetype(f"{FONTS}{'Medium' if heavy else 'Regular'}.ttf", round(size * K))
    return faces[size, heavy]
def shade(n, h):
    """Darker at the top, so that words can be read over lamps."""
    y = np.linspace(0, 1920, h)[:, None, None]; low = {"hook": 640, "card": 820}.get(n, 640); k = {"card": .60}.get(n, .58); return 1 - k * np.clip(1 - (y - 330) / (low - 330), 0, 1) ** 1.3
def frame(f):
    t = f / FPS; n = [q for q, b in CUTS if b * BEAT <= t + 1e-6][-1]; i = [q for q, _ in CUTS].index(n); d = t - AT[n]; long = (CUTS[i + 1][1] * BEAT if i + 1 < len(CUTS) else END) - AT[n]
    p, empty, _, pane = plate(n); L = lamps(t); a = sum(L[k] * p[k] for k in p)
    m = moving(n, int(round(d * FPS))) if empty is not None else None
    if m is not None: # the shadow darkens the finished picture, the thing itself is laid over it
        (x, y), c, al = m; h, w = al.shape; s = (slice(y, y + h), slice(x, x + w)); B = empty[s]; P = a[s]; Q = a.shape[0] / 1920; q = np.clip(1 - al, 0, 1); r = np.clip(c / np.maximum(B, 1e-4), 0, 1.25); k = (al < .02).astype(np.float32); g = max(1.0, 2.2 * Q)
        soft = np.stack([gaussian_filter(r[..., z] * k, g) for z in range(3)], -1) / np.maximum(gaussian_filter(k, g), 1e-3)[..., None]; r = np.where(al[..., None] < .02, r, np.minimum(soft, 1.25))
        e = np.ones((h, w), np.float32); z = max(2, int(14 * Q)); ramp = np.linspace(0, 1, z) # nothing may be seen of the edge of the piece
        if y > 0: e[:z] *= ramp[:, None]
        if y + h < a.shape[0]: e[-z:] *= ramp[::-1, None]
        if x > 0: e[:, :z] *= ramp[None]
        if x + w < a.shape[1]: e[:, -z:] *= ramp[None, ::-1]
        r = 1 + (r - 1) * e[..., None]; a = a.copy(); a[s] = np.maximum(c + q[..., None] * r * (P - B), 0) * e[..., None] + P * (1 - e[..., None])
    if n == "midnight" and pane is not None: s, light = sky(d, a.shape[:2]); a = a + s * pane[..., None] + p["window"] * (light * 1.1).astype(np.float32)
    stops = STOPS[n]; a = a * shade(n, a.shape[0]).astype(np.float32);
    img = Image.fromarray(picture(a.astype(np.float32), stops, sat=1.06)); k = img.height / H # drawn a little smaller than shown
    # the camera goes in slowly, and is held in a hand
    z = 1.012 + .040 * part(d, 0, long); ox = (4.0 * math.sin(t * 1.7 + i) + 2.0 * math.sin(t * 3.1 + 2 * i)) * K; oy = (3.6 * math.sin(t * 1.3 + 1 + i) + 1.8 * math.sin(t * 2.7)) * K; cx, cy = W / 2, H * .64
    img = img.transform((W, H), Image.AFFINE, (k / z, 0, (cx - (cx + ox) / z) * k, 0, k / z, (cy - (cy + oy) / z) * k), Image.BICUBIC)
    g = gaussian_filter(np.random.default_rng(f).normal(0, 1, (H, W)).astype(np.float32), .6) * 5.2; b = np.asarray(img, np.float32); l = b.mean(2) / 255; img = Image.fromarray(np.clip(b + (g * (.35 + 2.6 * l * (1 - l)))[..., None], 0, 255).astype(np.uint8)).convert("RGBA") # grain, as in any film taken in the evening
    for s, b, e, y, size, col, text in WORDS:
        if s != n or d < b - 1e-6: continue
        age = 9 if f < 2 or n == "hook" else d - b + 1 / FPS; u = 1 - (1 - min(1, age / .22)) ** 3; ft = font(size, size > 40); lay = Image.new("RGBA", (W, round(size * 1.5 * K)), (0, 0, 0, 0)); ImageDraw.Draw(lay).text((76 * K, size * .1 * K), text, font=ft, fill=col + (255,))
        al = np.asarray(lay)[..., 3].astype(np.float32); sh = gaussian_filter(al, 9 * K) * .55; black = Image.fromarray(np.dstack([np.zeros_like(al)] * 3 + [np.clip(sh * u, 0, 255)]).astype(np.uint8), "RGBA"); lay.putalpha(Image.fromarray((al * u).astype(np.uint8))); at = (0, round((y - size * .1 + 26 * (1 - u)) * K)); img.alpha_composite(black, at); img.alpha_composite(lay, at)
    return img.convert("RGB").tobytes()

# MARK: sound. "Auld Lang Syne" on a music box, paper, wood and far away fireworks: all of it made here
R = 48000; rng = np.random.default_rng(7); ts = lambda s: np.arange(int(s * R)) / R
def band(x, lo, hi): X = np.fft.rfft(x); f = np.fft.rfftfreq(len(x), 1 / R); return np.fft.irfft(X / np.sqrt((1 + (lo / np.maximum(f, 1)) ** 6) * (1 + (f / hi) ** 6)), len(x))
def noise(s, lo, hi): x = band(rng.standard_normal(int(s * R)), lo, hi); return x / (np.abs(x).max() + 1e-9)
def thud(p=1.0, f=95): t = ts(.26); return (np.sin(2 * np.pi * (f * t + 26 * (1 - np.exp(-t * 34)) / 34 * 3)) * np.exp(-t * 19) * .9 + noise(.26, 160, 1500) * np.exp(-t * 60) * .75) * p
def knock(p=1.0, f=230): t = ts(.12); return (np.sin(2 * np.pi * f * t) * np.exp(-t * 46) * .5 + noise(.12, 400, 3200) * np.exp(-t * 95) * .8) * p
def swish(s, lo=700, hi=5000, p=.3): t = ts(s); return noise(s, lo, hi) * np.sin(np.pi * np.minimum(1, t / s)) ** 1.6 * p
def paper(s, p=.4):
    t = ts(s); g = np.zeros(len(t))
    for a in rng.uniform(0, s * .9, int(s * 60)): i = int(a * R); m = min(len(g) - i, int(.012 * R)); g[i:i + m] += np.exp(-np.arange(m) / (.0025 * R)) * rng.uniform(.2, 1)
    return (noise(s, 1400, 9000) * (g * .8 + .16) * np.sin(np.pi * t / s) ** .7) * p
def tine(m, p):
    """One tooth of the comb of a music box."""
    f = 440 * 2 ** ((m - 69) / 12); s = 2.6; t = ts(s); k = 1 + (f / 900) * .5; x = np.sin(2 * np.pi * f * t) * np.exp(-t * 2.1 * k) + .32 * np.sin(2 * np.pi * f * 2.003 * t) * np.exp(-t * 4.2 * k) + .20 * np.sin(2 * np.pi * f * 5.42 * t) * np.exp(-t * 16) + .10 * np.sin(2 * np.pi * f * 8.9 * t) * np.exp(-t * 34); x[:40] *= np.linspace(0, 1, 40); x[-2000:] *= np.linspace(1, 0, 2000); return x * p
def boom(p):
    t = ts(1.6); x = np.sin(2 * np.pi * (46 * t + 14 * (1 - np.exp(-t * 16)) / 16 * 4)) * np.exp(-t * 5.5) + noise(1.6, 40, 420) * np.exp(-t * 6) * .9; c = noise(1.6, 900, 3400) * (rng.random(len(t)) > .9985).astype(float); c = np.convolve(c, np.exp(-np.arange(300) / 60), "same") * np.exp(-((t - .55) / .3) ** 2); return (x + c * .25) * p
def score():
    n = int((END + 3) * R); dry, wet = np.zeros((n, 2)), np.zeros((n, 2))
    def put(t, x, pan=0.0, room=.25):
        i = int(max(0, t) * R); x = x[: n - i]
        for b, g in ((dry, 1), (wet, room)): b[i:i + len(x), 0] += x * g * (1 - max(0, pan)); b[i:i + len(x), 1] += x * g * (1 + min(0, pan))
    C, D, F, G, A, B, c, d, f = 72, 74, 77, 79, 81, 82, 84, 86, 89 # beat, note
    tune = [(0, C), (1, F), (2.5, F), (3, F), (4, A), (5, G), (6.5, F), (7, G), (8, A), (9, F), (10.5, F), (11, A), (12, c), (13, d), (16, d), (17, c), (18.5, A), (19, A), (20, F), (21, G), (22.5, F), (23, G), (24, A), (25, F), (26.5, D), (27, D), (28, C), (29, F), (32, d), (33, c), (34.5, A), (35, A), (36, F), (37, G), (38.5, F), (39, G), (40, A), (41, F)]
    bars = {1: (53, 60, 65, 69), 5: (52, 60, 64, 70), 9: (53, 60, 65, 69), 13: (58, 62, 65, 70), 17: (53, 60, 65, 69), 21: (52, 60, 64, 70), 25: (50, 57, 62, 65), 27: (48, 55, 64, 70), 29: (53, 60, 65, 69), 33: (53, 60, 65, 69), 37: (52, 60, 64, 70), 41: (53, 60, 65, 69)}
    for b, m in tune: loud = 1.0 if b >= 32 else .8; put(b * BEAT + rng.uniform(-.006, .006), tine(m, .30 * loud), .12, .5); (b >= 32) and put(b * BEAT, tine(m + 12, .10), -.2, .5)
    for b, ch in bars.items():
        seq = [0, 2, 1, 3] if b in (25, 27) else [0, 1, 2, 3, 2, 1, 2, 1]
        if b == 41: seq = [0, 1, 2, 3]
        if b in (25, 27): seq = [0, 1, 2, 3]
        for k, z in enumerate(seq): put((b + k * .5) * BEAT + rng.uniform(-.006, .006), tine(ch[z], .115), -.25, .5)
    for k in range(3): put(.40 + .16 * k, knock([.5, .22, .22][k], [900, 1500, 1500][k]), .2)
    at = AT["car"]; put(at + .3, paper(1.15, .5)); put(at + 1.55, swish(.55, 250, 1800, .24)); put(at + 2.13, thud(.8, 90)); put(at + 2.75, swish(.7, 300, 1700, .2), -.3); put(at + 3.4, knock(.35, 200), -.3)
    at = AT["cookies"]; put(at + .25, paper(1.95, .5)); put(at + 2.15, knock(.4, 260)); put(at + 2.8, swish(.7, 300, 1700, .2)); put(at + 3.45, knock(.35, 210))
    at = AT["candle"]; put(at + .15, paper(1.2, .5)); put(at + 1.45, swish(.55, 250, 1800, .24)); put(at + 2.03, thud(.7, 100)); put(at + 2.65, swish(.65, 300, 1700, .2), .3); put(at + 3.25, knock(.35, 190), .3)
    for k, b in enumerate([.12, .54, .96, 1.38, 1.80]): put(AT["rest"] + b, swish(.45, 300, 1900, .17), [-.4, 0, .3, -.5, .5][k]); put(AT["rest"] + b + .36, knock(.42, 180 + 22 * k), [-.4, 0, .3, -.5, .5][k])
    at = AT["ring"]; put(at + .1, paper(.9, .32)); put(at + 2.5, swish(.6, 500, 2600, .15)); put(at + 3.12, knock(.45, 330))
    for t0, x, y, size, _ in ROCKETS: put(AT["midnight"] + t0 + .10, boom(.55 * size), -.45, .8)
    m = int(1.7 * R); ir = np.stack([band(np.random.default_rng(s).standard_normal(m), 250, 5200) * np.exp(-np.arange(m) / R * 3.6) for s in (1, 2)], 1); ir /= np.sqrt((ir ** 2).sum(0)); L = 1 << (n + m).bit_length(); w = np.stack([np.fft.irfft(np.fft.rfft(wet[:, k], L) * np.fft.rfft(ir[:, k], L), L)[:n] for k in (0, 1)], 1)
    x = (dry + w * .75)[: int(END * R)]; e = int(.7 * R); x[-e:] *= np.linspace(1, 0, e)[:, None] ** 1.5; return np.tanh(x * 1.1) * .86

if __name__ == "__main__":
    if len(sys.argv) > 4 and sys.argv[4] == "at":
        at = [float(q) for q in sys.argv[5:]]
        with ProcessPoolExecutor(min(4, len(at))) as pool: im = [Image.frombytes("RGB", (W, H), b) for b in pool.map(frame, [int(round(q * FPS)) for q in at])]
        s = Image.new("RGB", (W * len(im), H)); [s.paste(q, (W * i, 0)) for i, q in enumerate(im)]; s.save(out); sys.exit()
    wav = out[:-4] + ".wav"; x = np.int16(np.clip(score(), -1, 1) * 32767)
    with wave.open(wav, "wb") as f: f.setnchannels(2); f.setsampwidth(2); f.setframerate(R); f.writeframes(x.tobytes())
    if out.endswith(".wav"): sys.exit()
    enc = subprocess.Popen(["ffmpeg", "-y", "-loglevel", "error", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", f"{W}x{H}", "-r", str(FPS / STEP), "-i", "-", "-i", wav, "-vf", "scale=out_color_matrix=bt709:out_range=tv", "-c:v", "libx264", "-profile:v", "high", "-pix_fmt", "yuv420p",
        "-crf", "17", "-preset", "medium", "-colorspace", "bt709", "-color_primaries", "bt709", "-color_trc", "bt709", "-color_range", "tv", "-af", "loudnorm=I=-15:TP=-1.5:LRA=11", "-ar", "48000", "-c:a", "aac", "-b:a", "192k", "-shortest", "-movflags", "+faststart", out], stdin=subprocess.PIPE)
    with ProcessPoolExecutor(4) as pool:
        for b in pool.map(frame, range(0, N, STEP), chunksize=8): enc.stdin.write(b)
    enc.stdin.close(); assert enc.wait() == 0; print(out, os.path.getsize(out) // 1024, "KB", N / FPS, "s")
