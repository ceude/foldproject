import Foundation
import FoldCore

/// How close things in a picture come to each other. Boxes are objects: none may go through another.
public enum Touch {
    /// The shortest way between any two of them, in millimetres; -1 when they cut each other. Pairs further apart than `most` count as that far.
    public static func pairs(_ all: [(name: String, prop: Prop)], within most: Double = 60) -> [(pair: String, gap: Double)] {
        let bodies = all.map { body($0.prop, $0.name) }
        var out: [(pair: String, gap: Double)] = []
        for i in bodies.indices { for j in bodies.indices where j > i { out.append((bodies[i].name + " / " + bodies[j].name, gap(bodies[i], bodies[j], most))) } }
        return out
    }
    public static func pairs(_ group: [Stand]) -> [(pair: String, gap: Double)] {
        pairs(group.map { ($0.spec.style.rawValue, Prop(Rig(Drafter.build($0.spec)), $0.art, $0.spec.stock, fold: $0.fold, at: V3($0.x, $0.y, $0.z), turn: $0.turn, print: nil)) })
    }
    /// The same for one moment of the opening, and the lowest point of all.
    public static func opening(_ t: Double) -> (pairs: [(pair: String, gap: Double)], floor: Double) {
        let s = Opening.scene(t)
        return (pairs(s), s.map { body($0.prop, "").all.0.z }.min() ?? 0)
    }

    fileprivate typealias Tri = (V3, V3, V3)
    private static func ears(_ q: [V2]) -> [(Int, Int, Int)] {
        var idx = Array(q.indices), out: [(Int, Int, Int)] = [], area = 0.0
        for i in q.indices { area += q[i].cross(q[(i + 1) % q.count]) }
        let sign = area < 0 ? -1.0 : 1.0
        var guardN = 0
        while idx.count > 3, guardN < 4000 {
            guardN += 1
            var cut = false
            for k in idx.indices {
                let a = idx[(k + idx.count - 1) % idx.count], b = idx[k], c = idx[(k + 1) % idx.count]
                if (q[b] - q[a]).cross(q[c] - q[b]) * sign <= 1e-9 { continue }
                if idx.contains(where: { m in m != a && m != b && m != c && (q[b] - q[a]).cross(q[m] - q[a]) * sign > 0 && (q[c] - q[b]).cross(q[m] - q[b]) * sign > 0 && (q[a] - q[c]).cross(q[m] - q[c]) * sign > 0 }) { continue }
                out.append((a, b, c)); idx.remove(at: k); cut = true; break
            }
            if !cut { idx.remove(at: 0) }
        }
        if idx.count == 3 { out.append((idx[0], idx[1], idx[2])) }
        return out
    }
    private static func toTri(_ p: V3, _ t: Tri) -> Double { // Ericson, closest point on a triangle
        let ab = t.1 - t.0, ac = t.2 - t.0, ap = p - t.0, d1 = ab.dot(ap), d2 = ac.dot(ap)
        if d1 <= 0 && d2 <= 0 { return ap.length }
        let bp = p - t.1, d3 = ab.dot(bp), d4 = ac.dot(bp); if d3 >= 0 && d4 <= d3 { return bp.length }
        let vc = d1 * d4 - d3 * d2; if vc <= 0 && d1 >= 0 && d3 <= 0 { return (ap - ab * (d1 / (d1 - d3))).length }
        let cp = p - t.2, d5 = ab.dot(cp), d6 = ac.dot(cp); if d6 >= 0 && d5 <= d6 { return cp.length }
        let vb = d5 * d2 - d1 * d6; if vb <= 0 && d2 >= 0 && d6 <= 0 { return (ap - ac * (d2 / (d2 - d6))).length }
        let va = d3 * d6 - d5 * d4; if va <= 0 && d4 - d3 >= 0 && d5 - d6 >= 0 { return (bp - (t.2 - t.1) * ((d4 - d3) / ((d4 - d3) + (d5 - d6)))).length }
        let k = 1 / max(1e-12, va + vb + vc); return (ap - ab * (vb * k) - ac * (vc * k)).length
    }
    private static func seg(_ p1: V3, _ q1: V3, _ p2: V3, _ q2: V3) -> Double {
        let d1 = q1 - p1, d2 = q2 - p2, r = p1 - p2, a = d1.dot(d1), e = d2.dot(d2), f = d2.dot(r)
        if a < 1e-12 || e < 1e-12 { return .infinity }
        let c = d1.dot(r), b = d1.dot(d2), den = a * e - b * b
        var s = den > 1e-9 ? min(1, max(0, (b * f - c * e) / den)) : 0, t = (b * s + f) / e
        if t < 0 { t = 0; s = min(1, max(0, -c / a)) } else if t > 1 { t = 1; s = min(1, max(0, (b - c) / a)) }
        return (p1 + d1 * s - p2 - d2 * t).length
    }
    private static func pierces(_ a: V3, _ b: V3, _ t: Tri) -> Bool {
        let n = (t.1 - t.0).cross(t.2 - t.0), x = n.dot(a - t.0), y = n.dot(b - t.0)
        if x * y >= 0 { return false }
        let p = a + (b - a) * (x / (x - y))
        return n.dot((t.1 - t.0).cross(p - t.0)) >= 0 && n.dot((t.2 - t.1).cross(p - t.1)) >= 0 && n.dot((t.0 - t.2).cross(p - t.2)) >= 0
    }
    struct Body { var name: String; fileprivate var tris: [Tri], lo: [V3], hi: [V3]; var all: (V3, V3) }
    private static func low3(_ a: V3, _ b: V3) -> V3 { V3(min(a.x, b.x), min(a.y, b.y), min(a.z, b.z)) }
    private static func high3(_ a: V3, _ b: V3) -> V3 { V3(max(a.x, b.x), max(a.y, b.y), max(a.z, b.z)) }
    static func body(_ p: Prop, _ name: String) -> Body {
        let c = cos(rad(p.turn)), s = sin(rad(p.turn)), hand = p.stock == .board ? 0.3 : 0.55
        var out: [Tri] = []
        let space = p.rig.panels(at: p.fold, hand: hand)
        for i in space.indices where p.only == nil || p.only == i { for j in space[i].indices {
            let q = space[i][j].map { V3($0.x * c - $0.y * s, $0.x * s + $0.y * c, $0.z) + p.at }
            for e in ears(p.rig.pieces[i].panels[j].poly) { out.append((q[e.0], q[e.1], q[e.2])) }
        } }
        let lo = out.map { low3($0.0, low3($0.1, $0.2)) }, hi = out.map { high3($0.0, high3($0.1, $0.2)) }
        return Body(name: name, tris: out, lo: lo, hi: hi, all: (lo.reduce(lo[0], low3), hi.reduce(hi[0], high3)))
    }
    private static func apart(_ al: V3, _ ah: V3, _ bl: V3, _ bh: V3) -> Double { let d = high3(V3(0, 0, 0), high3(al - bh, bl - ah)); return d.length }
    static func gap(_ a: Body, _ b: Body, _ most: Double) -> Double {
        var best = most
        if apart(a.all.0, a.all.1, b.all.0, b.all.1) >= best { return best }
        for i in a.tris.indices { if apart(a.lo[i], a.hi[i], b.all.0, b.all.1) >= best { continue }
            for j in b.tris.indices where apart(a.lo[i], a.hi[i], b.lo[j], b.hi[j]) < best {
                let s = a.tris[i], t = b.tris[j], es = [(s.0, s.1), (s.1, s.2), (s.2, s.0)], et = [(t.0, t.1), (t.1, t.2), (t.2, t.0)]
                if es.contains(where: { pierces($0.0, $0.1, t) }) || et.contains(where: { pierces($0.0, $0.1, s) }) { return -1 }
                for p in [s.0, s.1, s.2] { best = min(best, toTri(p, t)) }
                for p in [t.0, t.1, t.2] { best = min(best, toTri(p, s)) }
                for x in es { for y in et { best = min(best, seg(x.0, x.1, y.0, y.1)) } }
            } }
        return best
    }
}
