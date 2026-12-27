"""The two films about the brown parcel, from the pictures of table.py: koli (a present in a brown box?) and satis (for people who sell).
  parcel.py <folder with the pictures> <koli|satis> <tr|en> <out.mp4> [scale] [every so many frames]      … <out.png> <scale> at <seconds> …"""
import math, os, subprocess, sys
from concurrent.futures import ProcessPoolExecutor
import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy.ndimage import gaussian_filter
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(1, HERE + "/..")
import sound
from develop import cover, moving, picture, read

work, name, lang, out = sys.argv[1:5]; K = float(sys.argv[5]) if len(sys.argv) > 5 else 1; STEP = int(sys.argv[6]) if len(sys.argv) > 6 and sys.argv[6].isdigit() else 1
FPS = 30; W, H = round(1080 * K), round(1920 * K); BEAT = 60 / 112; HALF = BEAT / 2; TR = lang == "tr"
WHITE, YELLOW, HUGE, BIG, MID, SMALL, TINY = (255, 252, 245), (255, 206, 92), 216, 134, 104, 58, 34
say = lambda tr, en: tr if TR else en
# the shots: picture, first beat, where in the shot it begins (seconds), forwards or backwards, and there no further back than this
FILMS = {
    "koli": [("hook", 0, 0, 1), ("get", 6, 0, 1), ("cut", 10, 0, 1), ("fold", 14, 0, 1), ("hexcut", 20, 0, 1), ("hex", 21, 0, 1), ("drawercut", 24, 0, 1), ("drawer", 25, 0, 1), ("roundcut", 28, 0, 1), ("round", 29, 0, 1), ("all", 32, 0, 1), ("card", 36, 0, 1), (None, 42.5, 0, 1)],
    "satis": [("fold", 0, 2.75, -1, 1.78), ("hex", 4, 1.55, -1, .80), ("drawer", 8, 1.55, -1, .60), ("plain", 12, 0, 1), ("cut", 19, .3, 1), ("fold", 22.5, 0, 1), ("stars", 28.5, 0, 1), ("all", 33, 0, 1), ("card", 37, 0, 1), (None, 43.5, 0, 1)],
}[name]
def end(b): # behind the last words
    return [(b + .3, None, 180, 150, WHITE, "Foldsmith"), (b + .7, None, 374, SMALL, WHITE, say("Her ölçüde kutu şablonu,", "Box templates in any size,")), (b + .8, None, 440, SMALL, WHITE, say("yazdır ya da kes.", "to print or cut.")),
            (b + 1.6, None, 530, SMALL, YELLOW, say("App Store'da ücretsiz", "Free on the App Store")), (b + 2.4, None, 622, TINY, WHITE, say("Hediye kutusu ücretsiz, diğer kutular tam sürümde.", "The gift box is free, the others come with the full version.")), (b + 2.4, None, 664, TINY, WHITE, say("Tek ödeme, abonelik yok.", "One purchase, no subscription."))]
WORDS = { # from beat, to beat (None: until the picture changes), y, size, colour, line
    "koli": [(0, None, 180, MID, WHITE, say("Hediyelerinizi", "Still giving")), (0, None, 288, MID, WHITE, say("hâlâ Amazon", "your gifts in")), (0, None, 396, MID, YELLOW, say("kolisinde mi", "an Amazon box?")), *([(0, None, 504, MID, WHITE, "veriyorsunuz?")] if TR else []),
             (6, None, 190, BIG, WHITE, say("Şablonu", "Get the")), (6.15, None, 326, BIG, WHITE, say("indir.", "template.")), (10, None, 190, BIG, WHITE, say("Kes.", "Cut.")), (14, 18.35, 190, BIG, WHITE, say("Katla.", "Fold.")), (18.35, 20, 190, BIG, YELLOW, say("Hazır.", "Done.")),
             *[w for b in (20, 24, 28) for w in ((b, b + 1, 190, BIG, WHITE, say("Kes.", "Cut.")), (b + 1, b + 3.2, 190, BIG, WHITE, say("Katla.", "Fold.")), (b + 3.2, b + 4, 190, BIG, YELLOW, say("Hazır.", "Done.")))],
             (32, None, 180, MID, WHITE, say("Aynı hediyeler.", "Same gifts.")), (33.5, None, 296, MID, YELLOW, say("Daha güzel kutular.", "Better boxes.")), *end(36)],
    # one sentence at a time, each of them large: a small line above a large one is not read
    "satis": [(0, None, 190, BIG, WHITE, say("Kutuyu açmak", "When opening")), (0, None, 326, BIG, WHITE, say("özel", "the box feels")), (0, None, 462, BIG, YELLOW, say("hissettirince…", "special…")),
              (4, None, 116, HUGE, YELLOW, say("%56'sı", "56%")), (4, None, 348, MID, WHITE, say("“yine alırım”", "of shoppers would")), (4, None, 454, MID, WHITE, say("diyor.", "buy again.")),
              (8, None, 116, HUGE, YELLOW, say("%46'sı", "46%")), (8, None, 348, MID, WHITE, say("“iyi yorum", "would leave a")), (8, None, 454, MID, WHITE, say("yazarım” diyor.", "positive review.")), (4, 12, 584, TINY, WHITE, say("VistaPrint anketi, ABD, 1.000 kişi, Haziran 2026", "VistaPrint survey, 1,000 U.S. adults, June 2026")),
              (12, 16.5, 190, BIG, WHITE, say("Siz hâlâ", "Still sending")), (12, 16.5, 326, BIG, WHITE, say("düz kolide mi", "yours in a plain")), (12, 16.5, 462, BIG, WHITE, say("yolluyorsunuz?", "brown box?")),
              (16.5, None, 190, BIG, YELLOW, say("Çok basit", "There's an")), (16.5, None, 326, BIG, YELLOW, say("bir yolu var.", "easy way.")), (19, None, 190, BIG, WHITE, say("Kes.", "Cut.")), (22.5, 26.85, 190, BIG, WHITE, say("Katla.", "Fold.")), (26.85, None, 190, BIG, YELLOW, say("Hazır.", "Done.")),
              (28.5, None, 190, BIG, WHITE, say("Yorumlarınız", "Watch your")), (28.7, None, 326, BIG, WHITE, say("uçsun.", "reviews fly.")), (33, None, 190, BIG, WHITE, say("50'den fazla şablon.", "50+ templates.")), (34.5, None, 326, BIG, YELLOW, say("İstediğiniz ölçüde.", "Any size you need.")), *end(37)],
}[name]
CUTS = [(n, b * BEAT, a, w) for n, b, a, w, *_ in FILMS]; LEAST = {b * BEAT: r[0] for n, b, a, w, *r in FILMS if r}; END = CUTS[-1][1]; N = int(END * FPS); STOPS = {"get": -.15, "cut": -.1, "hexcut": -.1, "drawercut": -.1, "roundcut": -.1}
part = lambda t, a, b: min(1, max(0, (t - a) / (b - a)))
_have = {}
def plate(n):
    if n not in _have:
        for k in list(_have): del _have[k]
        q = f"{n}-{lang}" if os.path.exists(f"{work}/{n}-{lang}-plate.exr") else n; c = read(f"{work}/{q}-plate.exr"); e = f"{work}/{n}-empty.exr"; _have[n] = c["steady"][..., :3], next(iter(read(e).values()))[..., :3] if os.path.exists(e) else None
    return _have[n]
faces = {}
def font(size):
    if size not in faces: faces[size] = ImageFont.truetype(f"{HERE}/../../Foldsmith/Fonts/FunnelDisplay-{'Medium' if size > 40 else 'Regular'}.ttf", round(size * K))
    return faces[size]
def fit(size, text):
    """The face in that size, a little smaller when the line would not fit."""
    while font(size).getlength(text) > 944 * K: size -= 1
    return font(size)
def frame(f):
    t = f / FPS; i = max(j for j, c in enumerate(CUTS[:-1]) if c[1] <= t + 1e-6); n, t0, a0, way = CUTS[i]; d = t - t0; long = CUTS[i + 1][1] - t0
    p, empty = plate(n); a = cover(p, empty, moving(work, n, max(0, int(round(max(LEAST.get(t0, 0), a0 + way * d) * FPS)))) if empty is not None else None)
    y = np.linspace(0, 1920, a.shape[0])[:, None, None]; a = a * (1 - .30 * np.clip(1 - (y - 420) / 330, 0, 1) ** 1.2).astype(np.float32) # a little darker behind the words
    img = Image.fromarray(picture(a.astype(np.float32), STOPS.get(n, 0.0), sat=1.05)); k = img.height / H
    z = 1.012 + .034 * part(d, 0, long); ox = (3.4 * math.sin(t * 1.9 + i) + 1.8 * math.sin(t * 3.3 + 2 * i)) * K; oy = (3.0 * math.sin(t * 1.5 + 1 + i) + 1.6 * math.sin(t * 2.9)) * K; cx, cy = W / 2, H * .6
    if n in ("hook", "plain"): u = d - .23; oy += 9 * K * math.exp(-u * 13) * math.cos(u * 55) if u > 0 else 0 # the table shakes when it lands
    img = img.transform((W, H), Image.AFFINE, (k / z, 0, (cx - (cx + ox) / z) * k, 0, k / z, (cy - (cy + oy) / z) * k), Image.BICUBIC)
    g = gaussian_filter(np.random.default_rng(f).normal(0, 1, (H, W)).astype(np.float32), .6) * 3.4; b = np.asarray(img, np.float32); l = b.mean(2) / 255; img = Image.fromarray(np.clip(b + (g * (.4 + 2.4 * l * (1 - l)))[..., None], 0, 255).astype(np.uint8)).convert("RGBA")
    for s, e, y, size, col, text in WORDS:
        s *= BEAT; e = e * BEAT if e else next(c[1] for c in CUTS if c[1] > s + 1e-6)
        if not s - 1e-6 <= t < e - 1e-6: continue
        u = 1 if s == 0 else 1 - (1 - min(1, (t - s + 1 / FPS) / .2)) ** 3; ft = fit(size, text)
        lay = Image.new("RGBA", (W, round(size * 1.5 * K)), (0, 0, 0, 0)); ImageDraw.Draw(lay).text((76 * K, size * .1 * K), text, font=ft, fill=col + (255,)); al = np.asarray(lay)[..., 3].astype(np.float32); sh = gaussian_filter(al, 10 * K) * .42
        black = Image.fromarray(np.dstack([np.zeros_like(al)] * 3 + [np.clip(sh * u, 0, 255)]).astype(np.uint8), "RGBA"); lay.putalpha(Image.fromarray((al * u).astype(np.uint8))); at = (0, round((y + 26 * (1 - u)) * K)); img.alpha_composite(black, at); img.alpha_composite(lay, at)
    return img.convert("RGB").tobytes()

def score(path):
    s = sound; T = s.Track(END); n = round(END / BEAT)
    at = {}
    for q, b, a, w in CUTS[:-1]: at.setdefault(q, []).append(b)
    if name == "koli": T.bed(BEAT, n, [(0, "b"), (6, "pbs"), (10, "pbsk"), (14, "pbskc"), (32, "pbsc"), (36, "pbskc"), (40, "p")], 60, .85)
    else: T.bed(BEAT, n, [(0, "ps"), (4, "pbs"), (12, "b"), (19, "pbsk"), (22, "pbskc"), (37, "pbskc"), (41, "p")], 60, .85)
    for q in ("hook", "plain"):
        for b in at.get(q, []): T.put(b + .02, s.swish(.2, 200, 900, .2)); T.put(b + .22, s.thud(1.25, 62)); T.put(b + .225, s.knock(.9, 105)); T.put(b + .38, s.knock(.35, 130))
    if name == "koli": T.put(1.18, s.paper(.16, .3)); T.put(1.2, s.knock(.16, 500))
    for b in at.get("get", []): T.put(b, s.tick(.4)); T.put(b + .45, s.swish(.6, 700, 6000, .30), .3); T.put(b + 1.1, s.knock(.2, 420))
    for (q, b, a, w) in CUTS[:-1]:
        if q == "cut": T.put(b, s.knife(1.45 - a, .34)); T.put(b + 1.72 - a, s.swish(.5, 900, 7000, .30), .4)
        if q.endswith("cut") and q != "cut": T.put(b + .02, s.swish(.45, 900, 7000, .30), .4)
        if q == "fold" and w > 0: T.put(b + .15, s.paper(1.55, .5)); T.put(b + 1.8, s.swish(.6, 250, 1800, .24)); T.put(b + 2.40, s.thud(.95, 86)); T.put(b + 2.42, s.pluck(84, .3)); T.put(b + 2.5, s.pluck(88, .24))
        if q == "fold" and w < 0: T.put(b + .25, s.swish(.7, 300, 2200, .26)); T.put(b + .9, s.pluck(84, .28)); T.put(b + .98, s.pluck(88, .22))
        if q == "drawer" and w < 0: T.put(b + .2, s.swish(.75, 500, 4200, .26)); T.put(b + .85, s.pluck(86, .26)); T.put(b + .93, s.pluck(91, .2))
        if q in ("hex", "round") and w < 0: T.put(b + .1, s.swish(.6, 300, 2200, .26)); T.put(b + .6, s.pluck(86, .27)); T.put(b + .68, s.pluck(90, .21))
        if q in ("hex", "round") and w > 0: T.put(b + .02, s.paper(.75, .45)); T.put(b + .8, s.swish(.42, 250, 1800, .2)); T.put(b + 1.20, s.thud(.85, 92)); T.put(b + 1.22, s.pluck(86 if q == "hex" else 91, .28))
        if q == "drawer" and w > 0: T.put(b + .02, s.paper(.6, .45)); T.put(b + .6, s.swish(.6, 500, 4200, .26)); T.put(b + 1.20, s.knock(.6, 170)); T.put(b + 1.22, s.pluck(88, .28))
        if q == "stars":
            for i in range(5): T.put(b + .60 + .20 * i, s.pluck((84, 86, 88, 91, 96)[i], .32, .9), .5 - .25 * i); T.put(b + .10 + .20 * i, s.swish(.4, 1500, 8000, .08))
        if q == "all": T.put(b, s.swish(.3, 400, 3000, .14))
    T.write(path, .8)

if __name__ == "__main__":
    if len(sys.argv) > 6 and sys.argv[6] == "at":
        at = [float(q) for q in sys.argv[7:]]
        with ProcessPoolExecutor(2) as pool: im = [Image.frombytes("RGB", (W, H), b) for b in pool.map(frame, [int(round(q * FPS)) for q in at])]
        n = min(len(im), 8); s = Image.new("RGB", (W * n, H * -(-len(im) // n))); [s.paste(q, (W * (i % n), H * (i // n))) for i, q in enumerate(im)]; s.save(out); sys.exit()
    wav = out[:-4] + ".wav"; score(wav)
    if out.endswith(".wav"): sys.exit()
    enc = subprocess.Popen(["ffmpeg", "-y", "-loglevel", "error", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", f"{W}x{H}", "-r", str(FPS / STEP), "-i", "-", "-i", wav, "-vf", "scale=out_color_matrix=bt709:out_range=tv", "-c:v", "libx264", "-profile:v", "high", "-pix_fmt", "yuv420p",
        "-crf", "17", "-preset", "medium", "-colorspace", "bt709", "-color_primaries", "bt709", "-color_trc", "bt709", "-color_range", "tv", "-af", "loudnorm=I=-15:TP=-1.5:LRA=11", "-ar", "48000", "-c:a", "aac", "-b:a", "192k", "-shortest", "-movflags", "+faststart", out], stdin=subprocess.PIPE)
    with ProcessPoolExecutor(4) as pool:
        for b in pool.map(frame, range(0, N, STEP), chunksize=8): enc.stdin.write(b)
    enc.stdin.close(); assert enc.wait() == 0; print(out, os.path.getsize(out) // 1024, "KB", round(N / FPS, 2), "s")
