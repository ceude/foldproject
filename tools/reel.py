"""The two short films for TikTok and Reels: pictures from foldtool, words, lines and sounds from here. Needs ffmpeg, Pillow and numpy.
  tools/reel.py <foldtool> <folder with typing-00.png …> <work folder> <etsy|cricut> [scale] [step]
Everything that matters keeps clear of the buttons TikTok lays over a film: top 130, right 120 and bottom 400 points."""
import json, os, subprocess, sys
from concurrent.futures import ThreadPoolExecutor
import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
tool, ui, work, name = sys.argv[1:5]; K = float(sys.argv[5]) if len(sys.argv) > 5 else 1; STEP = int(sys.argv[6]) if len(sys.argv) > 6 else 1
FPS, W, H = 30, 1080, 1920; w, h = int(W * K), int(H * K); os.makedirs(work, exist_ok=True)
INK, WHITE, PINK, BLUE, YELLOW = (13, 48, 42), (255, 255, 255), (226, 0, 122), (0, 140, 200), (247, 201, 72)
face = {}
def font(size, heavy=True):
    q = (round(size * K), heavy)
    if q not in face: face[q] = ImageFont.truetype(f"{ROOT}/Foldsmith/Fonts/FunnelDisplay-{'Medium' if heavy else 'Regular'}.ttf", q[0])
    return face[q]

# words: from, to, y of the first line, size, colour, lines. A line is one text, or parts with the moment each appears.
BIG, SMALL = 136, 60
WORDS = {
    "etsy": [
        (0, 2.5, 200, SMALL, INK, ["Etsy sellers:"]), (0, 2.5, 270, BIG, INK, ["Stop", "shipping air."]),
        (2.5, 5, 210, BIG, INK, ["Measure", "your product."]), (5, 7.5, 150, 104, INK, ["Type it in."]),
        (7.5, 10.4, 210, BIG, INK, [[("Print. ", 7.5), ("Cut. ", 8.0)], [("Fold.", 8.6)]]), (10.4, 11.1, 210, BIG, INK, ["A box that", "fits."]),
        (11.1, 13, 210, BIG, INK, ["Make one.", [("Or fifty.", 11.6)]]),
        (13.9, 99, 170, 150, WHITE, ["Foldsmith"]), (14.1, 99, 340, SMALL, WHITE, ["Box templates in any size,", "to print or cut."]), (14.6, 99, 490, SMALL, YELLOW, ["Free on the App Store"]),
    ],
    "cricut": [
        (0, 2.5, 200, SMALL, WHITE, ["The box SVG you downloaded:"]), (0, 2.5, 270, BIG, WHITE, ["Almost fits."]),
        (2.5, 5.5, 210, BIG, WHITE, ["Pick your", "own size."]), (5.5, 8.5, 210, BIG, WHITE, ["Cut lines.", [("Score lines.", 6.0)]]),
        (8.5, 10.55, 210, BIG, WHITE, ["Fold it."]), (10.55, 11, 210, BIG, WHITE, ["It fits."]),
        (14.4, 99, 170, 150, WHITE, ["Foldsmith"]), (14.6, 99, 340, SMALL, WHITE, ["SVG and DXF box files in any size,", "for Cricut, Silhouette and laser."]),
        (15.1, 99, 490, SMALL, YELLOW, ["Free on the App Store"]), (15.1, 99, 575, 34, WHITE, ["SVG and DXF come with the full version.", "One purchase, no subscription."]),
    ],
}[name]
SHOW = [INK, INK, INK, WHITE, INK, WHITE, INK, WHITE]  # the words over the eight boxes
if name == "cricut":
    for i in range(8): WORDS.append((11 + i * 2.5 / 8, 11 + (i + 1) * 2.5 / 8, 210, BIG, SHOW[i], ["Every shape.", "Any size."]))

def line(img, text, x, y, size, colour, age):
    """A line of words that is folded up from below, like the walls of a box."""
    f = font(size); a = min(1, age / 0.2); up = 1 - (1 - a) ** 3 if age < 9 else 1
    box = f.getbbox(text); tw, th = int(f.getlength(text)) + 4, int(size * K * 1.25)
    if up < 1:
        t = Image.new("RGBA", (tw, th), colour + (0,)); ImageDraw.Draw(t).text((0, 0), text, font=f, fill=colour + (255,))
        n = max(1, int(th * up)); t = t.resize((tw, n), Image.BICUBIC); t.putalpha(t.getchannel("A").point(lambda v: int(v * min(1, a * 1.6))))
        img.alpha_composite(t, (int(x), int(y + (th - n) * 0.8)))
    else: ImageDraw.Draw(img).text((x, y), text, font=f, fill=colour + (255,))
    return tw - 4

def words(img, t):
    for (a, b, y, size, colour, lines) in WORDS:
        if not a <= t < b: continue
        for n, l in enumerate(lines):
            x = 76 * K
            for (text, start) in ([(l, a + 0.07 * n)] if isinstance(l, str) else l):
                # the first picture is the one people see while they scroll: everything is there. The words over the boxes stay too
                if t >= start or a == 0: x += line(img, text, x, (y + n * size * 1.0) * K, size, colour, 9 if a == 0 or (name == "cricut" and a > 11 and a < 13.5) else t - start + 1 / FPS)

S = 3  # drawn larger, for smooth edges
def marks(img, all_, t):
    if not all_: return
    o = Image.new("RGBA", (w * S // 2, h * S // 2), (0, 0, 0, 0)); d = ImageDraw.Draw(o); k = K * S / 2
    for m in all_:
        p = [(x * k, y * k) for x, y in m["p"]]; al = int(255 * min(1, m["on"]))
        if m["kind"] == "cut": d.line(p, fill=PINK + (al,), width=max(1, round(5 * k)), joint="curve")
        elif m["kind"] == "fold":
            left, on = 0.0, True
            for (a, b) in zip(p, p[1:]):
                l = max(1e-6, ((a[0] - b[0]) ** 2 + (a[1] - b[1]) ** 2) ** .5); n = max(1, round(l / (13 * k))) | 1
                for i in range(0, n, 2): d.line([(a[0] + (b[0] - a[0]) * i / n, a[1] + (b[1] - a[1]) * i / n), (a[0] + (b[0] - a[0]) * (i + 1) / n, a[1] + (b[1] - a[1]) * (i + 1) / n)], fill=BLUE + (al,), width=max(1, round(4.5 * k)))
        else:  # a measure: a line that grows from its middle, small ends, and the number
            c = INK; (ax, ay), (bx, by) = p; e = m["on"]
            if e <= 0: continue
            mx, my = (ax + bx) / 2, (ay + by) / 2; a = (mx + (ax - mx) * e, my + (ay - my) * e); b = (mx + (bx - mx) * e, my + (by - my) * e)
            l = max(1, ((bx - ax) ** 2 + (by - ay) ** 2) ** .5); nx, ny = -(by - ay) / l * 13 * k, (bx - ax) / l * 13 * k
            for q in ((a, b), ((a[0] - nx, a[1] - ny), (a[0] + nx, a[1] + ny)), ((b[0] - nx, b[1] - ny), (b[0] + nx, b[1] + ny))): d.line(q, fill=c + (255,), width=round(5 * k))
    img.alpha_composite(o.resize((w, h), Image.LANCZOS)); d = ImageDraw.Draw(img)
    for m in all_:
        if m["kind"] != "dim" or m["on"] <= 0.3: continue
        (ax, ay), (bx, by) = m["p"]; f = font(64 if name == "etsy" else 50); tw = f.getlength(m["text"]); mx, my = (ax + bx) / 2 * K, (ay + by) / 2 * K
        steep = abs(by - ay) > abs(bx - ax) * 2.5
        if steep: x, y = (mx - tw - 26 * K if name == "etsy" else mx + 16 * K), my - 34 * K
        elif by < ay: x, y = mx + 26 * K, my + 4 * K
        elif abs(by - ay) < 20: x, y = mx - tw / 2, my + 14 * K
        else: x, y = mx - tw - 6 * K, my + 14 * K
        d.text((x, y), m["text"], font=f, fill=INK + (255,))

pages = {}
def phone(img, t):
    """The page of the app, in a phone that slides in; a finger drags the ruler."""
    if name != "etsy" or not 5 <= t < 7.5: return
    u = t - 5; i = int(min(53, max(0, (u - 0.45) * FPS))); pw, r, b = 640, 74, 13; ph = round(pw * 852 / 393)
    if i not in pages: pages[i] = Image.open(f"{ui}/typing-{i:02d}.png").convert("RGB").resize((round(pw * K), round(ph * K)), Image.LANCZOS)
    e = 1 - (1 - min(1, u / 0.4)) ** 4; x0, y0 = (W - pw) / 2, 300 + (1 - e) * 1700
    q = 2; o = Image.new("L", (round((pw + 2 * b) * K) * q, round((ph + 2 * b) * K) * q), 0); ImageDraw.Draw(o).rounded_rectangle((0, 0, o.width - 1, o.height - 1), (r + b) * K * q, fill=255)
    body = Image.new("RGBA", (o.width // q, o.height // q), (16, 20, 19, 255)); body.putalpha(o.resize(body.size, Image.LANCZOS))
    m = Image.new("L", (pages[i].width * q, pages[i].height * q), 0); ImageDraw.Draw(m).rounded_rectangle((0, 0, m.width - 1, m.height - 1), r * K * q, fill=255); body.paste(pages[i], (round(b * K), round(b * K)), m.resize(pages[i].size, Image.LANCZOS))
    ImageDraw.Draw(body).rounded_rectangle([round((b + pw / 2 + s * 100) * K) if n % 2 == 0 else round((b + v) * K) for n, (s, v) in enumerate([(-1, 0), (0, 18), (1, 0), (0, 74)])], 28 * K, fill=(0, 0, 0, 255))
    if y0 < H:
        part = body.crop((0, 0, body.width, min(body.height, h - round(y0 * K)))); img.alpha_composite(part, (round((x0 - b) * K), round(y0 * K)))
    v = (u - 0.45) * FPS / 53 * 3  # one drag per size
    if 0 <= v < 3:
        g = v - int(v); s = min(1, g / 0.8); s = s * s * (3 - 2 * s); on = min(1, g / 0.08, (1 - g) / 0.12); sc = pw / 393; x, y = x0 + (250 + [70, 60, 45][int(v)] * (s - 0.5) * 1.6) * sc, y0 + 566 * sc
        o = Image.new("RGBA", img.size, (0, 0, 0, 0)); ImageDraw.Draw(o).ellipse([(x - 40) * K, (y - 40) * K, (x + 40) * K, (y + 40) * K], fill=(13, 48, 42, int(95 * on)), outline=(255, 255, 255, int(200 * on)), width=max(1, round(4 * K))); img.alpha_composite(o)

subprocess.run([tool, "marks", f"{work}/{name}.json", name], check=True); MARKS = json.load(open(f"{work}/{name}.json")); N = len(MARKS)
def frame(j):
    f, d = j; img = Image.frombytes("RGBA", (w, h), d); t = f / FPS
    marks(img, MARKS[f], t); phone(img, t); words(img, t); return img.convert("RGB")

# MARK: sounds. All made here from noise and sines, so there is nothing to license.
R = 48000; rng = np.random.default_rng(7)
def band(x, lo, hi):
    X = np.fft.rfft(x); f = np.fft.rfftfreq(len(x), 1 / R); g = 1 / (1 + (lo / np.maximum(f, 1)) ** 6) / (1 + (f / hi) ** 6); return np.fft.irfft(X * np.sqrt(g), len(x))
def noise(s, lo, hi): x = band(rng.standard_normal(int(s * R)), lo, hi); return x / (np.abs(x).max() + 1e-9)
def ts(s): return np.arange(int(s * R)) / R
def thud(p=1.0, f=95): t = ts(.26); return (np.sin(2 * np.pi * (f * t + 26 * (1 - np.exp(-t * 34)) / 34 * 3)) * np.exp(-t * 19) * .9 + noise(.26, 160, 1500) * np.exp(-t * 60) * .75) * p
def knock(p=1.0, f=230): t = ts(.12); return (np.sin(2 * np.pi * f * t) * np.exp(-t * 46) * .5 + noise(.12, 400, 3200) * np.exp(-t * 95) * .8) * p
def tick(p=.3): t = ts(.03); return (np.sin(2 * np.pi * 2300 * t) * .6 + noise(.03, 2000, 9000) * .7) * np.exp(-t * 260) * p
def swish(s, lo=700, hi=5000, p=.3): t = ts(s); return noise(s, lo, hi) * np.sin(np.pi * np.minimum(1, t / s)) ** 1.6 * p
def paper(s, p=.4):
    t = ts(s); g = np.zeros(len(t))
    for a in rng.uniform(0, s * .9, int(s * 60)): i = int(a * R); m = min(len(g) - i, int(.012 * R)); g[i:i + m] += np.exp(-np.arange(m) / (.0025 * R)) * rng.uniform(.2, 1)
    return (noise(s, 1400, 9000) * (g * .8 + .16) * np.sin(np.pi * t / s) ** .7) * p
def knife(s, p=.35):
    t = ts(s); wob = .75 + .25 * np.sin(2 * np.pi * np.cumsum(9 + 6 * np.sin(2 * np.pi * 1.3 * t)) / R); servo = np.sin(2 * np.pi * np.cumsum(210 + 70 * np.sign(np.sin(2 * np.pi * 3.1 * t))) / R) * .16
    e = np.minimum(1, np.minimum(t / .04, (s - t) / .06)); return (noise(s, 2600, 9500) * wob * .7 + servo) * e * p
def note(f, p=.35, s=.9): t = ts(s); return (np.sin(2 * np.pi * f * t) * np.exp(-t * 6) + np.sin(2 * np.pi * f * 3.93 * t) * np.exp(-t * 26) * .35 + noise(s, 800, 4000) * np.exp(-t * 200) * .25) * p
def score():
    sec = N / FPS; out = np.zeros((int((sec + 1) * R), 2))
    def put(t, x, pan=0.0): i = int(t * R); out[i:i + len(x), 0] += x * (1 - max(0, pan)); out[i:i + len(x), 1] += x * (1 + min(0, pan))
    A = 220 * 2 ** (np.array([0, 2, 4, 7, 9, 12, 14, 16, 19, 21, 24]) / 12) * 2  # five tones, so whatever sounds together fits
    if name == "etsy":
        for i in range(5):
            put(i * .5 + .02, swish(.36, 500, 2600, .2), .4 if i % 2 else -.4)
            if i: put(i * .5 - .1, thud(.85, 88 + 6 * (i % 2)), .3 if i % 2 else -.3)
        put(2.5, swish(.3, 400, 2500, .16))
        for i in range(3): put(2.75 + i * .5, swish(.2, 1500, 7000, .14)); put(2.95 + i * .5, note(A[i * 2], .3))
        put(5, swish(.42, 300, 3000, .3))
        for i in range(54):
            if i % 18 < 15 and i % 2 == 0: put(5.45 + i / FPS, tick(.24))
        for i in range(3): put(5.45 + (i * 18 + 15) / FPS, knock(.4, 420))
        put(7.5, knife(.42, .3)); put(8.02, thud(.9)); put(8.65, paper(1.05, .55)); put(9.7, knock(.5)); put(9.85, swish(.6, 250, 1800, .3)); put(10.42, thud(1.0, 80)); put(10.45, swish(.3, 200, 1200, .24)); put(10.45, note(A[3], .3)); put(10.52, note(A[5], .3))
        land = json.loads(subprocess.run([tool, "batch", "-"], stdout=subprocess.PIPE).stdout or "[]")
        for i, (t, x) in enumerate(sorted(land)): put(t, knock(rng.uniform(.28, .42), rng.uniform(170, 300)), max(-.7, min(.7, x)))
        e = 13.0
    else:
        for i, (a, p) in enumerate([(.36, 1), (.86, .8), (1.36, .8), (1.86, .6)]): put(a, thud(p * .8, 120)); put(a + .01, knock(p * .5, 330))
        put(2.5, swish(.3, 400, 2500, .16))
        last = None
        for i in range(90):
            s = next((m["text"] for m in MARKS[75 + i] if m["kind"] == "dim"), None)
            if s != last and last: put(2.5 + i / FPS, tick(.26))
            last = s
        put(4.6, note(A[4], .3)); put(5.6, knife(.7, .22)); put(6.3, knife(1.55, .42)); put(7.9, knock(.5)); put(8.0, swish(.5, 700, 5000, .34)); put(8.42, knock(.35, 190))
        put(8.75, paper(.95, .55)); put(9.7, knock(.45)); put(9.85, swish(.65, 250, 1800, .3)); put(10.52, thud(1.0, 80)); put(10.55, swish(.3, 200, 1200, .24)); put(10.55, note(A[3], .3)); put(10.62, note(A[5], .3))
        for i in range(8): put(11 + i * 2.5 / 8, note(A[i], .34)); put(11 + i * 2.5 / 8, knock(.3, 260))
        e = 13.5
    # the opening of the app: the box folds, the lid settles, the others come down
    put(e + .4, paper(.95, .5)); put(e + 1.5, swish(.6, 250, 1700, .26)); put(e + 2.05, thud(.9, 84))
    for i, a in enumerate([2.24, 2.36, 2.5, 2.62, 2.78]): put(e + a, knock(.45, 180 + 25 * i), [-.4, .5, -.6, .6, -.2][i])
    for i, n in enumerate([0, 3, 5]): put(e + 2.05 + i * .09, note(A[n], .32, 1.4))
    x = out[:int(sec * R)]; f = int(.25 * R); x[-f:] *= np.linspace(1, 0, f)[:, None]; return np.tanh(x * 1.15) * .86

if __name__ == "__main__":
    wav = f"{work}/{name}.wav"; x = np.int16(np.clip(score(), -1, 1) * 32767)
    import wave
    with wave.open(wav, "wb") as f: f.setnchannels(2); f.setsampwidth(2); f.setframerate(R); f.writeframes(x.tobytes())
    out = f"{work}/{name}{'' if K == 1 else '-draft'}.mp4"; n = os.cpu_count(); todo = list(range(0, N, STEP))
    parts = [subprocess.Popen([tool, "reel", "-", name, str(K), str(i * STEP), str(n * STEP)], stdout=subprocess.PIPE) for i in range(n)]
    enc = subprocess.Popen(["ffmpeg", "-y", "-loglevel", "error", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", f"{w}x{h}", "-r", str(FPS / STEP), "-i", "-", "-i", wav, "-vf", "scale=out_color_matrix=bt709:out_range=tv", "-c:v", "libx264", "-profile:v", "high", "-pix_fmt", "yuv420p",
        "-crf", "17", "-preset", "medium", "-colorspace", "bt709", "-color_primaries", "bt709", "-color_trc", "bt709", "-color_range", "tv", "-af", "loudnorm=I=-15:TP=-1.5:LRA=11", "-ar", "48000", "-c:a", "aac", "-b:a", "192k", "-shortest", "-movflags", "+faststart", out], stdin=subprocess.PIPE)
    size = w * h * 4
    def read(i): d = parts[i % n].stdout.read(size); assert len(d) == size, i; return d
    with ThreadPoolExecutor(n) as pool:
        for a in range(0, len(todo), n * 2):
            some = range(a, min(len(todo), a + n * 2)); raw = [(todo[i], read(i)) for i in some]
            for img in pool.map(frame, raw): enc.stdin.write(img.tobytes())
    enc.stdin.close(); assert enc.wait() == 0; print(out, os.path.getsize(out) // 1024, "KB")
