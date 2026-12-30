# Does with the printed pages what a person does who has nothing else: checks the 50 mm with a ruler, lays the pages of a large piece on each other by their
# crosses, cuts along the black lines. What is left on the table has to be the pieces of the cutting file, which tools/proof.py folds into the box.
#   foldtool prints <folder> && python3 tools/hands.py <folder> [name…]
import glob, math, os, re, sys
from multiprocessing import Pool
import pypdf, shapely
import xml.etree.ElementTree as ET
from shapely import LineString, MultiLineString, Polygon, box
from shapely.ops import unary_union
from shapely.affinity import affine_transform
MM, NS = 25.4 / 72, '{http://www.w3.org/2000/svg}'

def read(page):
    """The lines of a page by their kind, in millimetres, and its texts."""
    out = {'cut': [], 'fold': [], 'cross': [], 'guide': [], 'text': []}; stack, m, gray, dash, path = [], (1, 0, 0, 1, 0, 0), 0, False, []; at = None
    high = float(page.mediabox.height)
    to = lambda x, y: ((m[0] * x + m[2] * y + m[4]) * MM, (high - (m[1] * x + m[3] * y + m[5])) * MM)
    for args, op in pypdf.generic.ContentStream(page.get_contents(), page.pdf).operations:
        op = op.decode(); v = [float(x) for x in args if isinstance(x, (int, float))]
        if op == 'q': stack.append((m, gray, dash))
        elif op == 'Q': m, gray, dash = stack.pop()
        elif op == 'cm': a = v; m = (a[0] * m[0] + a[1] * m[2], a[0] * m[1] + a[1] * m[3], a[2] * m[0] + a[3] * m[2], a[2] * m[1] + a[3] * m[3], a[4] * m[0] + a[5] * m[2] + m[4], a[4] * m[1] + a[5] * m[3] + m[5])
        elif op == 'G': gray = v[0]
        elif op == 'd': dash = len(args[0]) > 0
        elif op == 'm': path.append([to(*v)])
        elif op == 'l': path[-1].append(to(*v))
        elif op == 'h': path[-1].append(path[-1][0])
        elif op == 'c': raise ValueError('a curve')
        elif op == 'S': out['fold' if dash else {0: 'cut', .4: 'cross', .6: 'guide'}.get(gray, 'guide')] += path; path = []
        elif op in ('f', 'n', 'f*'): path = []
        elif op == 'Td': at = to(*v)
        elif op == 'Tj': out['text'].append((str(args[0]), at))
    return out

def table(file):
    """The paper on the table: (cuts, folds) for every single page and for every large piece whose pages are taped together. And what went wrong."""
    bad, big, out = [], {}, []
    for n, g in enumerate(pypdf.PdfReader(file).pages):
        r = read(g); flat = [math.dist(l[1], l[2]) for l in r['guide'] if len(l) == 4 and abs(l[1][1] - l[2][1]) < 1e-6]
        if not any(abs(x - 50) < .02 for x in flat) or not any(abs(x - 50.8) < .02 for x in flat): bad.append(f'page {n + 1}: the ruler is wrong {flat}')
        name = next(t for t, _ in r['text'] if t.startswith('Foldsmith')).split()[1]; k = re.fullmatch(r'(\d*)([A-Z])(\d+)', name)
        c = r['cross']; spots = sorted(((a[0][0] + a[1][0]) / 2, (b[0][1] + b[1][1]) / 2) for a, b in zip(c[::2], c[1::2]))
        w, h = float(g.mediabox.width) * MM, float(g.mediabox.height) * MM
        if any(not (0 <= x <= w and 0 <= y <= h) for l in r['cut'] + r['fold'] for x, y in l): bad.append(f'page {name}: a line leaves the paper')
        if k: big.setdefault(k[1], {})[(ord(k[2]) - 65, int(k[3]))] = (r, spots, w, h)
        else: out.append((r['cut'], r['fold']))
    for piece, pages in big.items():
        start = min(pages); at = {start: (0, 0)}; todo = [start]
        while todo:
            p = todo.pop(); r, s, w, h = pages[p]
            for q, near, far in (((p[0], p[1] + 1), lambda x, y: x > w - 25, lambda x, y: x < 25), ((p[0] + 1, p[1]), lambda x, y: y > h - 34, lambda x, y: y < 25), ((p[0], p[1] - 1), lambda x, y: x < 25, lambda x, y: x > w - 25), ((p[0] - 1, p[1]), lambda x, y: y < 25, lambda x, y: y > h - 34)):
                if q not in pages: continue
                side = q[0] == p[0]
                # the two crosses along this edge; the ones of the other edges stand elsewhere
                mine = sorted((v for v in s if near(*v)), key=lambda v: v[side]); yours = sorted((v for v in pages[q][1] if far(*v)), key=lambda v: v[side])
                if len(mine) != 2 or len(yours) != 2: bad.append(f'{piece}{p}-{q}: {len(mine)} and {len(yours)} crosses'); continue
                d = [(a[0] - b[0], a[1] - b[1]) for a, b in zip(mine, yours)]
                if math.dist(*d) > .02: bad.append(f'{piece}{p}-{q}: the crosses do not lie on each other'); continue
                to = (at[p][0] + d[0][0], at[p][1] + d[0][1])
                if q in at:
                    if math.dist(at[q], to) > .05: bad.append(f'{piece}{q}: lies in two places')
                else: at[q] = to; todo.append(q)
        if len(at) != len(pages): bad.append(f'piece {piece}: {len(pages) - len(at)} pages have no neighbour to lie on')
        move = lambda k: [[(x + at[p][0], y + at[p][1]) for x, y in l] for p in at for l in pages[p][0][k]]
        out.append((move('cut'), move('fold')))
        # a page without a line: nothing is missed without it, or it is the middle of a large wall and there is a hole in the paper without it
        paper = lambda p: box(at[p][0] + 8, at[p][1] + 8, at[p][0] + pages[p][2] - 8, at[p][1] + pages[p][3] - 17)
        card = inside(move('cut'))
        for p in at:
            if not pages[p][0]['cut'] and not pages[p][0]['fold'] and card.intersection(paper(p)).area < 1: bad.append(f'piece {piece}: page {chr(65 + p[0])}{p[1]} is blank')
        if card.area < 100: bad.append(f'piece {piece}: its outline is not closed')
        hole = card.difference(unary_union([paper(p).buffer(.05) for p in at])).area
        if hole > 1: bad.append(f'piece {piece}: {hole / 100:.0f} cm2 of the card are on no page')
    return out, bad

def inside(cuts):
    """The card itself, without its windows, from the lines it is cut out with. The pages lie on each other to a few thousandths of a millimetre, so every line is taken a little wide."""
    ink = unary_union([LineString(l).buffer(.3) for l in cuts]); ink = list(ink.geoms) if ink.geom_type == 'MultiPolygon' else [ink]
    full = [Polygon(p.exterior) for p in ink]; out = [p for p, f in zip(ink, full) if not any(g.contains(f) for g in full if g is not f)]
    card = unary_union([Polygon(r) for p in out for r in p.interiors])
    return card.difference(unary_union([f for p, f in zip(ink, full) if p not in out]))

def heaps(cuts, folds):
    """Cuts the paper: what is held together by its outline is a piece. Everything as (outline, cuts, folds)."""
    c = [LineString(l) for l in cuts]; f = [LineString(l) for l in folds]
    whole = unary_union([x.buffer(.6) for x in c]); whole = list(whole.geoms) if whole.geom_type == 'MultiPolygon' else [whole]
    whole = [Polygon(p.exterior) for p in whole]; whole = [p for i, p in enumerate(whole) if not any(q.contains(p) for j, q in enumerate(whole) if j != i)]
    return [(p, MultiLineString([l for l in c if p.contains(l.interpolate(.5, normalized=True))]), MultiLineString([l for l in f if p.contains(l.interpolate(.5, normalized=True))])) for p in whole]

def far(a, b):
    """How far a line of one lies from the lines of the other at most."""
    if a.is_empty or b.is_empty: return 0 if a.is_empty and b.is_empty else 99
    def one(a, b): shapely.prepare(b); return float(shapely.distance(shapely.points(shapely.get_coordinates(shapely.segmentize(a, 3))), b).max())
    return max(one(a, b), one(b, a))

def look(svg):
    base = svg[:-4]; bad = []; sheets = {}
    g = {x.get('id'): [[tuple(map(float, s.split())) for s in re.split('[ML]', p.get('d').rstrip('Z')) if s] + ([] if not p.get('d').endswith('Z') else [None]) for p in x.findall(NS + 'path')] for x in ET.parse(svg).getroot().iter(NS + 'g')}
    g = {k: [l[:-1] + [l[0]] if l[-1] is None else l for l in v] for k, v in g.items()}
    want = heaps(g['cut'], g['score'])
    for way in ('inside', 'outside'):
        paper, wrong = table(f'{base}-{way}.pdf'); bad += [f'{way}: {x}' for x in wrong]; have = [h for c, f in paper for h in heaps(c, f)]
        sheets[way] = len(pypdf.PdfReader(f'{base}-{way}.pdf').pages)
        if len(have) != len(want): bad.append(f'{way}: {len(have)} pieces on the table, {len(want)} in the file'); continue
        left = list(range(len(want))); worst = 0
        for p, c, f in have:
            best = (99, None)
            for k in left:
                q, qc, qf = want[k]
                if abs(p.area - q.area) > .5 + q.area * 1e-3 or abs(c.length - qc.length) > 30 + qc.length and len(paper) == len(have): continue
                for a, b, d, e in ((1, 0, 0, 1), (0, -1, 1, 0), (-1, 0, 0, -1), (0, 1, -1, 0)):
                    # the file shows the inside as well; printed for the outside a piece is seen from the other side
                    m = 1 if way == 'inside' else -1; t = (a * m, b, d * m, e, 0, 0); z = affine_transform(q, t); dx, dy = p.bounds[0] - z.bounds[0], p.bounds[1] - z.bounds[1]
                    if max(abs(x - y) for x, y in zip(p.bounds, (z.bounds[0] + dx, z.bounds[1] + dy, z.bounds[2] + dx, z.bounds[3] + dy))) > .06: continue
                    t = t[:4] + (dx, dy); x = far(c, affine_transform(qc, t))
                    if x < .08: x = max(x, far(f, affine_transform(qf, t)))
                    if x < best[0]: best = (x, k)
                if best[0] < .06: break
            if best[0] > .08: bad.append(f'{way}: a piece of {p.bounds[2] - p.bounds[0]:.0f} x {p.bounds[3] - p.bounds[1]:.0f} mm is not like the one in the file ({best[0]:.2f} mm)')
            else: left.remove(best[1]); worst = max(worst, best[0])
    return os.path.basename(base), bad, sheets, worst if not bad else 0
if __name__ == '__main__':
    only = set(sys.argv[2:]); files = [f for f in sorted(glob.glob(sys.argv[1] + '/*.svg')) if not only or os.path.basename(f)[:-4].rsplit('-', 1)[0] in only]
    with Pool() as p: r = p.map(look, files, chunksize=2)
    for name, bad, n, _ in r:
        if bad: print(name, n, bad[:3])
    print(f'{len(r)} boxes, {sum(sum(x[2].values()) for x in r)} pages, {sum(1 for x in r if x[1])} with something wrong; the paper is at most {max(x[3] for x in r):.3f} mm off')
    sys.exit(any(x[1] for x in r))
