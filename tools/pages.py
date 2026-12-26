# Reads the printed pages back and compares them with the cutting file, line by line in length:
#   foldtool pages <folder> && python3 tools/pages.py <folder>
# On one large sheet every cut and every fold is there once and at true size. On A4 nothing is missing; what lies where pages overlap is there twice.
import glob, math, os, re, sys
from multiprocessing import Pool
import pypdf
MM = 25.4 / 72

def curve(a, b, c, d, n=24):
    at = lambda t: tuple((1 - t) ** 3 * a[i] + 3 * t * (1 - t) ** 2 * b[i] + 3 * t * t * (1 - t) * c[i] + t ** 3 * d[i] for i in (0, 1))
    return [at(i / n) for i in range(1, n + 1)]

def strokes(page):
    """All stroked paths as (gray, dashed, points in mm)."""
    out, stack, m, gray, dash, path = [], [], (1, 0, 0, 1, 0, 0), "0", False, []
    for args, op in pypdf.generic.ContentStream(page.get_contents(), page.pdf).operations:
        op, v = op.decode(), [float(x) for x in args if isinstance(x, (int, float, pypdf.generic.NumberObject, pypdf.generic.FloatObject))]
        to = lambda x, y: ((m[0] * x + m[2] * y + m[4]) * MM, (m[1] * x + m[3] * y + m[5]) * MM)
        if op == "q": stack.append((m, gray, dash))
        elif op == "Q": m, gray, dash = stack.pop()
        elif op == "cm": a = v; m = (a[0] * m[0] + a[1] * m[2], a[0] * m[1] + a[1] * m[3], a[2] * m[0] + a[3] * m[2], a[2] * m[1] + a[3] * m[3], a[4] * m[0] + a[5] * m[2] + m[4], a[4] * m[1] + a[5] * m[3] + m[5])
        elif op == "G": gray = "%g" % v[0]
        elif op in ("RG", "K", "SCN", "sc", "SC"): gray = "colour"
        elif op == "d": dash = len(args[0]) > 0
        elif op == "m": path.append([to(*v)])
        elif op == "l": path[-1].append(to(*v))
        elif op == "c": path[-1] += curve(path[-1][-1], to(*v[:2]), to(*v[2:4]), to(*v[4:]))
        elif op == "h": path[-1].append(path[-1][0])
        elif op == "re": x, y, w, h = v; path.append([to(x, y), to(x + w, y), to(x + w, y + h), to(x, y + h), to(x, y)])
        elif op in ("S", "s", "B", "b"): out += [(gray, dash, p) for p in path]; path = []
        elif op in ("f", "F", "f*", "n"): path = []
    return out

def length(p): return sum(math.dist(a, b) for a, b in zip(p, p[1:]))
def printed(file):
    s = [x for g in pypdf.PdfReader(file).pages for x in strokes(g)]
    return sum(length(p) for c, d, p in s if c == "0" and not d), sum(length(p) for c, d, p in s if d), len(pypdf.PdfReader(file).pages)
def drawn(file):
    t, sums = open(file).read(), []
    for name in ("cut", "score"):
        g = re.search(r'<g id="%s".*?</g>' % name, t, re.S); n = 0
        for d in re.findall(r' d="([^"]+)"', g[0]) if g else []:
            pts = []
            for op, rest in re.findall(r"([MLCZ])([^MLCZ]*)", d):
                v = [float(x) for x in re.findall(r"-?[\d.]+", rest)]
                if op == "M": n += length(pts); pts = [tuple(v)]
                elif op == "L": pts += list(zip(v[::2], v[1::2]))
                elif op == "C":
                    for i in range(0, len(v), 6): pts += curve(pts[-1], v[i:i + 2], v[i + 2:i + 4], v[i + 4:i + 6])
                else: pts.append(pts[0])
            n += length(pts)
        sums.append(n)
    return sums

def look(svg):
    base, name = svg[:-4], os.path.basename(svg)[:-4]
    cut, fold = drawn(svg); c1, f1, n1 = printed(base + "-a1.pdf"); c4, f4, n4 = printed(base + "-a4.pdf"); bad = []
    if abs(c1 - cut) > max(0.2, cut * 2e-4): bad.append("A1: cuts %.1f mm, in the file %.1f" % (c1, cut))
    if abs(f1 - fold) > max(0.2, fold * 2e-4): bad.append("A1: folds %.1f mm, in the file %.1f" % (f1, fold))
    if c4 < cut - max(0.2, cut * 2e-4): bad.append("A4: cuts %.1f mm, in the file %.1f" % (c4, cut))
    if f4 < fold - max(0.2, fold * 2e-4): bad.append("A4: folds %.1f mm, in the file %.1f" % (f4, fold))
    return name, bad, n1, n4
if __name__ == "__main__":
    with Pool() as p: r = p.map(look, sorted(glob.glob(sys.argv[1] + "/*.svg")))
    for name, bad, n1, n4 in r:
        if bad: print(name, n1, n4, bad)
    print("%d boxes, %d with something wrong" % (len(r), sum(1 for x in r if x[1])))
    sys.exit(any(x[1] for x in r))
