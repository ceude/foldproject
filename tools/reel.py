"""The short films for TikTok and Reels: pictures from foldtool, words, lines and sounds from here. Needs ffmpeg, Pillow and numpy.
  tools/reel.py <foldtool> <folder with typing-00.png …> <work folder> <etsy|cricut|gift|order> [scale] [step]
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
    # two that tell a story
    "gift": [
        (3, 5.5, 180, 82, INK, ["So she made something."]), (5.5, 7, 210, BIG, INK, [[("Print. ", 5.5), ("Cut. ", 5.95)], [("Score.", 6.4)]]),
        (7, 7.75, 210, BIG, INK, ["Their", "first date."]), (7.75, 8.45, 210, BIG, INK, ["The burnt", "pizza."]), (8.45, 9.15, 210, BIG, INK, ["Their song."]), (9.15, 10.2, 210, BIG, INK, ["Him,", "by 9 pm."]),
        (10.2, 11.05, 210, BIG, INK, ["Fold it", "shut."]), (12.4, 13.25, 210, BIG, INK, ["His birthday."]), (14.45, 15.6, 210, BIG, INK, ["There's more."]),
        (21.4, 99, 170, 150, WHITE, ["Foldsmith"]), (21.6, 99, 340, SMALL, WHITE, ["Box templates in any size,", "to print or cut."]), (22.1, 99, 490, SMALL, YELLOW, ["Free on the App Store"]),
        (22.55, 99, 575, 34, WHITE, ["The explosion box comes with the full version.", "One purchase, no subscription."]),
    ],
    "order": [
        (3.4, 4.95, 210, BIG, INK, ["You could use", "a brown box."]), (4.95, 6.3, 210, BIG, INK, ["But she turns", "70 once."]), (6.3, 9.2, 170, 104, INK, ["So you make hers."]),
        (9.2, 11.1, 210, BIG, INK, ["Cut to fit", "the candle."]), (11.1, 12.3, 210, BIG, INK, ["With a few", "words."]), (12.3, 13.0, 210, BIG, INK, ["In her yellow."]),
        (15.2, 17.7, 200, SMALL, INK, ["Next order:"]), (15.2, 16.03, 270, BIG, INK, ["For Leo, 6."]), (16.03, 16.87, 270, BIG, INK, ["For a bride."]), (16.87, 17.7, 270, BIG, INK, ["For a cat."]),
        (18.6, 99, 170, 150, WHITE, ["Foldsmith"]), (18.8, 99, 340, SMALL, WHITE, ["A box for every order,", "in any size and color."]), (19.3, 99, 490, SMALL, YELLOW, ["Free on the App Store"]),
        (19.75, 99, 575, 34, WHITE, ["Some boxes come with the full version.", "One purchase, no subscription."]),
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

# messages: from, to, y, side, lines, a heart after them. Somebody writes them, so three dots come first
TALK = {"gift": [(0, 3, 190, "in", ["don't buy me anything", "for my birthday"], None), (1.3, 3, 420, "out", ["ok. I won't buy anything"], None),
                 (17.6, 20.5, 190, "in", ["ok. not crying"], None), (18.9, 20.5, 340, "out", ["sure."], None)],
        "order": [(13.75, 15.2, 210, "in", ["she loved the candle.", "she's keeping the box"], YELLOW)]}.get(name, [])
RED = (194, 39, 79)
def pop(img, o, x, y, corner, u):
    """Comes out of its corner, a little too large at first."""
    s = 1 if u >= 1 else 0.55 + 0.45 * (1 + 2.2 * (u - 1) ** 3 + 1.2 * (u - 1) ** 2)
    if s != 1:
        n = o.resize((max(1, round(o.width * s)), max(1, round(o.height * s))), Image.BICUBIC); n.putalpha(n.getchannel("A").point(lambda v: int(v * min(1, u * 2.5))))
        y += o.height - n.height; x += o.width - n.width if corner == "out" else 0; o = n
    img.alpha_composite(o, (round(x), round(y)))
def bubble(side, tw, th):
    q = 3; w_, h_ = round((tw + 92) * K), round((th + 56) * K); m = Image.new("L", (w_ * q, h_ * q), 0); d = ImageDraw.Draw(m); r = round(min(58, (th + 56) / 2) * K * q)
    d.rounded_rectangle((0, 0, m.width - 1, m.height - 1), r, fill=255); b = r // 4  # the corner it is spoken from is nearly square
    d.rounded_rectangle((0, m.height - r - 1, r, m.height - 1) if side == "in" else (m.width - r - 1, m.height - r - 1, m.width - 1, m.height - 1), b, fill=255)
    o = Image.new("RGBA", (w_, h_), (WHITE if side == "in" else RED) + (255,)); o.putalpha(m.resize(o.size, Image.LANCZOS)); return o
def talk(img, t):
    for (a, b, y, side, lines, love) in TALK:
        if not a - 0.75 <= t < b: continue
        f = font(64, False); step, tw = 80, max(f.getlength(l) for l in lines) / K + (82 if love else 0); c = INK if side == "in" else WHITE
        if t < a: # writing
            if a == 0: continue
            o = bubble(side, 96, 64); d = ImageDraw.Draw(o)
            for i in range(3): e = max(0, np.sin((t - a) * 9 - i * 0.9)); cx, cy = (46 + 14 + i * 34) * K, (60 - 9 * e) * K; d.ellipse((cx - 10 * K, cy - 10 * K, cx + 10 * K, cy + 10 * K), fill=c + (int(120 + 110 * e),))
            pop(img, o, 60 * K if side == "in" else (W - 60) * K - o.width, y * K, side, (t - a + 0.75) / 0.2); continue
        o = bubble(side, tw, step * len(lines)); d = ImageDraw.Draw(o)
        for i, l in enumerate(lines): d.text((46 * K, (24 + i * step) * K), l, font=f, fill=c + (255,))
        if love:
            cx, cy, r = (46 + tw - 32) * K, (24 + (len(lines) - 1) * step + 46) * K, 30 * K; q = 4; hq = Image.new("L", (round(2.4 * r) * q, round(2.4 * r) * q), 0)
            ImageDraw.Draw(hq).polygon([(hq.width / 2 + 16 * np.sin(v) ** 3 * r * q / 16, hq.height / 2 - (13 * np.cos(v) - 5 * np.cos(2 * v) - 2 * np.cos(3 * v) - np.cos(4 * v) + 2) * r * q / 16) for v in np.linspace(0, 2 * np.pi, 80)], fill=255)
            hq = hq.resize((hq.width // q, hq.height // q), Image.LANCZOS); g = Image.new("RGBA", hq.size, (242, 183, 5, 255)); g.putalpha(hq); o.alpha_composite(g, (round(cx - hq.width / 2), round(cy - hq.height / 2)))
        # the first one is there from the first picture on
        pop(img, o, 60 * K if side == "in" else (W - 60) * K - o.width, y * K, side, 1 if a == 0 else (t - a) / 0.24)
def slip(img, t):
    """The order, with what the buyer wrote."""
    if name != "order" or t >= 3.4: return
    e = part(t, 3.05, 3.4) ** 2; q = 3; w_, h_ = 960, 590; m = Image.new("L", (round(w_ * K) * q, round(h_ * K) * q), 0); ImageDraw.Draw(m).rounded_rectangle((0, 0, m.width - 1, m.height - 1), 44 * K * q, fill=255)
    o = Image.new("RGBA", (m.width // q, m.height // q), WHITE + (255,)); o.putalpha(m.resize(o.size, Image.LANCZOS)); d = ImageDraw.Draw(o); gray = (92, 112, 107)
    d.text((56 * K, 40 * K), "New order", font=font(44, False), fill=gray + (255,)); d.text((56 * K, 92 * K), "1 candle, honey + fig", font=font(60), fill=INK + (255,))
    d.line((56 * K, 196 * K, (w_ - 56) * K, 196 * K), fill=(214, 222, 219, 255), width=max(1, round(3 * K))); d.text((56 * K, 218 * K), "Note from the buyer", font=font(44, False), fill=gray + (255,))
    for i, l in enumerate(["It's for my mom.", "She turns 70 on Sunday.", "She loves yellow."]): d.text((56 * K, (280 + i * 90) * K), l, font=font(74), fill=INK + (255,))
    y = round((190 - 900 * e) * K); img.alpha_composite(o.crop((0, max(0, -y), o.width, o.height)) if y < 0 else o, (round((W - w_) / 2 * K), max(0, y))) if y > -o.height else None
def part(t, a, b): return min(1, max(0, (t - a) / (b - a)))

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
# for the stories: when the phone is there, and the pictures with the moment each comes. A tap comes just before, at a place on the page of 393 points
PHONE = {"etsy": (5, 7.5, []), "gift": (3, 5.5, [(0, "gift-0", None), (0.95, "gift-1", (346, 538)), (1.55, "gift-2", (61, 716))]),
         "order": (6.3, 9.2, [(0, "order-0", None)] + [(0.55 + i * 0.07, f"order-{i}", None) for i in range(1, 9)] + [(1.45, "order-9", (311, 388)), (1.85, "order-10", (347, 482)), (2.25, "order-11", (61, 716))])}.get(name)
def touch(img, x, y, on):
    o = Image.new("RGBA", img.size, (0, 0, 0, 0)); ImageDraw.Draw(o).ellipse([(x - 40) * K, (y - 40) * K, (x + 40) * K, (y + 40) * K], fill=(13, 48, 42, int(95 * on)), outline=(255, 255, 255, int(200 * on)), width=max(1, round(4 * K))); img.alpha_composite(o)
def phone(img, t):
    """The page of the app, in a phone that slides in; a finger drags the ruler or taps."""
    if not PHONE or not PHONE[0] <= t < PHONE[1]: return
    u = t - PHONE[0]; steps = PHONE[2]; pw, r, b = 640, 74, 13; ph = round(pw * 852 / 393)
    i = [p for (a, p, _) in steps if u >= a][-1] if steps else "typing-%02d" % int(min(53, max(0, (u - 0.45) * FPS)))
    if i not in pages: pages[i] = Image.open(f"{ui}/{i}.png").convert("RGB").resize((round(pw * K), round(ph * K)), Image.LANCZOS)
    e = 1 - (1 - min(1, u / 0.4)) ** 4; x0, y0 = (W - pw) / 2, 300 + (1 - e) * 1700
    q = 2; o = Image.new("L", (round((pw + 2 * b) * K) * q, round((ph + 2 * b) * K) * q), 0); ImageDraw.Draw(o).rounded_rectangle((0, 0, o.width - 1, o.height - 1), (r + b) * K * q, fill=255)
    body = Image.new("RGBA", (o.width // q, o.height // q), (16, 20, 19, 255)); body.putalpha(o.resize(body.size, Image.LANCZOS))
    m = Image.new("L", (pages[i].width * q, pages[i].height * q), 0); ImageDraw.Draw(m).rounded_rectangle((0, 0, m.width - 1, m.height - 1), r * K * q, fill=255); body.paste(pages[i], (round(b * K), round(b * K)), m.resize(pages[i].size, Image.LANCZOS))
    ImageDraw.Draw(body).rounded_rectangle([round((b + pw / 2 + s * 100) * K) if n % 2 == 0 else round((b + v) * K) for n, (s, v) in enumerate([(-1, 0), (0, 18), (1, 0), (0, 74)])], 28 * K, fill=(0, 0, 0, 255))
    if y0 < H:
        piece = body.crop((0, 0, body.width, min(body.height, h - round(y0 * K)))); img.alpha_composite(piece, (round((x0 - b) * K), round(y0 * K)))
    for (a, _, p) in steps:
        if p and abs(u - a) < 0.17: touch(img, x0 + p[0] * pw / 393, y0 + p[1] * pw / 393, min(1, (0.17 - abs(u - a)) / 0.08))
    if name == "order" and 0.5 < u < 1.15: s = part(u, 0.6, 1.1); touch(img, x0 + (150 + 130 * s * s * (3 - 2 * s)) * pw / 393, y0 + 545 * pw / 393, min(1, (u - 0.5) / 0.08, (1.15 - u) / 0.08))
    if steps: return
    v = (u - 0.45) * FPS / 53 * 3  # one drag per size
    if 0 <= v < 3:
        g = v - int(v); s = min(1, g / 0.8); s = s * s * (3 - 2 * s); on = min(1, g / 0.08, (1 - g) / 0.12); sc = pw / 393; x, y = x0 + (250 + [70, 60, 45][int(v)] * (s - 0.5) * 1.6) * sc, y0 + 566 * sc
        touch(img, x, y, on)

subprocess.run([tool, "marks", f"{work}/{name}.json", name], check=True); MARKS = json.load(open(f"{work}/{name}.json")); N = len(MARKS)
def frame(j):
    f, d = j; img = Image.frombytes("RGBA", (w, h), d); t = f / FPS
    marks(img, MARKS[f], t); phone(img, t); slip(img, t); words(img, t); talk(img, t); return img.convert("RGB")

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
    elif name == "gift":
        def said(t, out): put(t, note(A[5 if out else 3], .26, .5), .3 if out else -.3); put(t + .07, note(A[7 if out else 5], .2, .5), .3 if out else -.3)
        for t in (.6, .78, .96, 18.2, 18.36, 18.55): put(t, tick(.1), .3)
        said(1.3, True); put(3, swish(.42, 300, 3000, .3))
        for i, t in enumerate((3.95, 4.55)): put(t, knock(.34, 420)); put(t + .02, note(A[3 + 2 * i], .24, .6))
        put(5.5, swish(.3, 400, 2500, .16)); put(5.62, knife(.42, .16)); put(6.02, knife(.68, .4)); put(6.85, swish(.3, 700, 5000, .2))
        for i, t in enumerate((7.35, 8.05, 8.75, 9.45)): put(t - .34, swish(.32, 500, 2600, .16)); put(t - .02, thud(.62, 110 + 8 * i)); put(t, note(A[[0, 2, 4, 5][i]], .28))
        put(9.95, swish(.35, 300, 2200, .26)); put(10.28, thud(.7, 92)); put(10.4, paper(1.0, .55)); put(11.4, swish(.6, 250, 1800, .3)); put(12.08, thud(1.0, 80)); put(12.1, note(A[3], .26))
        put(13.2, swish(.7, 250, 1900, .3), .3); put(13.5, paper(.6, .3))
        for i, d in enumerate((0, .07, .03, .1)): put(14.1 + d, thud(.75, 84 + 7 * i), [-.1, .5, 0, -.5][i]); put(16.05 + [.06, 0, .1, .03][i], thud(.75, 90 + 7 * i), [-.1, .5, 0, -.5][i])
        for i, n in enumerate((0, 3, 5)): put(14.14 + i * .08, note(A[n], .26, 1.2))
        put(15.5, paper(.5, .3))
        for i, n in enumerate((3, 5, 7, 10)): put(16.15 + i * .1, note(A[n], .28, 1.5))
        said(17.6, False); said(18.9, True); e = 20.5
    elif name == "order":
        put(.05, note(A[5], .3, 1.0)); put(.17, note(A[7], .3, 1.2)); put(3.05, swish(.35, 400, 2600, .22)); put(3.36, swish(.6, 200, 1500, .3), .4); put(3.94, thud(.8, 82), .2); put(5.1, swish(.5, 200, 1700, .28), .5)
        put(6.3, swish(.42, 300, 3000, .3))
        for i in range(1, 9): put(6.3 + .55 + i * .07, tick(.26))
        for i, t in enumerate((7.75, 8.15, 8.55)): put(t, knock(.34, 420)); put(t + .02, note(A[1 + 2 * i], .24, .6))
        put(9.2, swish(.3, 400, 2500, .16)); put(9.3, paper(1.4, .55)); put(10.7, knock(.4)); put(10.95, swish(.5, 250, 1800, .26)); put(11.46, thud(.95, 88)); put(11.55, swish(.4, 700, 4000, .16)); put(11.98, knock(.36, 300))
        put(12.2, swish(.75, 250, 1800, .3)); put(12.98, thud(1.0, 80))
        for i, n in enumerate((0, 3, 5)): put(13.0 + i * .08, note(A[n], .28, 1.2))
        put(13.75, note(A[5], .28, .5), -.3); put(13.82, note(A[8], .22, .6), -.3)
        for i in range(3): put(15.2 + i * 2.5 / 3, note(A[[2, 4, 7][i]], .34)); put(15.2 + i * 2.5 / 3, knock(.3, 260))
        e = 17.7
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
