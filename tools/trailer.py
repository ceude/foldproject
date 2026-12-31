"""The film for the App Store page: the app itself, recorded by the simulator (.github/workflows/film.yml), with a few words on a sheet of card below.
  tools/trailer.py <folder with en-US-studio.mp4, en-US-home.mp4, en-US-open.mp4> <locale> <out.mp4 | out.png> [seconds for a picture …]
Apple wants nothing but the app in it: no phone around it, no hands, no prices. 886 x 1920, 30 pictures a second, 15 to 30 seconds, stereo.
Needs ffmpeg, Pillow and numpy; for Japanese and Korean the Noto fonts in ~/.fonts."""
import glob, os, re, subprocess, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFont
import sound

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
W, H, FPS, BEAT = 886, 1920, 30, .625; k = W / 440  # points of the screen
CARD, INK = (234, 180, 168), (13, 48, 42)
# where the parts begin, and how far into a recording the last two start
SIZE, PRINT, CUT, FOLD, LOOK, HOME, OPEN, END = 2.5, 7.5, 8.75, 10, 15, 17.5, 21.25, 26.25
WORDS = {  # hook, size, print, cut, fold, look, home, end, note
    "en-US": ["Box too big?", "Set your\nown size.", "Print it.", "Or cut it.", "Then fold.", "In your\ncolors.", "123 templates.\nAny size.", "Boxes that fit.", "Most boxes, SVG and DXF need the\nfull version (in-app purchase)."],
    "de-DE": ["Box zu groß?", "Stell deine\nMaße ein.", "Drucken.", "Oder plotten.", "Dann falten.", "In deinen\nFarben.", "123 Vorlagen.\nJede Größe.", "Boxen, die passen.", "Die meisten Boxen, SVG und DXF gibt es\nin der Vollversion (In-App-Kauf)."],
    "fr-FR": ["Boîte trop\ngrande ?", "Réglez vos\ndimensions.", "Imprimez.", "Ou découpez.", "Puis pliez.", "À vos\ncouleurs.", "123 modèles.\nToute taille.", "La boîte qui va.", "La plupart des boîtes, SVG et DXF : version\ncomplète (achat intégré)."],
    "es-ES": ["¿Caja muy\ngrande?", "Ajusta tus\nmedidas.", "Imprime.", "O corta.", "Y pliega.", "Con tus\ncolores.", "123 modelos.\nA tu medida.", "Cajas a medida.", "La mayoría de las cajas, SVG y DXF: versión\ncompleta (compra dentro de la app)."],
    "tr": ["Kutu büyük mü\ngeldi?", "Kendi\nölçünü gir.", "Yazdır.", "Ya da kestir.", "Sonra katla.", "Kendi\nrenklerinle.", "123 şablon.\nHer ölçüde.", "Tam oturan kutular.", "Kutuların çoğu, SVG ve DXF tam sürümde\n(uygulama içi satın alma)."],
    "ja": ["箱、大きすぎ\nませんか？", "サイズは\n思いのまま。", "印刷でも、", "カットでも。", "あとは折るだけ。", "色も柄も\n選べる。", "型紙は123種類。\nサイズは自由。", "ぴったりの箱を。", "多くの箱とSVG・DXFはフルバージョン\n（App内課金）で使えます。"],
    "ko": ["상자가 너무\n크지 않나요?", "원하는 크기로\n맞추세요.", "인쇄해도,", "재단해도.", "이제 접기만.", "색과 무늬도\n고르세요.", "도안 123종.\n크기는 자유.", "딱 맞는 상자.", "대부분의 상자와 SVG·DXF는 정식 버전\n(앱 내 구입)에서 쓸 수 있어요."],
}
src, locale, out = sys.argv[1:4]; TEXT = WORDS[locale]
def face(size, heavy=True):
    if locale in ("ja", "ko"):
        f = ImageFont.truetype(os.path.expanduser(f"~/.fonts/NotoSans{'JP' if locale == 'ja' else 'KR'}.ttf"), round(size * (.88 if heavy else .94))); f.set_variation_by_axes([600 if heavy else 450]); return f
    return ImageFont.truetype(f"{ROOT}/Foldsmith/Fonts/FunnelDisplay-{'Medium' if heavy else 'Regular'}.ttf", size)
BIG = 108
while max(face(BIG).getlength(l) for t in TEXT[:8] for l in t.split("\n")) > W - 120: BIG -= 2
SMALL = 38
while max(face(SMALL, False).getlength(l) for l in TEXT[8].split("\n")) > W - 120: SMALL -= 1
STEP = round(BIG * 1.06); TOP = 50

# MARK: the recordings
def codes(path):
    """What the row of fields at the foot says in every recorded picture; 0 when it can't be read."""
    keep = path + ".npy"
    if os.path.exists(keep) and os.path.getmtime(keep) > os.path.getmtime(path): return np.load(keep)
    raw = subprocess.run(["ffmpeg", "-v", "fatal", "-i", path, "-vf", "crop=960:48:180:2682,scale=16:1:flags=area,format=gray", "-fps_mode", "passthrough", "-f", "rawvideo", "-"], stdout=subprocess.PIPE, check=True).stdout
    a = np.frombuffer(raw, np.uint8).reshape(-1, 16); b = a > 128; good = ((a < 70) | (a > 185)).all(1) & b[:, 0] & ~b[:, 1]
    n = (b[:, 2:15] * (1 << np.arange(12, -1, -1))).sum(1); odd = b[:, 2:15].sum(1) % 2 == 1
    n = np.where(good & (odd == b[:, 15]), n, 0); np.save(keep, n); return n
def film(name):
    p = f"{src}/{locale}-{name}.mp4"
    parts = sorted(glob.glob(p + ".part-*"))
    if parts and not os.path.exists(p):
        with open(p, "wb") as f: [f.write(open(q, "rb").read()) for q in parts]
    return p
def folds(path):
    """The moment (in seconds, on the clock of the fields at the foot) the yellow cross of the opening begins to fold up: the app needs now more, now less time until its film rolls."""
    c = codes(path); a = subprocess.run(["ffmpeg", "-v", "fatal", "-i", path, "-vf", "crop=1320:1400:0:500,scale=66:70:flags=area,format=rgb24", "-fps_mode", "passthrough", "-f", "rawvideo", "-"], stdout=subprocess.PIPE, check=True).stdout
    a = np.frombuffer(a, np.uint8).reshape(len(c), -1, 3); y = ((a[..., 0] > 190) & (a[..., 2] < 120)).sum(1); w = np.flatnonzero((c > 30) & (c < 600)); return int(c[w[np.flatnonzero(y[w] < .8 * y[w].max())[0]]]) / 60
def pictures(path, which):
    """The pictures with these numbers, which never go back; one may come more than once."""
    some = sorted(set(which)); pick = "+".join(f"eq(n\\,{i})" for i in some)
    p = subprocess.Popen(["ffmpeg", "-v", "error", "-i", path, "-vf", f"select='{pick}',scale={W}:1925:flags=lanczos:in_color_matrix=bt709:in_range=tv:out_range=pc,format=rgb24,crop={W}:{H}:0:0", "-fps_mode", "passthrough", "-f", "rawvideo", "-"], stdout=subprocess.PIPE)
    at = {}; last = None; it = iter(some)
    for i in which:
        if i != last: a = np.frombuffer(p.stdout.read(W * H * 3), np.uint8).reshape(H, W, 3); last = i
        yield a
    p.stdout.close(); p.wait()
def plan():
    """For every moment of the film the recording and the number of the picture."""
    c = codes(film("studio")); n = round(HOME * FPS); lost = []; one = []
    n0 = int(c[(c > 0) & (c <= n)].min()); slow = round(SIZE * FPS) # the recording began late: the lid takes its time instead of standing still
    for i in range(1, n + 1):
        w = np.flatnonzero(c == (i if i > slow else round(n0 + (i - 1) * (slow - n0) / (slow - 1))))
        if len(w): one.append(int(w[-1]))
        else: lost.append(i); one.append(one[-1])
    print(locale, "studio:", len(c), "recorded,", n - len(lost), "of", n, "found", lost[:12])
    def real(name, start, count):
        c = codes(film(name)); w = np.flatnonzero((c > 0) & (c < 8000)); r = [int(w[min(len(w) - 1, np.searchsorted(np.maximum.accumulate(c[w]), (start + i / FPS) * 60))]) for i in range(count)]
        print(locale, name + ":", len(c), "recorded,", len(set(r)), "different of", len(r)); return r
    log = open(f"{src}/{locale}-home.txt").read(); marks = {m[1].strip(): float(m[0]) for m in re.findall(r"MARK ([\d.]+) (.*)", log)}
    there = next(v for a, v in marks.items() if a.startswith("page there")); tap = marks["tap gift"] - there
    return [("studio", one), ("home", real("home", tap - TAP, round(OPEN * FPS) - n)), ("open", real("open", folds(film("open")) - FOLDS, round(END * FPS) - round(OPEN * FPS)))]
FOLDS = .763  # and here the cross folds up so long after its part begins
TAP = .625  # the first shelf is tapped so long after its part begins

# MARK: what is laid over it
def part(t, a, b): return min(1, max(0, (t - a) / (b - a)))
def soft(x): return x * x * (3 - 2 * x)
def height(lines, note=False): return TOP + STEP * lines + (18 + 2 * round(SMALL * 1.35) if note else 0) + 62
TALL = [(0, height(2)), (FOLD, height(1)), (LOOK, height(2)), (OPEN, height(1, True))]
def tall(t):
    a = [v for s, v in TALL if t >= s]; s = [s for s, v in TALL if t >= s][-1]; return a[0] if len(a) == 1 else a[-2] + (a[-1] - a[-2]) * soft(part(t, s, s + .35))
def sheet():
    q = 3; w, h = W * q, 760 * q; m = Image.new("L", (w, h), 0); ImageDraw.Draw(m).rounded_rectangle((0, 0, w - 1, h + 200), 24 * k * q, fill=255); m = np.asarray(m.resize((W, 760), Image.LANCZOS)) / 255.0
    g = np.random.default_rng(3).normal(0, 1, (760, W)); g = (g + np.roll(g, 1, 0) + np.roll(g, 1, 1) + np.roll(g, (1, 1), (0, 1))) / 2
    return (np.array(CARD) + g[..., None] * 2.0).clip(0, 255), m
PAPER, EDGE = sheet()
SHADE = np.exp(-(np.arange(60)[::-1] / 17.0) ** 1.3)[:, None, None] * .30
def lay(a, t):
    y = H - round(tall(t)); a = a.astype(np.float32); a[y - 60 + 14:y + 14] *= 1 - SHADE; n = H - y; e = EDGE[:n, :, None]; a[y:] = a[y:] * (1 - e) + PAPER[:n] * e; return a.clip(0, 255).astype(np.uint8), y
def line(img, text, x, y, f, age):
    """A line that is folded up from below, like the walls of a box."""
    up = 1 - (1 - min(1, age / .2)) ** 3 if age < 9 else 1; th = round(f.size * 1.3)
    if up >= 1: ImageDraw.Draw(img).text((x, y), text, font=f, fill=INK); return
    t = Image.new("RGBA", (int(f.getlength(text)) + 8, th), INK + (0,)); ImageDraw.Draw(t).text((0, 0), text, font=f, fill=INK + (255,)); n = max(1, int(th * up)); t = t.resize((t.width, n), Image.BICUBIC)
    t.putalpha(t.getchannel("A").point(lambda v: int(v * min(1, age / .12)))); img.paste(t, (int(x), int(y + (th - n) * .8)), t)
SAY = [(0, SIZE, [(0, TEXT[0])]), (SIZE, PRINT, [(SIZE, TEXT[1])]), (PRINT, FOLD, [(PRINT, TEXT[2]), (CUT, TEXT[3])]), (FOLD, LOOK, [(FOLD, TEXT[4])]), (LOOK, HOME, [(LOOK, TEXT[5])]), (HOME, OPEN, [(HOME, TEXT[6])]), (OPEN, 99, [(OPEN + .1, TEXT[7])])]
def words(img, t, y):
    y += TOP - round(BIG * .16); f = face(BIG)
    for a, b, lines in SAY:
        if not a <= t < b: continue
        n = 0
        for s, text in lines:
            for l in text.split("\n"):
                # the first picture is the one people see first: everything is there
                if t >= s + .07 * n: line(img, l, 60, y + n * STEP, f, 9.9 if a == 0 else t - s - .07 * n + 1 / FPS)
                n += 1
        if a == OPEN and t > OPEN + .8:
            for i, l in enumerate(TEXT[8].split("\n")): line(img, l, 62, y + STEP + 26 + i * round(SMALL * 1.35), face(SMALL, False), t - OPEN - .8)
# a finger: from, to, from where to where (points on a screen 440 wide)
TOUCH = [(2.78, 3.12, (120, 640), (330, 640)), (3.98, 4.12, (167, 556), (167, 556)), (4.2, 4.5, (130, 640), (310, 640)), (5.08, 5.22, (271, 556), (271, 556)), (5.3, 5.58, (150, 640), (300, 640)),
         (8.6, 8.8, (303, 101), (303, 101)), (HOME + .28, HOME + .46, (122, 686), (122, 686))]
def finger(img, t):
    for a, b, p, q in TOUCH:
        on = min(1, part(t, a - .09, a), 1 - part(t, b, b + .12))
        if on <= 0: continue
        e = part(t, a, b); x, y = (p[0] + (q[0] - p[0]) * e) * k, (p[1] + (q[1] - p[1]) * e) * k; r = 21 * k * (1.18 - .18 * on); s = 3; n = int(r * 2 + 12)
        o = Image.new("RGBA", (n * s, n * s), (0, 0, 0, 0)); ImageDraw.Draw(o).ellipse([(n / 2 - r) * s, (n / 2 - r) * s, (n / 2 + r) * s, (n / 2 + r) * s], fill=(13, 48, 42, int(105 * on)), outline=(255, 255, 255, int(225 * on)), width=round(2.2 * k * s))
        o = o.resize((n, n), Image.LANCZOS); img.paste(o, (round(x - n / 2), round(y - n / 2)), o)
def picture(a, t):
    a, y = lay(a, t); img = Image.fromarray(a); finger(img, t); words(img, t, y); return img

def score(path):
    s = sound; T = s.Track(END); T.bed(BEAT, round(END / BEAT), [(0, "p"), (4, "pbs"), (12, "pbsk"), (16, "pbskc"), (28, "pbskc"), (34, "ps"), (38, "pb")], p=.8)
    T.put(.1, s.paper(.7, .3)); T.put(.9, s.knock(.25, 190))
    for a, b, n in ((2.9, 3.95, 26), (4.15, 5.05, 22), (5.25, 6.05, 16)):  # the ruler glides out
        for i in range(n): T.put(a + (b - a) * (1 - (1 - i / n) ** (1 / 2.2)), s.tick(.13))
        T.put(b, s.knock(.2, 420))
    T.put(6.3, s.swish(.5, 250, 1800, .2)); T.put(6.88, s.thud(.75, 90))
    T.put(PRINT, s.swish(.3, 500, 4000, .2)); T.put(CUT - .05, s.tick(.3)); T.put(CUT + .05, s.knife(.9, .2)); T.put(FOLD, s.swish(.3, 400, 3000, .18))
    for i in range(1, 4): T.put(FOLD + i * 1.25 + .05, s.paper(.85, .38)); T.put(FOLD + i * 1.25 + .98, s.knock(.36, 230) if i < 3 else s.thud(.8, 86))
    for i in range(8): T.put(LOOK + i * .3125, s.pluck(74 + (0, 2, 4, 7, 9, 12, 14, 16)[i], .2, .6))
    for t in (HOME + TAP, HOME + TAP + 1.875): T.put(t, s.tick(.3)); T.put(t + .04, s.swish(.45, 500, 3500, .2)); [T.put(t + .3 + i * .05, s.knock(.13, 200 + 30 * i), (-.5, .4, -.2, .5)[i]) for i in range(4)]
    T.put(OPEN + .15, s.paper(.95, .42)); T.put(OPEN + 1.2, s.swish(.6, 250, 1700, .22)); T.put(OPEN + 1.75, s.thud(.8, 84))
    for i, a in enumerate((1.95, 2.07, 2.2, 2.33, 2.48)): T.put(OPEN + a, s.knock(.36, 180 + 25 * i), (-.4, .5, -.6, .6, -.2)[i])
    T.write(path, .8)

if __name__ == "__main__":
    clips = plan(); every = [(name, i) for name, l in clips for i in l]; assert len(every) == round(END * FPS), len(every)
    if out.endswith(".png"):
        want = sorted(float(x) for x in sys.argv[4:]); tiles = []
        for part_ in ("studio", "home", "open"):
            some = [(t, i) for t in want for name, i in [every[min(len(every) - 1, round(t * FPS))]] if name == part_]
            if some: tiles += [picture(a, t) for a, (t, i) in zip(pictures(film(part_), [i for t, i in some]), some)]
        n = min(len(tiles), 7); s = Image.new("RGB", (n * 443, -(-len(tiles) // n) * 960)); [s.paste(q.resize((443, 960), Image.LANCZOS), (i % n * 443, i // n * 960)) for i, q in enumerate(tiles)]; s.save(out); sys.exit()
    wav = out[:-4] + ".wav"; score(wav)
    enc = subprocess.Popen(["ffmpeg", "-y", "-loglevel", "error", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", f"{W}x{H}", "-r", str(FPS), "-i", "-", "-i", wav, "-vf", "scale=out_color_matrix=bt709:out_range=tv", "-c:v", "libx264", "-profile:v", "high", "-level", "4.0",
        "-pix_fmt", "yuv420p", "-preset", "slow", "-b:v", "10M", "-maxrate", "12M", "-bufsize", "12M", "-g", "30", "-colorspace", "bt709", "-color_primaries", "bt709", "-color_trc", "bt709", "-color_range", "tv", "-af", "loudnorm=I=-16:TP=-1.5:LRA=11", "-ar", "48000", "-ac", "2", "-c:a", "aac", "-b:a", "256k", "-movflags", "+faststart", out], stdin=subprocess.PIPE)
    n = 0
    for name, l in clips:
        for a in pictures(film(name), l): enc.stdin.write(picture(a, n / FPS).tobytes()); n += 1
    enc.stdin.close(); assert enc.wait() == 0; print(out, n / FPS, "s", os.path.getsize(out) // 1024, "KB")
