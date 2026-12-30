"""Draws everything the app carries as a finished picture, so that nothing has to be drawn on the phone before it can be seen:
the opening (two films with their first and last pictures) and every box alone. Needs Swift, ffmpeg, Pillow and numpy.
  swift build -c release --product foldtool
  python3 tools/art.py <path to foldtool> <work folder> [film] [plates]"""
import glob, os, re, subprocess, sys
from multiprocessing import Pool
import numpy as np
from PIL import Image

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
OUT, SETS, tool, work = ROOT + "/Foldsmith/Pictures", ROOT + "/Foldsmith/Assets.xcassets", os.path.abspath(sys.argv[1]), sys.argv[2]
what = sys.argv[3:] or ["film", "plates"]
os.makedirs(OUT, exist_ok=True); os.makedirs(work, exist_ok=True)
CUTS = {"tall": (390, 850, 2, 3), "wide": (1376, 1500, 1.5, 2)}  # points, scale of the film, scale of the last picture
FRAMES = 177


def film(name):
    w, h, k, sharp = CUTS[name]
    W, H = int(w * k), int(h * k); size = W * H * 4
    n = os.cpu_count()
    # the pictures are drawn by several at once and put into one film in order
    parts = [subprocess.Popen([tool, "film", "-", name, str(k), str(i), str(n)], stdout=subprocess.PIPE) for i in range(n)]
    # the numbers mean the same colours as in the pictures of the app: sRGB
    out = subprocess.Popen(["ffmpeg", "-y", "-loglevel", "error", "-f", "rawvideo", "-pix_fmt", "rgba", "-s", f"{W}x{H}", "-r", "60", "-i", "-",
        "-vf", "scale=out_color_matrix=bt709:out_range=tv:flags=accurate_rnd+full_chroma_int", "-c:v", "libx264", "-profile:v", "high", "-pix_fmt", "yuv420p", "-crf", "18", "-preset", "slow", "-tune", "animation",
        "-g", "60", "-bf", "2", "-colorspace", "bt709", "-color_primaries", "bt709", "-color_trc", "iec61966-2-1", "-color_range", "tv", "-movflags", "+faststart", f"{OUT}/opening-{name}.mp4"], stdin=subprocess.PIPE)
    for f in range(FRAMES):
        d = parts[f % n].stdout.read(size); assert len(d) == size, f
        out.stdin.write(d)
    out.stdin.close(); assert out.wait() == 0
    d = subprocess.run([tool, "film", "-", name, str(sharp), str(FRAMES - 1), "1"], stdout=subprocess.PIPE, check=True).stdout
    Image.frombytes("RGBA", (int(w * sharp), int(h * sharp)), d).convert("RGB").save(f"{OUT}/opening-{name}.webp", quality=88, method=6)


def load(path):
    d = np.fromfile(path, np.uint8); w = int(d[18:22].view(np.int32)[0]); h = -int(d[22:26].view(np.int32)[0])
    return d[54:].reshape(h, w, 4)[..., [2, 1, 0, 3]].astype(float)


def straight(a):  # colours come multiplied by their opacity
    a = a.copy(); k = np.maximum(a[..., 3:], 1) / 255; a[..., :3] = np.minimum(255, a[..., :3] / k); return a


def save(f):
    name = os.path.basename(f)[:-4]; a = straight(load(f)); solid = a[..., 3] > 253
    ys, xs = np.where(solid.any(1))[0], np.where(solid.any(0))[0]
    x0, x1, y0, y1 = xs[0], xs[-1] + 1, ys[0], ys[-1] + 1; n = max(x1 - x0, y1 - y0)
    if name.startswith("start"): launch(name, a); return None  # the first picture of the opening, for the launch screen too
    # only as much room as the shadow needs, and that fades out before the edge
    l, r, t, b = [int(n * k) for k in (.18, .22, .1, .22)]
    L, T, R, B = max(0, x0 - l), max(0, y0 - t), min(a.shape[1], x1 + r), min(a.shape[0], y1 + b)
    e = lambda s, lo, hi, p, q: np.clip(np.minimum((np.arange(s, dtype=float) - lo) / p, (hi - 1 - np.arange(s, dtype=float)) / q), 0, 1)
    m = np.minimum.outer(e(a.shape[0], T, B, max(1, y0 - T), max(1, B - y1)), e(a.shape[1], L, R, max(1, x0 - L), max(1, R - x1))) ; m = m * m * (3 - 2 * m)
    a[..., 3] = np.where(solid, a[..., 3], a[..., 3] * m)
    a = a[T:B, L:R]; h, w = a.shape[:2]
    Image.fromarray(np.uint8(np.round(a)), "RGBA").save(f"{OUT}/box-{name}.webp", quality=88, method=6)
    return f'        "{name}": Plate(w: {w}, h: {h}, x: {x0 - L}, y: {y0 - T}, wide: {x1 - x0}, high: {y1 - y0}),\n'


def plates():
    folder = work + "/plates"; os.makedirs(folder, exist_ok=True)
    names = re.findall(r"StyleInfo\(id: \.(\w+)", open(ROOT + "/Foldsmith/Core/Spec.swift").read()) + ["letter" + chr(65 + i) for i in range(26)] + ["digit%d" % i for i in range(10)] + ["offer"]
    groups = [names[i::os.cpu_count()] + ["start-tall", "start-wide"][i:i + 1] for i in range(os.cpu_count())] if names else [[]]
    assert not any(p.wait() for p in [subprocess.Popen([tool, "plates", folder] + g) for g in groups])
    with Pool() as pool: rows = [r for r in pool.map(save, sorted(glob.glob(folder + "/*.bmp")), 1) if r]
    open(ROOT + "/Foldsmith/App/Plates.swift", "w").write(
        "// Written by tools/art.py: where the box is in its picture, in pixels. The rest of the picture is room for the shadow.\n\nextension Plate {\n    static let all: [String: Plate] = [\n" + "".join(rows) + "    ]\n}\n")


def launch(name, a):
    pad = name.endswith("wide"); folder = f"{SETS}/Start.imageset"; os.makedirs(folder, exist_ok=True)
    i = Image.fromarray(np.uint8(np.round(a)), "RGBA"); pt = i.width / 3
    for k in (2,) if pad else (2, 3):
        i.resize((round(pt * k),) * 2, Image.LANCZOS).save(f"{folder}/{name}@{k}x.png", optimize=True)
    img = lambda idiom, k, f: f'    {{ "idiom" : "{idiom}", "scale" : "{k}x", "filename" : "{f}" }}'
    open(folder + "/Contents.json", "w").write('{\n  "images" : [\n' + ",\n".join([img("iphone", 2, "start-tall@2x.png"), img("iphone", 3, "start-tall@3x.png"), img("ipad", 2, "start-wide@2x.png")]) + '\n  ],\n  "info" : { "author" : "xcode", "version" : 1 }\n}\n')


if "plates" in what: plates()
if "film" in what: film("tall"); film("wide")
for f in sorted(os.listdir(OUT)): print(f, os.path.getsize(OUT + "/" + f) // 1024, "KB")
