#!/usr/bin/env python3
"""Makes every box from its SVG file, the way somebody with a knife would, and compares it with the picture in the app.

    foldtool proof <folder>; pip install shapely; python3 tools/proof.py <folder> [style ...]

Only the lines in the file count: the sheet falls apart along the cuts and turns around the score lines. What the app
says is used for two things: how far each crease is folded, and where the parts should be in the end.
"""
import glob, json, math, os, re, sys
from collections import defaultdict
from multiprocessing import Pool
from xml.etree import ElementTree
import shapely
from shapely import STRtree
from shapely.geometry import LineString, Point, Polygon, box
from shapely.ops import polygonize_full, unary_union

NS = '{http://www.w3.org/2000/svg}'


def read_svg(path):
    r = ElementTree.parse(path).getroot()
    x, y, w, h = map(float, r.get('viewBox').split())
    assert (x, y) == (0, 0) and r.get('width') == f"{r.get('viewBox').split()[2]}mm" and r.get('height') == f"{r.get('viewBox').split()[3]}mm", 'one unit is not one millimetre'
    out = {}
    for g in r.findall(NS + 'g'):
        lines = []
        for p in g.findall(NS + 'path'):
            d = p.get('d')
            q = [tuple(map(float, s.split())) for s in re.split('[ML]', d.rstrip('Z')) if s]
            lines.append(q + [q[0]] if d.endswith('Z') else q)
        out[g.get('id')] = lines
    return out['cut'], out['score'], (w, h)


def read_dxf(path, high):
    t = open(path).read().split('\n')
    pairs = list(zip(t[0::2], t[1::2]))
    out, now, x, closed, layer = {'CUT': [], 'SCORE': []}, None, 0, False, ''
    for c, v in pairs:
        c = c.strip()
        if c == '0':
            if v == 'POLYLINE': now, closed, head = [], False, True
            elif v == 'VERTEX': head = False
            elif v == 'SEQEND':
                out[layer].append(now + [now[0]] if closed else now); now = None
        elif now is not None:
            if c == '8': layer = v
            elif c == '70' and head: closed = v == '1'
            elif c == '10' and not head: x = float(v)
            elif c == '20' and not head: now.append((x, high - float(v)))
    return out['CUT'], out['SCORE']


def length(lines): return sum(math.dist(a, b) for l in lines for a, b in zip(l, l[1:]))


def longer(l, edge, by=0.05):
    """A crease ends at the cut to a few hundredths of a millimetre; for taking the sheet apart it goes right up to it and a little over."""
    p = list(l.coords)
    def on(a, b):
        e = edge.interpolate(edge.project(Point(a)))
        if e.distance(Point(a)) < 0.08: a = e.coords[0]
        k = by / math.dist(a, b); return [a, (a[0] + (a[0] - b[0]) * k, a[1] + (a[1] - b[1]) * k)]
    return on(p[0], p[1])[::-1] + p[1:-1] + on(p[-1], p[-2])


# ---- turning in space
def mul(A, B): return [[sum(A[i][k] * B[k][j] for k in range(4)) for j in range(4)] for i in range(4)]
def use(A, p): return tuple(A[i][0] * p[0] + A[i][1] * p[1] + A[i][2] * p[2] + A[i][3] for i in range(3))
def turn(a, b, deg):
    """Around the line from a to b, by the right hand."""
    l = math.dist(a, b); u = ((b[0] - a[0]) / l, (b[1] - a[1]) / l, 0); c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg))
    R = [[c + u[i] * u[j] * (1 - c) if i == j else u[i] * u[j] * (1 - c) for j in range(3)] for i in range(3)]
    R[0][2] += u[1] * s; R[1][2] -= u[0] * s; R[2][0] -= u[1] * s; R[2][1] += u[0] * s
    o = (a[0], a[1], 0)
    return [R[i] + [o[i] - sum(R[i][j] * o[j] for j in range(3))] for i in range(3)] + [[0, 0, 0, 1]]
def frame(p, q, r):
    """Where the plane through three points sits."""
    x = [q[i] - p[i] for i in range(3)]; l = math.hypot(*x); x = [v / l for v in x]
    y = [r[i] - p[i] for i in range(3)]; k = sum(a * b for a, b in zip(x, y)); y = [b - k * a for a, b in zip(x, y)]; l = math.hypot(*y); y = [v / l for v in y]
    z = [x[1] * y[2] - x[2] * y[1], x[2] * y[0] - x[0] * y[2], x[0] * y[1] - x[1] * y[0]]
    return [[x[i], y[i], z[i], p[i]] for i in range(3)] + [[0, 0, 0, 1]]
def back(M):
    R = [[M[j][i] for j in range(3)] for i in range(3)]
    return [R[i] + [-sum(R[i][j] * M[j][3] for j in range(3))] for i in range(3)] + [[0, 0, 0, 1]]


def check(name):
    bad, info = [], {}
    j = json.load(open(name + '.json'))
    who = f"{os.path.basename(name)} ({j['spec']})"
    cuts, scores, (W, H) = read_svg(name + '.svg')
    dc, ds = read_dxf(name + '.dxf', H)
    for a, b, k in ((cuts, dc, 'cut'), (scores, ds, 'score')):
        if len(a) != len(b) or any(len(p) != len(q) or any(math.dist(v, w) > 0.002 for v, w in zip(p, q)) for p, q in zip(a, b)): bad.append(f'the DXF has other {k} lines')
    sheet = box(-0.01, -0.01, W + 0.01, H + 0.01)
    C = [LineString(c) for c in cuts]; S = [LineString(c) for c in scores]
    if not all(sheet.contains(l) for l in C + S): bad.append('a line leaves the sheet')
    for c in cuts:
        if any(math.dist(a, b) < 0.0015 for a, b in zip(c, c[1:])): bad.append('a cut without length')
    # once round every line: nothing is cut twice, nothing crosses
    one = unary_union(C)
    if abs(one.length - length(cuts)) > 0.05: bad.append(f'{length(cuts) - one.length:.2f} mm are cut twice')
    # small gaps, where rounding moved an end, are closed
    faces, dangles, bridges, wrong = polygonize_full(shapely.unary_union(C, grid_size=0.001))
    loose = sum(g.length for g in dangles.geoms) + sum(g.length for g in bridges.geoms) + sum(g.length for g in wrong.geoms)
    if loose > 0.05: bad.append(f'{loose:.2f} mm of cut do not close, near {[tuple(round(v, 1) for v in g.coords[0]) for g in list(dangles.geoms)[:2]]}')
    faces = list(faces.geoms)
    # what falls out of a loop inside another one is waste
    parts = []
    rings = [Polygon(f.exterior) for f in faces]
    for i, f in enumerate(faces):
        deep = sum(1 for k, r in enumerate(rings) if k != i and r.area > rings[i].area and r.contains(f.representative_point()))
        if deep % 2 == 0: parts.append(f)
    if len(parts) != len(j['pieces']): bad.append(f"{len(parts)} parts instead of {len(j['pieces'])}"); return who, bad, info
    # which part is which: the inside of the template is what one sees, so y is turned over
    for piece in j['pieces']:
        whole = unary_union([Polygon([(x, -y) for x, y in p['poly']], [[(x, -y) for x, y in h] for h in p['holes']]).buffer(0.011, join_style='mitre') for p in piece['panels']]).buffer(-0.011, join_style='mitre')
        b = whole.bounds; best = None
        for f in parts:
            c = f.bounds
            if abs((c[2] - c[0]) - (b[2] - b[0])) < 0.1 and abs((c[3] - c[1]) - (b[3] - b[1])) < 0.1 and abs(f.area - whole.area) < 0.5 + whole.area * 1e-3: best = f; break
        if best is None: bad.append(f"{piece['name']}: no part of that shape in the file"); continue
        parts.remove(best)
        dx, dy = best.bounds[0] - b[0], best.bounds[1] - b[1]
        def at(p): return (p[0] + dx, dy - p[1])
        nm = piece['name']
        # the knife: no neck so narrow that it tears, no splinter
        thin = best.buffer(-0.9)
        if thin.geom_type != 'Polygon':
            small = min(thin.geoms, key=lambda g: g.area) if not thin.is_empty else best
            bad.append(f'{nm}: holds together by less than 1.8 mm near {tuple(round(v) for v in small.centroid.coords[0])}')
        # the creases
        lines = [l for l in S if best.buffer(0.05).contains(l)]
        for l in lines: S.remove(l)
        edge = best.boundary
        for l in lines:
            on = l.intersection(edge.buffer(0.03)).length
            if on > 0.3 + 0.08 * len(l.coords): bad.append(f'{nm}: {on:.1f} mm of a crease lie on a cut')
            for e in (l.coords[0], l.coords[-1]):
                if edge.distance(Point(e)) > 0.08 and min((k.distance(Point(e)) for k in lines if k is not l), default=9) > 0.08: bad.append(f'{nm}: a crease ends in the middle of the card at {tuple(round(v, 1) for v in e)}')
        cut = polygonize_full(shapely.unary_union([edge] + [LineString(longer(l, edge)) for l in lines], grid_size=0.001))[0]
        plates = [f for f in cut.geoms if f.area > 0.5 and best.contains(f.representative_point())]
        # panels that bend into each other are one plate
        P = piece['panels']; group = list(range(len(P)))
        def root(i):
            while group[i] != i: i = group[i]
            return i
        for i, p in enumerate(P):
            if p['soft']: group[i] = root(p['parent'])
        # the strips of a bent flap hang together without a crease
        for x, y in piece['joins']:
            m = ((x[0] + y[0]) / 2, (x[1] + y[1]) / 2)
            both = [i for i, p in enumerate(P) if Polygon(p['poly']).exterior.distance(Point(m)) < 0.02]
            for k in both[1:]: group[root(k)] = root(both[0])
        flat = [Polygon([at(v) for v in p['poly']]) for p in P]; mid = [f.representative_point() for f in flat]
        tree = STRtree(plates); home = []
        for i, m in enumerate(mid):
            hit = [k for k in tree.query(m) if plates[k].contains(m)]
            home.append(hit[0] if hit else None)
        if None in home:
            # its middle can be a hole
            for i, k in enumerate(home):
                if k is None: home[i] = max(range(len(plates)), key=lambda n: plates[n].intersection(flat[i]).area)
        creased = bool(piece['creases'])
        by = defaultdict(set)
        for i, k in enumerate(home): by[k].add(root(i))
        for k, g in by.items():
            if len(g) > 1: bad.append(f"{nm}: panels {sorted(g)} are not divided by a crease")
        for g in {root(i) for i in range(len(P))}:
            ks = {home[i] for i in range(len(P)) if root(i) == g}
            if len(ks) > 1 and not creased: bad.append(f'{nm}: panel {g} is divided by a crease')
        if not creased and len(plates) != len({root(i) for i in range(len(P))}): bad.append(f'{nm}: {len(plates)} plates for {len({root(i) for i in range(len(P))})} panels')
        # every plate the size it is drawn
        for g in {root(i) for i in range(len(P))}:
            want = sum(flat[i].area - sum(Polygon(h).area for h in P[i]['holes']) for i in range(len(P)) if root(i) == g); have = sum(plates[k].area for k in {home[i] for i in range(len(P)) if root(i) == g})
            if abs(want - have) > 0.6 + 0.002 * want and not creased: bad.append(f'{nm}: panel {g} is {have:.0f} mm² instead of {want:.0f}')
        # fold it, from the lines of the file
        M = [None] * len(P); worst = 0
        a = P[0]; q = [at(v) for v in a['poly']]
        far = max(range(1, len(q)), key=lambda i: math.dist(q[0], q[i])); third = max(range(len(q)), key=lambda i: abs((q[far][0] - q[0][0]) * (q[i][1] - q[0][1]) - (q[far][1] - q[0][1]) * (q[i][0] - q[0][0])))
        up = lambda v: (v[0], -v[1], 0) # seen from inside again
        M[0] = mul(frame(*[a['end'][i] for i in (0, far, third)]), back(frame(*[up(q[i]) for i in (0, far, third)])))
        for i, p in enumerate(P):
            if i == 0: continue
            h0, h1 = at(p['hinge'][0]), at(p['hinge'][1])
            if not p['soft']:
                hinge = LineString([h0, h1]); near = [l for l in lines if l.distance(hinge) < 0.05 and l.buffer(0.06).intersection(hinge).length > hinge.length - 0.4]
                if not near: bad.append(f'{nm}: nothing to fold panel {i} along'); near = [hinge]
                # the crease as it is in the file, cut to the length of the flap
                l = near[0]; h0, h1 = [l.interpolate(l.project(Point(v))).coords[0] for v in (h0, h1)]
                if l.length < 2.2: bad.append(f'{nm}: the crease of panel {i} is only {l.length:.1f} mm long')
            a3, b3 = up(h0), up(h1); c = up(flat[i].centroid.coords[0])
            side = 1 if (b3[0] - a3[0]) * (c[1] - a3[1]) - (b3[1] - a3[1]) * (c[0] - a3[0]) >= 0 else -1
            M[i] = mul(M[p['parent']], turn(a3, b3, p['angle'] * side))
            for v, e in zip(p['poly'], p['end']): worst = max(worst, math.dist(use(M[i], up(at(v))), e))
        info['off'] = max(info.get('off', 0), worst)
        if worst > 0.12: bad.append(f'{nm}: folded from the file it is {worst:.2f} mm off')
        for x, y in piece['joins']:
            k = LineString([at(x), at(y)])
            if edge.intersection(k.buffer(0.02)).length > 0.3 and k.length > 0.5: bad.append(f'{nm}: a cut between two strips that belong together')
    if S: bad.append(f'{len(S)} creases beside the parts')
    return who, bad, info


if __name__ == '__main__':
    d, want = sys.argv[1], sys.argv[2:]
    names = sorted(n[:-5] for n in glob.glob(d + '/*.json'))
    if want: names = [n for n in names if os.path.basename(n).rsplit('-', 1)[0] in want]
    with Pool() as p: out = p.map(check, names, chunksize=8)
    kinds = defaultdict(list)
    for who, bad, _ in out:
        for b in bad: kinds[(who.split('-')[0], re.sub(r'[\d.]+', '#', b))].append((who, b))
    for (s, k), v in sorted(kinds.items(), key=lambda x: x[0]): print(f'{len(v):4} {v[0][0]}: {v[0][1]}')
    print(f"{len(out)} files, {sum(1 for o in out if o[1])} with something wrong; folded from the file at most {max((o[2].get('off', 0) for o in out), default=0):.3f} mm off")
    sys.exit(any(o[1] for o in out))
