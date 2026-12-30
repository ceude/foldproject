import Foundation

/// Drafts a piece from the finished box. The walls are given as they stand in space, every one hanging on another; the flat template and the angles of the folds follow from that, so they always belong together.
struct Shell {
    var piece: Piece
    /// Every panel where it ends up. The corners run against the clock for somebody inside the box.
    private(set) var space: [[V3]] = []

    /// `right` is the direction that lies to the right on the template.
    init(_ name: String, root: [V3], right: V3 = V3(1, 0, 0)) {
        piece = Piece(name)
        let n = Shell.normal(root), ex = (right - n * right.dot(n)).unit, ey = n.cross(ex)
        let o = root.reduce(V3(0, 0, 0), +) * (1 / Double(root.count))
        piece.root(root.map { V2(($0 - o).dot(ex), ($0 - o).dot(ey)) })
        // stands up around the long axis of the table
        if abs(ex.x) > 0.999 { piece.stand = atan2(-n.y, n.z) * 180 / .pi }
        space = [root]
    }

    static func normal(_ p: [V3]) -> V3 {
        var n = V3(0, 0, 0)
        for i in p.indices { n = n + (p[i] - p[0]).cross(p[(i + 1) % p.count] - p[0]) }
        return n.unit
    }
    static func middle(_ p: [V3]) -> V3 { p.reduce(V3(0, 0, 0), +) * (1 / Double(p.count)) }
    /// How far a sheet that would go on flat from `a` has to be folded at the edge from `p` to `q` to become `b`.
    static func fold(_ a: [V3], _ b: [V3], at p: V3) -> Double {
        let n = normal(a), m = normal(b), turn = atan2(n.cross(m).length, n.dot(m)) * 180 / .pi
        return (middle(b) - p).dot(n) >= -1e-9 ? turn : -turn
    }

    /// Hangs a wall on side `side` of `parent`. Its first two corners lie on that side, the first one towards the end of the side.
    @discardableResult mutating func wall(_ parent: Int, side: Int, _ p: [V3], _ from: Double, _ to: Double, _ part: Part = .face, layer: Double = 0, soft: Bool = false, trim: Double = 0, angle: Double? = nil, holes: [[V2]] = []) -> Int {
        let q = space[parent], b = q[(side + 1) % q.count], a = q[side], ex = (a - b).unit
        let c = Shell.middle(p) - p[0], ey = (c - ex * c.dot(ex)).unit
        var shape = p.map { V2(($0 - b).dot(ex), ($0 - b).dot(ey)) }
        for i in shape.indices where abs(shape[i].y) < 1e-7 { shape[i].y = 0 }
        if trim > 0 { shape = Shell.trimmed(shape, 1, trim); shape = Shell.trimmed(shape, shape.count - 1, trim) }
        space.append(shape.map { b + ex * $0.x + ey * $0.y })
        return piece.add(parent, side: side, shape, fold: angle ?? Shell.fold(q, p, at: a), from, to, part, layer: layer, soft: soft, holes: holes)
    }

    /// The side of a panel that runs between two corners.
    func side(_ panel: Int, _ a: V3, _ b: V3) -> Int {
        let q = space[panel]
        return q.indices.min { i, j in
            func off(_ k: Int) -> Double { let x = q[k], y = q[(k + 1) % q.count]; return min((x - a).length + (y - b).length, (x - b).length + (y - a).length) }
            return off(i) < off(j)
        }!
    }

    /// Moves one side of an outline inwards.
    static func trimmed(_ p: [V2], _ side: Int, _ by: Double) -> [V2] {
        let n = p.count, a = p[side], b = p[(side + 1) % n], u = (b - a).unit, m = a + u.left * by
        func cut(_ s: V2, _ e: V2) -> V2? { // where the moved side meets the side next to it
            let d = e - s, k = d.cross(u)
            guard abs(k) > 1e-9 else { return nil }
            return s + d * ((m - s).cross(u) / k)
        }
        var r = p
        if let x = cut(p[(side + n - 1) % n], a) { r[side] = x }
        if let x = cut(b, p[(side + 2) % n]) { r[(side + 1) % n] = x }
        return r
    }

    /// Room at the two ends of a side: the angle at that corner of a wall, in degrees.
    private static func corner(_ p: [V3], at v: V3) -> Double {
        let i = p.indices.min { (p[$0] - v).length < (p[$1] - v).length }!
        let a = (p[(i + 1) % p.count] - p[i]).unit, b = (p[(i + p.count - 1) % p.count] - p[i]).unit
        return acos(clamp(a.dot(b), -1, 1)) * 180 / .pi
    }

    /// Puts a tab on a side of a wall, to lie flat on the inside of `on`, which meets it there. It stays clear of everything that has been drawn, and out of sight. Where two tabs come together in a corner, each may have its `share`.
    @discardableResult mutating func tab(_ wall: Int, side: Int, on: Int, _ high: Double, _ from: Double, _ to: Double, _ part: Part = .glue, layer: Double = 1, inset: Double = 0.5, held: (Double, Double, Double)? = nil, share: Double = 1) -> Int {
        let p = space[wall], a = p[side], b = p[(side + 1) % p.count], l = (a - b).length
        let fold = Shell.fold(p, space[on], at: a)
        // x starts at b
        var ends = [Shell.corner(space[on], at: b), Shell.corner(space[on], at: a)].map { clamp($0 * share - 5, 6, 78) }
        let flat = piece.panels[wall].poly, fa = flat[side], fb = flat[(side + 1) % flat.count], ex = (fa - fb).unit, ey = ex.left, long = (fa - fb).length
        func shape() -> [V2] {
            let k0 = 1 / tan(rad(ends[0])), k1 = 1 / tan(rad(ends[1])), h = min(high, (min(l, long) - 2 * inset) * 0.72 / (k0 + k1))
            return [V2(inset, 0), V2(long - inset, 0), V2(long - inset - h * k1, h), V2(inset + h * k0, h)]
        }
        // 0: free, else which end is in the way
        func blocked() -> Int? {
            let s = shape().map { fb + ex * $0.x + ey * $0.y }
            for (i, q) in piece.panels.enumerated() where i != wall {
                if Shell.near(s, q.poly, 0.35) {
                    let c = Poly.middle(q.poly)
                    return (c - s[0]).length < (c - s[1]).length ? 0 : 1
                }
            }
            return nil
        }
        var n = 0
        while n < 60, let e = blocked() { ends[e] = ends[e] > 9 ? ends[e] - 3 : 6; if ends[0] <= 6, ends[1] <= 6 { break }; if ends[e] <= 6 { ends[1 - e] = max(6, ends[1 - e] - 3) }; n += 1 }
        let q = piece.add(wall, side: side, shape(), fold: fold, from, to, part, layer: layer)
        if let h = held { piece.panels[q].held = (min(h.0, max(0, 163 - fold)), h.1, h.2) }
        space.append(space[on]) // only to keep the count
        return q
    }

    /// Whether the upper corners or the ends of a tab come closer to an outline than `d`.
    static func near(_ s: [V2], _ q: [V2], _ d: Double) -> Bool {
        let b = Box2(s)!, c = Box2(q)!
        if b.max.x + d < c.min.x || c.max.x + d < b.min.x || b.max.y + d < c.min.y || c.max.y + d < b.min.y { return false }
        // along the free sides, a little away from the hinge
        var spots: [V2] = []
        for i in 1..<s.count { let e = s[(i + 1) % s.count]; for k in 0...8 { spots.append(s[i] + (e - s[i]) * (Double(k) / 8)) } }
        let base = (s[1] - s[0]).unit
        for v in spots where abs((v - s[0]).cross(base)) > 0.6 {
            if Poly.contains(q, v) { return true }
            for i in q.indices { let a = q[i], e = q[(i + 1) % q.count] - a, t = clamp((v - a).dot(e) / max(1e-9, e.dot(e)), 0, 1); if (v - (a + e * t)).length < d { return true } }
        }
        return q.contains { Poly.contains(s, $0) }
    }
}

extension Poly {
    /// Moves every side of an outline outwards by `d`. The corners stay corners.
    static func grown(_ p: [V2], _ d: Double) -> [V2] {
        p.indices.map { i in
            let a = p[(i + p.count - 1) % p.count], b = p[i], c = p[(i + 1) % p.count]
            let u = (b - a).unit, v = (c - b).unit, k = u.cross(v)
            let m = b - u.left * d, n = b - v.left * d
            guard abs(k) > 1e-6 else { return m }
            return m + u * ((n - m).cross(v) / k)
        }
    }
    /// The same, but a side that gets too short on the way is left out and its neighbours meet.
    static func swell(_ p: [V2], _ d: Double) -> [V2] {
        var e = p.indices.map { i in let u = (p[(i + 1) % p.count] - p[i]).unit; return (at: p[i] - u.left * d, u: u) }
        while true {
            let n = e.count
            let c = e.indices.map { i in
                let a = e[(i + n - 1) % n], b = e[i], k = a.u.cross(b.u)
                return abs(k) > 1e-6 ? a.at + a.u * ((b.at - a.at).cross(b.u) / k) : b.at
            }
            func left(_ i: Int) -> Double { (c[(i + 1) % n] - c[i]).dot(e[i].u) }
            let least = e.indices.min { left($0) < left($1) }!
            if left(least) > 0.6 || n < 5 { return c }
            e.remove(at: least)
        }
    }
    static func mirrored(_ p: [V2]) -> [V2] { p.reversed().map { V2($0.x, -$0.y) } }
}
