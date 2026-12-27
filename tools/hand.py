"""Writes tools/film/Hand.swift: the letters of a pen (Nanum Pen Script, SIL Open Font License) as outlines, for notes and captions in the films.
  tools/hand.py <NanumPenScript-Regular.ttf> <text with every letter that is needed>"""
import os, sys
from fontTools.ttLib import TTFont
from fontTools.pens.basePen import BasePen

f = TTFont(sys.argv[1]); gs, cmap, U = f.getGlyphSet(), f.getBestCmap(), f["head"].unitsPerEm
class Flat(BasePen):
    def __init__(s, g): super().__init__(g); s.all = []
    def _moveTo(s, p): s.all.append([p])
    def _lineTo(s, p): s.all[-1].append(p)
    def _curveToOne(s, a, b, c):
        p = s.all[-1][-1]
        for i in range(1, 7): t = i / 6; u = 1 - t; s.all[-1].append(tuple(u**3 * p[k] + 3 * u * u * t * a[k] + 3 * u * t * t * b[k] + t**3 * c[k] for k in (0, 1)))
    def _qCurveToOne(s, a, b):
        p = s.all[-1][-1]
        for i in range(1, 5): t = i / 4; u = 1 - t; s.all[-1].append(tuple(u * u * p[k] + 2 * u * t * a[k] + t * t * b[k] for k in (0, 1)))
rows = []
for c in sorted(set(sys.argv[2])):
    pen = Flat(gs); gs[cmap[ord(c)]].draw(pen); w = gs[cmap[ord(c)]].width
    q = "|".join(" ".join(f"{round(x * 1000 / U)},{round(y * 1000 / U)}" for x, y in l) for l in pen.all if len(l) > 2)
    rows.append(f"{ord(c)};{round(w * 1000 / U)};{q}")
root = os.path.join(os.path.dirname(os.path.abspath(__file__)), "film", "Hand.swift")
open(root, "w").write('''import Foundation
import FoldCore

/// Words written with a pen. The letters are Nanum Pen Script (SIL Open Font License); made by tools/hand.py.
enum Hand {
    /// Outlines of a line, its middle at `at`, its x-height resting there. `size` is the size of the font, smaller where the line would be longer than `within`.
    static func write(_ s: String, _ size: Double, _ at: V2, tilt: Double = 0, within: Double = .infinity) -> [[V2]] {
        let all = s.unicodeScalars.map { letters[Int($0.value)]! }, one = all.reduce(0) { $0 + $1.w }, k = min(size / 1000, within / one), wide = one * k, c = cos(rad(tilt)), n = sin(rad(tilt))
        var x = -wide / 2, out: [[V2]] = []
        for l in all { out += l.p.map { $0.map { let q = V2(x + $0.x * k, $0.y * k); return at + V2(q.x * c - q.y * n, q.x * n + q.y * c) } }; x += l.w * k }
        return out
    }
    private static let letters: [Int: (w: Double, p: [[V2]])] = {
        var all: [Int: (w: Double, p: [[V2]])] = [:]
        for row in data.split(separator: "\\n") {
            let f = row.split(separator: ";", omittingEmptySubsequences: false)
            let loops = f[2].split(separator: "|").map { $0.split(separator: " ").map { v -> V2 in let q = v.split(separator: ","); return V2(Double(q[0])!, Double(q[1])!) } }
            // one outline with its holes: out to each and back again, so that filling leaves them open
            var one: [V2] = []; for l in loops { one += l + [l[0]] }; for l in loops.reversed() { one.append(l[0]) }
            all[Int(f[0])!] = (Double(f[1])!, one.isEmpty ? [] : [one])
        }
        return all
    }()
    private static let data = """
''' + "\n".join("    " + r for r in rows) + '\n    """\n}\n')
print(len(rows), "letters,", os.path.getsize(root) // 1024, "KB")
