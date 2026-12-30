import Foundation
import FoldCore

/// Folds a box the way the instructions show it and looks for what card can't do.
public enum Bench {
    public struct Hit {
        public var a: (piece: Int, panel: Int), b: (piece: Int, panel: Int), t: Double, deep: Double, low = 0.0, high = 0.0
        public var pair: String { "\(a.piece).\(a.panel) / \(b.piece).\(b.panel)" }
    }
    /// The size it starts with, in every material, all ready-made sizes, the smallest and the largest of every measure, one by one and all together, and a handful in between.
    public static func sizes(_ i: StyleInfo) -> [BoxSpec] {
        var all: [BoxSpec] = [i.start] + Fits.of(i.id).map { var s = i.start; s.w = $0.w; s.h = $0.h; if $0.d > 0 { s.d = $0.d }; return s }
        for m in Stock.allCases where m != i.start.stock { var s = i.start; s.stock = m; all.append(s) }
        for d in i.dims { for low in [true, false] { var s = i.start; s[d.field] = low ? d.range.lowerBound : d.range.upperBound; all.append(s) } }
        for low in [true, false] { var s = i.start; for d in i.dims { s[d.field] = low ? d.range.lowerBound : d.range.upperBound }; all.append(s) }
        if i.windows || i.notches { for (n, w) in Window.allCases.enumerated() where i.windows || n < 2 { for low in [true, false] {
            var s = i.start; s.window = i.windows ? w : .none; s.notch = i.notches && (n + (low ? 1 : 0)) % 2 == 0
            if low { for d in i.dims { s[d.field] = d.range.lowerBound * 1.6 } }
            all.append(s)
        } } }
        // always the same ones, spread evenly over the ranges
        for k in 1...16 {
            var s = i.start
            for (n, d) in i.dims.enumerated() { let u = (Double(k) * [0.7549, 0.5698, 0.4302, 0.3247, 0.2451][n % 5]).truncatingRemainder(dividingBy: 1); s[d.field] = mix(d.range.lowerBound, d.range.upperBound, u * u).rounded() }
            s.stock = Stock.allCases[k % Stock.allCases.count]
            if i.windows { s.window = Window.allCases[k % Window.allCases.count] }
            if i.notches { s.notch = k % 3 != 0 }
            all.append(s)
        }
        // and without the lid, where there may be none
        if !i.bare.isEmpty { all += all.map { var s = $0; s.lid = 0; return s } }
        return all.map(Limits.fix)
    }
    /// What card gives way without anybody noticing: it is squeezed and bends.
    public static func give(_ s: BoxSpec) -> Double { 1.2 + s.stock.mm * 0.8 }
    private struct Flat {
        var p: [V3], n: V3, u: V3, v: V3, o: V3, q: [V2], holes: [[V2]] = [], lo: V3, hi: V3
        /// `flat` is the panel on the template, to find its holes in space.
        init(_ p: [V3], _ flat: Panel? = nil) {
            self.p = p; o = p[0]
            var n = V3(0, 0, 0)
            for i in p.indices { n = n + (p[i] - o).cross(p[(i + 1) % p.count] - o) }
            self.n = n.unit
            var far = p[1] - o
            for x in p where (x - o).length > far.length { far = x - o }
            u = far.unit; v = self.n.cross(u)
            let (a, b) = (u, v); let c = o
            q = p.map { V2(($0 - c).dot(a), ($0 - c).dot(b)) }
            lo = p.reduce(p[0]) { V3(min($0.x, $1.x), min($0.y, $1.y), min($0.z, $1.z)) }
            hi = p.reduce(p[0]) { V3(max($0.x, $1.x), max($0.y, $1.y), max($0.z, $1.z)) }
            if let f = flat, !f.holes.isEmpty {
                let a = f.poly[0], k = f.poly.indices.max { (f.poly[$0] - a).length < (f.poly[$1] - a).length }!, ex = (f.poly[k] - a).unit, x3 = (p[k] - p[0]).unit, y3 = self.n.cross(x3)
                holes = f.holes.map { $0.map { h in let w = h - a, s = p[0] + x3 * w.dot(ex) + y3 * w.dot(ex.left); return V2((s - self.o).dot(self.u), (s - self.o).dot(self.v)) } }
            }
        }
        /// How far a point of the plane is from the outline, inside only.
        func inside(_ x: V3) -> Double {
            let w = V2((x - o).dot(u), (x - o).dot(v))
            guard Poly.contains(q, w), !holes.contains(where: { Poly.contains($0, w) }) else { return 0 }
            return q.indices.map { i in
                let a = q[i], d = q[(i + 1) % q.count] - a, k = clamp((w - a).dot(d) / max(1e-9, d.dot(d)), 0, 1)
                return (w - (a + d * k)).length
            }.min()!
        }
    }
    /// How far the outline of `a` goes through `b`.
    private static func through(_ a: Flat, _ b: Flat) -> Double {
        let d = a.p.map { ($0 - b.o).dot(b.n) }, up = d.max()!, down = -d.min()!
        guard up > 0.05, down > 0.05 else { return 0 }
        var deep = 0.0
        for i in a.p.indices {
            let j = (i + 1) % a.p.count
            guard d[i] * d[j] < 0 else { continue }
            deep = max(deep, b.inside(a.p[i] + (a.p[j] - a.p[i]) * (d[i] / (d[i] - d[j]))))
        }
        return min(deep, up, down)
    }
    /// The worst moment of every two panels that go through each other by more than `least` millimetres.
    public static func cuts(_ rig: Rig, _ times: [Double], least: Double) -> [Hit] {
        var worst: [String: Hit] = [:]
        for t in times {
            let all = rig.panels(at: t).enumerated().flatMap { i, piece in piece.enumerated().map { (i, $0, Flat($1, rig.pieces[i].panels[$0])) } }
            for x in all.indices { for y in (x + 1)..<max(x + 1, all.count) {
                let a = all[x], b = all[y]
                if a.2.lo.x > b.2.hi.x || b.2.lo.x > a.2.hi.x || a.2.lo.y > b.2.hi.y || b.2.lo.y > a.2.hi.y || a.2.lo.z > b.2.hi.z || b.2.lo.z > a.2.hi.z { continue }
                if a.0 == b.0 { let p = rig.pieces[a.0].panels; if p[a.1].parent == b.1 || p[b.1].parent == a.1 { continue } }
                let deep = max(through(a.2, b.2), through(b.2, a.2))
                guard deep > least else { continue }
                let h = Hit(a: (a.0, a.1), b: (b.0, b.1), t: t, deep: deep)
                if deep > worst[h.pair]?.deep ?? 0 { worst[h.pair] = h }
            } }
        }
        return worst.values.sorted { $0.deep > $1.deep }
    }

    /// Two sheets that lie almost flat on each other the way they are drawn: how deep one of them comes out through the other.
    /// `show` leaves out what lies inside the finished box.
    public static func peeps(_ rig: Rig, _ stock: Stock, at t: Double) -> [Hit] {
        let thick = stock.drawn, space = rig.panels(at: t, hand: stock.hand)
        struct Slab { var i: Int, j: Int, f: Flat, z: Double }
        var all: [Slab] = []
        for (i, piece) in space.enumerated() { for (j, p) in piece.enumerated() {
            all.append(Slab(i: i, j: j, f: Flat(p), z: (rig.pieces[i].panels[j].layer * Panel.pile - 0.5) * thick))
        } }
        var out: [Hit] = []
        for x in all.indices { for y in (x + 1)..<max(x + 1, all.count) {
            let a = all[x], b = all[y], turn = a.f.n.dot(b.f.n)
            guard abs(turn) > 0.97 else { continue }
            if a.i == b.i { let p = rig.pieces[a.i].panels; if p[a.j].parent == b.j && p[a.j].soft || p[b.j].parent == a.j && p[b.j].soft { continue } } // one bend
            if a.f.lo.x > b.f.hi.x + 2 || b.f.lo.x > a.f.hi.x + 2 || a.f.lo.y > b.f.hi.y + 2 || b.f.lo.y > a.f.hi.y + 2 || a.f.lo.z > b.f.hi.z + 2 || b.f.lo.z > a.f.hi.z + 2 { continue }
            // where the middle of `a` lies over `b`, all over the place they share
            var low = Double.infinity, high = -Double.infinity, n = 0
            for v in Bench.spread(a.f) {
                let q = v + a.f.n * a.z, d = (q - b.f.o).dot(b.f.n), foot = q - b.f.n * d
                guard b.f.inside(foot) > 0.4 else { continue }
                n += 1; low = min(low, d - b.z); high = max(high, d - b.z)
            }
            guard n > 2, low < 30, high > -30 else { continue }
            // it should be on one side everywhere, by a whole thickness
            let deep = min(thick - low, high + thick)
            if deep > 0.03 { out.append(Hit(a: (a.i, a.j), b: (b.i, b.j), t: t, deep: deep, low: low, high: high)) }
        } }
        return out.sorted { $0.deep > $1.deep }
    }
    /// Places all over a sheet, a little away from its edge.
    private static func spread(_ f: Flat) -> [V3] {
        let b = Box2(f.q)!, n = 24
        var out: [V3] = []
        for i in 0...n { for j in 0...n {
            let w = V2(b.min.x + b.w * Double(i) / Double(n), b.min.y + b.h * Double(j) / Double(n)), v = f.o + f.u * w.x + f.v * w.y
            if f.inside(v) > 0.4 { out.append(v) }
        } }
        return out
    }
}
