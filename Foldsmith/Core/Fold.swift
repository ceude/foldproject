import Foundation

enum Edge: UInt8, Sendable { case none, fold, cut }

/// All pieces of a box, ready to fold: `moves(at:)` says where every panel is at any moment between flat (0) and finished (1).
public struct Rig: Sendable {
    public let pieces: [Piece]
    struct Ring: Sendable { var p: [V2]; var e: [Edge] }
    let rings: [[Ring]]
    let flat: [V2]          // where the middle of each flat piece lies on the mat
    let reach: [[Double]]   // how far a panel, with everything that hangs on it, goes away from its crease

    public init(_ pieces: [Piece]) {
        self.pieces = pieces
        rings = pieces.map { piece in
            var kids: [[Line2]] = piece.panels.map { _ in [] }
            for p in piece.panels where p.parent >= 0 { kids[p.parent].append(Line2(p.hinge.0, p.hinge.1)) }
            return piece.panels.enumerated().map { i, p in Self.ring(p, kids[i], soft: Set(piece.panels.indices.filter { piece.panels[$0].parent == i && piece.panels[$0].soft }.map { key(piece.panels[$0].hinge) }), joins: piece.joins.map { Line2($0.0, $0.1) }) }
        }
        reach = pieces.map { piece in
            var r = [Double](repeating: 10, count: piece.panels.count)
            for (j, p) in piece.panels.enumerated() {
                // up through everything it hangs on
                var i = j
                while piece.panels[i].parent >= 0 {
                    let h = piece.panels[i].hinge, u = (h.1 - h.0).unit
                    for v in p.poly { r[i] = max(r[i], abs(u.cross(v - h.0))) }
                    i = piece.panels[i].parent
                }
            }
            return r
        }
        let take = pieces.map { p -> Box2 in let b = p.bounds, h = max(b.h, p.room), w = max(b.w, p.room); return Box2(b.center - V2(w / 2, h / 2), b.center + V2(w / 2, h / 2)) }
        let lie = Self.arrange(take, gap: 14, column: pieces.first?.name == "sleeve", rows: pieces.first?.name == "case")
        // the first piece stays where it lies and the others come to it; what is put together from strips goes up next to them
        var home = lie.first ?? V2(0, 0)
        if let f = pieces.first, f.place.turnX != 0 { home = V2(zip(lie, take).map { $0.x - $1.w / 2 }.min()! - f.bounds.w / 2 - 24, 0) }
        flat = lie.map { $0 - home }
    }

    static func ring(_ p: Panel, _ kids: [Line2], soft: Set<[Int]>, joins: [Line2]) -> Ring {
        var e: [Edge] = []
        for i in p.poly.indices {
            let a = p.poly[i], b = p.poly[(i + 1) % p.poly.count], u = (b - a).unit, l = (b - a).length
            func covers(_ h: Line2) -> Bool {
                guard abs(u.cross(h.a - a)) < 0.02, abs(u.cross(h.b - a)) < 0.02 else { return false }
                let x = u.dot(h.a - a), y = u.dot(h.b - a)
                return min(max(x, y), l) - max(min(x, y), 0) > l * 0.5
            }
            if p.parent >= 0, covers(Line2(p.hinge.0, p.hinge.1)) { e.append(p.soft ? .none : .fold) }
            else if let k = kids.first(where: covers) { e.append(soft.contains(key((k.a, k.b))) ? .none : .fold) }
            else { e.append(joins.contains(where: covers) ? .none : .cut) }
        }
        var ring = Ring(p: p.poly, e: e)
        // a hole joins the outline through a line that is not drawn
        for h in p.holes where h.count > 2 {
            let hole = Poly.area(h) > 0 ? h.reversed() : h
            var best = (0, 0, Double.infinity)
            for (i, a) in ring.p.enumerated() { for (j, b) in hole.enumerated() where (a - b).length < best.2 { best = (i, j, (a - b).length) } }
            let loop = (0...hole.count).map { hole[(best.1 + $0) % hole.count] }
            ring.p.insert(contentsOf: loop + [ring.p[best.0]], at: best.0 + 1)
            ring.e.insert(contentsOf: [.none] + [Edge](repeating: .cut, count: hole.count) + [.none], at: best.0)
        }
        return ring
    }

    /// Lays the flat pieces next to each other, in whichever way takes the smaller square.
    static func arrange(_ b: [Box2], gap: Double, column: Bool = false, rows: Bool = false) -> [V2] {
        guard b.count > 1 else { return [V2(0, 0)] }
        var best: [V2] = [], size = Double.infinity
        for per in rows ? b.count / 2...b.count / 2 : 1...(column ? 1 : b.count) {
            var at: [V2] = [], y = 0.0, wide = 0.0, i = 0
            while i < b.count {
                let row = Array(b[i..<min(b.count, i + per)]), h = row.map(\.h).max()!, w = row.reduce(-gap) { $0 + $1.w + gap }
                var x = -w / 2
                for r in row { at.append(V2(x + r.w / 2, -(y + h / 2))); x += r.w + gap }
                wide = max(wide, w); y += h + gap; i += per
            }
            y -= gap
            if max(wide, y) < size { size = max(wide, y); best = at.map { V2($0.x, $0.y + y / 2) } }
        }
        return best
    }

    /// Where every panel is at time `t`, piece by piece. With `hand`, folds are off by up to that many millimetres at their far end, always in the same way.
    func moves(at t: Double, hand: Double = 0) -> [[Move]] {
        var out = pieces.indices.map { moves($0, at: t, hand) }
        for (i, piece) in pieces.enumerated() where t < 1 {
            guard let host = piece.place.on else { continue }
            // glued on: it keeps its place on the other piece
            guard t > piece.place.from else { continue }
            let end = moves(i, at: 1, hand)[0]
            let there = out[host][0].after(moves(host, at: 1, hand)[0].back).after(end), c = V3(Poly.middle(piece.panels[0].poly).x, Poly.middle(piece.panels[0].poly).y, 0)
            let from = V3(flat[i].x, flat[i].y, 0), to = there(c), (e, up) = piece.place.way(t, rise: to.z - from.z), by = (from - to) * (1 - e) + V3(0, 0, up)
            // a tray that goes in upside down is turned over on the way
            let over = piece.panels.count > 1 && piece.place.turnX == 0 && there.ez.z < -0.5 && piece.stand == 0
            let turned = over ? Move.around(V3(1, 0, 0), .pi * (1 - e), at: to).after(there) : there
            let fix = Move.shift(by).after(turned).after(out[i][0].back)
            out[i] = out[i].map { fix.after($0) }
        }
        return out
    }

    static func along(_ track: [(t: Double, angle: Double)], _ t: Double) -> Double {
        guard let i = track.firstIndex(where: { $0.t >= t }) else { return track.last?.angle ?? 0 }
        guard i > 0 else { return track[0].angle }
        let a = track[i - 1], b = track[i]
        return mix(a.angle, b.angle, (t - a.t) / max(1e-9, b.t - a.t))
    }
    private func moves(_ i: Int, at t: Double, _ hand: Double) -> [Move] {
        let piece = pieces[i]
        var m: [Move] = []
        for p in piece.panels {
            guard p.parent >= 0 else { m.append(Move()); continue }
            let k = ease((t - p.from) / max(0.0001, p.to - p.from)), d = p.hinge.1 - p.hinge.0
            let side = d.cross(Poly.middle(p.poly) - p.hinge.0) >= 0 ? 1.0 : -1.0
            let size: Double = abs(p.angle), upright = size > 60 && size < 120, onBase = piece.panels[p.parent].parent < 0
            let free = !p.soft && p.part != .glue && upright && onBase && piece.joins.isEmpty // not one strip of a curved flap
            let dice: Int = (m.count &* 37 &+ i &* 17) % 11, shift: Double = Double(dice) / 5 - 1
            var off = 0.0
            if free && hand > 0 {
                off = shift * hand / reach[i][m.count] * 180 / .pi
            }
            let held = p.held.by * sin(.pi * clamp((t - p.held.from) / max(0.0001, p.held.to - p.held.from), 0, 1))
            let angle = p.track.isEmpty ? (p.angle + off) * k : Self.along(p.track, t) + off * k
            let turn = Move.around(V3(d.x, d.y, 0), rad(angle + held) * side, at: V3(p.hinge.0.x, p.hinge.0.y, 0))
            m.append(m[p.parent].after(turn))
        }
        let raise = ease(t / 0.3), end = piece.place.at, (e, up) = piece.place.way(t, rise: end.z)
        var pose = Move.around(V3(1, 0, 0), rad(piece.stand) * (piece.stood ? 1 : raise))
        if piece.spin != 0 { pose = Move.around(V3(0, 0, 1), rad(piece.spin) * raise).after(pose) }
        if piece.over.count == 2 { pose = Move.around(V3(0, 1, 0), .pi * (ease((t - piece.over[0].lowerBound) / (piece.over[0].upperBound - piece.over[0].lowerBound)) - ease((t - piece.over[1].lowerBound) / (piece.over[1].upperBound - piece.over[1].lowerBound)))).after(pose) }
        pose = Move.around(V3(1, 0, 0), rad(piece.place.turnX) * e).after(pose)
        // a lid sits a little askew, as far as it has room on the box
        let askew = piece.place.turnX != 0 && hand > 0 ? hand / max(20, max(piece.bounds.w, piece.bounds.h) / 2) : 0
        pose = Move.around(V3(0, 0, 1), (rad(piece.place.turnZ) + askew) * e).after(pose)
        m = m.map { pose.after($0) }
        // the middle of what is there, so the box stays put while it folds
        var lo = V3(.infinity, .infinity, .infinity), hi = lo * -1
        for (j, p) in piece.panels.enumerated() { for v in p.poly {
            let q = m[j](V3(v.x, v.y, 0))
            lo = V3(min(lo.x, q.x), min(lo.y, q.y), min(lo.z, q.z)); hi = V3(max(hi.x, q.x), max(hi.y, q.y), max(hi.z, q.z))
        } }
        let start = flat[i]
        let to = V3(mix(start.x, end.x, piece.place.across(t, e)), mix(start.y, end.y, e), end.z * e + up)
        let by = V3(to.x - (lo.x + hi.x) / 2, to.y - (lo.y + hi.y) / 2, to.z - lo.z)
        return m.map { Move.shift(by).after($0) }
    }

    /// The size of the finished box, outside.
    public var finished: V3 {
        var lo = V3(.infinity, .infinity, .infinity), hi = lo * -1
        for (i, ms) in moves(at: 1).enumerated() { for (j, m) in ms.enumerated() { for v in pieces[i].panels[j].poly {
            let q = m(V3(v.x, v.y, 0))
            lo = V3(min(lo.x, q.x), min(lo.y, q.y), min(lo.z, q.z)); hi = V3(max(hi.x, q.x), max(hi.y, q.y), max(hi.z, q.z))
        } } }
        return hi - lo
    }
}

extension Piece {
    /// The most room it takes up while it folds: a long strip swings wide before it closes.
    func swept(to end: Double) -> Double {
        var p = self
        p.place = Place(from: 0, to: 0.001)
        let rig = Rig([p])
        return (0...24).reduce(0) { most, k in
            let b = Box2(rig.panels(at: end * Double(k) / 24)[0].flatMap { $0.map { V2($0.x, $0.y) } })!
            return max(most, b.w, b.h)
        }
    }
}

private func key(_ h: (V2, V2)) -> [Int] {
    let a = [Int((h.0.x * 100).rounded()), Int((h.0.y * 100).rounded())], b = [Int((h.1.x * 100).rounded()), Int((h.1.y * 100).rounded())]
    return a.lexicographicallyPrecedes(b) ? a + b : b + a
}

extension Rig {
    /// Every panel in space, piece by piece, for measuring.
    public func panels(at t: Double, hand: Double = 0) -> [[[V3]]] {
        let m = moves(at: t, hand: hand)
        return pieces.enumerated().map { i, piece in piece.panels.enumerated().map { j, p in p.poly.map { m[i][j](V3($0.x, $0.y, 0)) } } }
    }
}
