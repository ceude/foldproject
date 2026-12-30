import Foundation

/// More outlines for boxes with straight walls: round parts that run into each other, trees, moons, letters and digits.
extension Drafter {
    enum Lump { case disc(V2, Double), block([V2]) }

    /// The outline of parts that overlap, `d` larger all the way round. It starts near `seam`.
    /// The sides are found once and then moved out, so a lid has the same sides as its box and the same distance to it everywhere.
    static func merged(_ parts: [Lump], _ d: Double, seam: V2, bend: Double = .pi / 12) -> [V2] {
        func covered(_ v: V2, _ me: Int) -> Bool {
            parts.indices.contains { i in
                guard i != me else { return false }
                switch parts[i] {
                case .disc(let c, let r): return (v - c).length < r - 1e-7
                case .block(let q): return q.indices.allSatisfy { (q[($0 + 1) % q.count] - q[$0]).unit.cross(v - q[$0]) > 1e-7 }
                }
            }
        }
        /// Where a straight line from `a` to `b` meets a circle, 0 to 1.
        func meets(_ a: V2, _ b: V2, _ c: V2, _ r: Double) -> [Double] {
            let u = b - a, w = a - c, A = u.dot(u), B = w.dot(u), k = B * B - A * (w.dot(w) - r * r)
            guard k > 0 else { return [] }
            return [(-B - k.squareRoot()) / A, (-B + k.squareRoot()) / A]
        }
        var runs: [[V2]] = []
        for (i, p) in parts.enumerated() {
            switch p {
            case .disc(let c, let r):
                var at: [Double] = []
                for (j, o) in parts.enumerated() where j != i {
                    switch o {
                    case .disc(let e, let q):
                        let far = (e - c).length
                        guard far < r + q, far > abs(r - q) else { continue }
                        let m = atan2(e.y - c.y, e.x - c.x), k = acos(clamp((r * r + far * far - q * q) / (2 * r * far), -1, 1))
                        at += [m - k, m + k]
                    case .block(let q):
                        for n in q.indices { let a = q[n], b = q[(n + 1) % q.count]; for t in meets(a, b, c, r) where t > 0 && t < 1 { let v = a + (b - a) * t - c; at.append(atan2(v.y, v.x)) } }
                    }
                }
                at = at.map { let a = $0.truncatingRemainder(dividingBy: 2 * .pi); return a < 0 ? a + 2 * .pi : a }.sorted()
                if at.isEmpty { at = [atan2(seam.y - c.y, seam.x - c.x)] }
                for (n, a) in at.enumerated() {
                    let b = n + 1 < at.count ? at[n + 1] : at[0] + 2 * .pi
                    guard b - a > 1e-6, !covered(c + V2(cos((a + b) / 2), sin((a + b) / 2)) * r, i) else { continue }
                    runs.append(Poly.arc(c, r, a, b, steps: max(1, min(Int(((b - a) / bend).rounded(.up)), Int((b - a) * r / 3)))))
                }
            case .block(let q):
                for n in q.indices {
                    let a = q[n], b = q[(n + 1) % q.count]
                    var at = [0.0, 1]
                    for (j, o) in parts.enumerated() where j != i {
                        switch o {
                        case .disc(let c, let r): at += meets(a, b, c, r).filter { $0 > 0 && $0 < 1 }
                        case .block(let e):
                            for m in e.indices {
                                let c = e[m], f = e[(m + 1) % e.count] - c, u = b - a, k = u.cross(f)
                                guard abs(k) > 1e-9 else { continue }
                                let t = (c - a).cross(f) / k, w = (c - a).cross(u) / k
                                if t > 0, t < 1, w >= 0, w <= 1 { at.append(t) }
                            }
                        }
                    }
                    at.sort()
                    for (x, y) in zip(at, at.dropFirst()) where y - x > 1e-9 && !covered(a + (b - a) * ((x + y) / 2), i) { runs.append([a + (b - a) * x, a + (b - a) * y]) }
                }
            }
        }
        // one after another
        var out: [V2] = [], now = runs.indices.min { (runs[$0][0] - seam).length < (runs[$1][0] - seam).length }!, left = Set(runs.indices)
        while left.contains(now) {
            left.remove(now); out += runs[now].dropLast()
            let end = runs[now][runs[now].count - 1]
            now = runs.indices.min { (runs[$0][0] - end).length < (runs[$1][0] - end).length }!
        }
        // two corners at one place are one
        var i = 0
        while i < out.count { if out.count > 4, (out[(i + 1) % out.count] - out[i]).length < 0.9 { out.remove(at: (i + 1) % out.count); if i >= out.count { break } } else { i += 1 } }
        // nor is a corner that is hardly one, next to a hair of a side: nobody can fold that
        i = 0
        while i < out.count {
            let a = out[(i + out.count - 1) % out.count], b = out[i], c = out[(i + 1) % out.count], u = b - a, v = c - b
            if out.count > 4, min(u.length, v.length) < 4, abs(atan2(u.cross(v), u.dot(v))) < rad(5) { out.remove(at: i) } else { i += 1 }
        }
        return Poly.swell(out, d)
    }

    static func egg(_ w: Double, _ h: Double, _ d: Double) -> [V2] {
        let n = 36, fine = 720
        func at(_ u: Double) -> V2 { V2(w / 2 * cos(u) * (1 - 0.17 * sin(u)) / 1.0146, h / 2 * sin(u)) }
        var way = [0.0]
        for i in 1...fine { way.append(way[i - 1] + (at(2 * .pi * Double(i) / Double(fine)) - at(2 * .pi * Double(i - 1) / Double(fine))).length) }
        return (0..<n).map { i in
            let want = way[fine] * (Double(i) + 0.5) / Double(n), k = way.firstIndex { $0 >= want }!, u = 2 * Double.pi * Double(k) / Double(fine)
            return at(u) + (at(u + 0.001) - at(u - 0.001)).unit.left * -d
        }
    }

    /// The moon a few days old. Its tips are cut off, so that they can be folded.
    static func moon(_ w: Double, _ d: Double) -> [V2] {
        let R = w / 2, c = V2(R * 0.54, 0), r = R * 0.76, a = rad(62), P = V2(R * cos(a), R * sin(a)), q = (P - c).unit, Q = c + q * r
        // the short side at a tip, moved out by `d`, and where it meets both curves
        let u = (Q - P).unit, out = u.left * (u.left.dot(V2(0, 1)) > 0 ? 1 : -1), o = P + out * d
        func meets(_ m: V2, _ r: Double, _ near: V2) -> V2 {
            let w = o - m, b = w.dot(u), k = (b * b - w.dot(w) + r * r).squareRoot()
            return [-b - k, -b + k].map { o + u * $0 }.min { ($0 - near).length < ($1 - near).length }!
        }
        let p = meets(V2(0, 0), R + d, P), e = meets(c, r - d, Q)
        let a0 = atan2(p.y, p.x), b0 = atan2(e.y - c.y, e.x - c.x)
        let outer = Poly.arc(V2(0, 0), R + d, a0, 2 * .pi - a0, steps: 20), inner = Poly.arc(c, r - d, b0, 2 * .pi - b0, steps: 12)
        return outer + inner.reversed()
    }
    static func cloud(_ w: Double, _ d: Double) -> [V2] {
        merged([.disc(V2(-0.33, -0.12), 0.17), .disc(V2(0.33, -0.12), 0.17), .disc(V2(-0.13, 0.04), 0.21), .disc(V2(0.15, 0), 0.17), .block([V2(-0.33, -0.2899), V2(0.33, -0.2899), V2(0.33, 0), V2(-0.33, 0)])].map { sized($0, w) }, d, seam: V2(0, 0.2) * w)
    }
    static func bone(_ w: Double, _ d: Double) -> [V2] {
        merged([-1, 1].flatMap { x in [-1, 1].map { y in .disc(V2(x * 0.352, y * 0.112), 0.148) } }.map { sized($0, w) } + [sized(.block([V2(-0.35, -0.1), V2(0.35, -0.1), V2(0.35, 0.1), V2(-0.35, 0.1)]), w)], d, seam: V2(-0.2, 0.1) * w)
    }
    static func bear(_ w: Double, _ d: Double) -> [V2] {
        merged([.disc(V2(0, -0.06), 0.42), .disc(V2(-0.33, 0.27), 0.17), .disc(V2(0.33, 0.27), 0.17)].map { sized($0, w) }, d, seam: V2(-0.2, 0.36) * w)
    }
    static func bunny(_ w: Double, _ d: Double) -> [V2] {
        func ear(_ x: Double) -> [Lump] {
            let a = V2(x * 0.21, 0.24), b = V2(x * 0.31, 0.86), r = 0.172, u = (b - a).unit.left * (r * 0.9995)
            return [.disc(b, r), .block([a - u, b - u, b + u, a + u])]
        }
        return merged((ear(-1) + ear(1) + [.disc(V2(0, 0), 0.5)]).map { sized($0, w) }, d, seam: V2(0, -0.5) * w)
    }
    static func butterfly(_ w: Double, _ d: Double) -> [V2] {
        merged([.disc(V2(-0.262, 0.14), 0.238), .disc(V2(0.262, 0.14), 0.238), .disc(V2(-0.2, -0.215), 0.185), .disc(V2(0.2, -0.215), 0.185), .block([V2(-0.075, -0.33), V2(0.075, -0.33), V2(0.075, 0.27), V2(-0.075, 0.27)])].map { sized($0, w) }, d, seam: V2(0, 0.27) * w)
    }
    static func pumpkin(_ w: Double, _ d: Double) -> [V2] {
        merged([.disc(V2(-0.235, -0.04), 0.265), .disc(V2(0.235, -0.04), 0.265), .disc(V2(0, -0.03), 0.31), .block([V2(-0.075, 0), V2(0.075, 0), V2(0.1, 0.41), V2(-0.05, 0.41)])].map { sized($0, w) }, d, seam: V2(-0.03, 0.41) * w)
    }
    /// A round head, and three waves below.
    static func ghost(_ w: Double, _ l: Double, _ d: Double) -> [V2] {
        let r = w / 2, k = w * 0.176, low = k - l / 2
        return merged([.disc(V2(0, l / 2 - r), r), .block([V2(-r * 0.9999, low), V2(r * 0.9999, low), V2(r * 0.9999, l / 2 - r), V2(-r * 0.9999, l / 2 - r)])] + [-1.0, 0, 1].map { .disc(V2($0 * (r - k), low), k * 0.9999) }, d, seam: V2(-r * 0.4, l / 2))
    }
    private static func sized(_ l: Lump, _ w: Double) -> Lump { switch l { case .disc(let c, let r): .disc(c * w, r * w); case .block(let p): .block(p.map { $0 * w }) } }

    /// A window with a round top, a tombstone, a door.
    static func arch(_ w: Double, _ l: Double, _ d: Double) -> [V2] {
        let r = w / 2, y = l / 2 - r
        return Poly.arc(V2(0, y), r + d, 0, .pi, steps: 14) + [V2(-r - d, -l / 2 - d), V2(r + d, -l / 2 - d)]
    }
    static func fir(_ w: Double, _ l: Double, _ d: Double) -> [V2] {
        let half = [V2(0.09, -0.5), V2(0.09, -0.38), V2(0.5, -0.38), V2(0.23, -0.1), V2(0.39, -0.1), V2(0.17, 0.16), V2(0.29, 0.16)]
        let p = half + [V2(0, 0.5)] + half.reversed().map { V2(-$0.x, $0.y) }
        return Poly.swell(p.map { V2($0.x * w, $0.y * l) }, d)
    }
    static func cross(_ w: Double, _ l: Double, _ d: Double) -> [V2] {
        let k = min(w, l) * 0.17, a = w / 2, b = l / 2, y = l * 0.14
        return Poly.swell([V2(-k, -b), V2(k, -b), V2(k, y - k), V2(a, y - k), V2(a, y + k), V2(k, y + k), V2(k, b), V2(-k, b), V2(-k, y + k), V2(-a, y + k), V2(-a, y - k), V2(-k, y - k)], d)
    }

    // MARK: letters and digits

    /// Seven units high: the outline against the clock, then its holes the other way round.
    static let glyphs: [Character: String] = [
        "A": "0 0 1.5 0 1.5 1.9 3.5 1.9 3.5 0 5 0 5 6 4 7 1 7 0 6|1.5 3.3 1.5 5.6 3.5 5.6 3.5 3.3",
        "B": "0 0 4 0 5 1 5 2.9 4.4 3.5 5 4.1 5 6 4 7 0 7|1.5 1.4 1.5 2.8 3.5 2.8 3.5 1.4|1.5 4.2 1.5 5.6 3.5 5.6 3.5 4.2",
        "C": "1 0 4 0 5 1 5 2.5 3.5 2.5 3.5 1.5 1.5 1.5 1.5 5.5 3.5 5.5 3.5 4.5 5 4.5 5 6 4 7 1 7 0 6 0 1",
        "D": "0 0 3.7 0 5 1.3 5 5.7 3.7 7 0 7|1.5 1.5 1.5 5.5 2.9 5.5 3.5 4.9 3.5 2.1 2.9 1.5",
        "E": "0 0 4.6 0 4.6 1.5 1.5 1.5 1.5 2.8 4 2.8 4 4.2 1.5 4.2 1.5 5.5 4.6 5.5 4.6 7 0 7",
        "F": "0 0 1.5 0 1.5 2.7 4 2.7 4 4.2 1.5 4.2 1.5 5.5 4.6 5.5 4.6 7 0 7",
        "G": "1 0 4 0 5 1 5 3.8 2.7 3.8 2.7 2.5 3.5 2.5 3.5 1.5 1.5 1.5 1.5 5.5 3.5 5.5 3.5 4.8 5 4.8 5 6 4 7 1 7 0 6 0 1",
        "H": "0 0 1.5 0 1.5 2.75 3.5 2.75 3.5 0 5 0 5 7 3.5 7 3.5 4.25 1.5 4.25 1.5 7 0 7",
        "I": "0 0 3.7 0 3.7 1.5 2.6 1.5 2.6 5.5 3.7 5.5 3.7 7 0 7 0 5.5 1.1 5.5 1.1 1.5 0 1.5",
        "J": "1 0 4 0 5 1 5 7 3.5 7 3.5 1.5 1.5 1.5 1.5 2.6 0 2.6 0 1",
        "K": "0 0 1.5 0 1.5 2.3 2 3 3.4 0 5.1 0 3.1 4.2 5 7 3.2 7 1.5 4.5 1.5 7 0 7",
        "L": "0 0 4.5 0 4.5 1.5 1.5 1.5 1.5 7 0 7",
        "M": "0 0 1.5 0 1.5 4.2 3 1.9 4.5 4.2 4.5 0 6 0 6 7 4.5 7 3 4.6 1.5 7 0 7",
        "N": "0 0 1.5 0 1.5 4.1 3.7 0 5.2 0 5.2 7 3.7 7 3.7 2.9 1.5 7 0 7",
        "O": "1 0 4 0 5 1 5 6 4 7 1 7 0 6 0 1|1.5 2.1 1.5 4.9 2.1 5.5 2.9 5.5 3.5 4.9 3.5 2.1 2.9 1.5 2.1 1.5",
        "P": "0 0 1.5 0 1.5 2.5 4 2.5 5 3.5 5 6 4 7 0 7|1.5 4 1.5 5.5 3.5 5.5 3.5 4",
        "Q": "1 0 4 0 4.7 -0.7 5.7 0.3 5 1 5 6 4 7 1 7 0 6 0 1|1.5 2.1 1.5 4.9 2.1 5.5 2.9 5.5 3.5 4.9 3.5 2.1 2.9 1.5 2.1 1.5",
        "R": "0 0 1.5 0 1.5 2.5 2 2.5 3.4 0 5.1 0 3.8 2.6 5 3.6 5 6 4 7 0 7|1.5 4 1.5 5.5 3.5 5.5 3.5 4",
        "S": "1 0 4 0 5 1 5 3.2 4 4.2 1.5 4.2 1.5 5.5 3.5 5.5 3.5 4.95 5 4.95 5 6 4 7 1 7 0 6 0 3.8 1 2.8 3.5 2.8 3.5 1.5 1.5 1.5 1.5 2.05 0 2.05 0 1",
        "T": "1.75 0 3.25 0 3.25 5.5 5 5.5 5 7 0 7 0 5.5 1.75 5.5",
        "U": "1 0 4 0 5 1 5 7 3.5 7 3.5 1.5 1.5 1.5 1.5 7 0 7 0 1",
        "V": "1.9 0 3.5 0 5.4 7 3.8 7 2.7 2.6 1.6 7 0 7",
        "W": "1.3 0 2.8 0 3.7 3.4 4.6 0 6.1 0 7.4 7 5.9 7 5.25 3.2 4.45 6.2 2.95 6.2 2.15 3.2 1.5 7 0 7",
        "X": "0 0 1.7 0 2.6 2.1 3.5 0 5.2 0 3.5 3.5 5.2 7 3.5 7 2.6 4.9 1.7 7 0 7 1.7 3.5",
        "Y": "1.85 0 3.35 0 3.35 2.9 5.2 7 3.5 7 2.6 4.7 1.7 7 0 7 1.85 2.9",
        "Z": "0 0 5 0 5 1.5 2 1.5 5 5.6 5 7 0 7 0 5.5 3 5.5 0 1.4",
        "0": "1 0 3.8 0 4.8 1 4.8 6 3.8 7 1 7 0 6 0 1|1.5 2.1 1.5 4.9 2.1 5.5 2.7 5.5 3.3 4.9 3.3 2.1 2.7 1.5 2.1 1.5",
        "1": "1.2 0 2.8 0 2.8 7 1.5 7 0 5.7 0 4.1 1.2 5",
        "2": "0 0 5 0 5 1.5 2.3 1.5 5 4 5 6 4 7 1 7 0 6 0 4.6 1.5 4.6 1.5 5.5 3.5 5.5 3.5 4.6 0 1.4",
        "3": "1 0 4 0 5 1 5 2.9 4.4 3.5 5 4.1 5 6 4 7 1 7 0 6 0 4.9 1.5 4.9 1.5 5.5 3.5 5.5 3.5 4.2 1.7 4.2 1.7 2.8 3.5 2.8 3.5 1.5 1.5 1.5 1.5 2.1 0 2.1 0 1",
        "4": "2.9 0 4.4 0 4.4 1.4 5.1 1.4 5.1 2.8 4.4 2.8 4.4 7 2.6 7 0 2.8 0 1.4 2.9 1.4|1.6 2.8 2.9 4.9 2.9 2.8",
        "5": "1 0 4 0 5 1 5 3.4 4 4.4 1.5 4.4 1.5 5.5 4.7 5.5 4.7 7 0 7 0 3 3.5 3 3.5 1.5 1.5 1.5 1.5 2.1 0 2.1 0 1",
        "6": "1 0 4 0 5 1 5 3.3 4 4.3 1.5 4.3 1.5 5.5 3.5 5.5 3.5 4.95 5 4.95 5 6 4 7 1 7 0 6 0 1|1.5 1.5 1.5 2.9 3.5 2.9 3.5 1.5",
        "7": "0.9 0 2.6 0 5 5.6 5 7 0 7 0 5.5 3.25 5.5",
        "8": "1 0 4 0 5 1 5 2.9 4.4 3.5 5 4.1 5 6 4 7 1 7 0 6 0 4.1 0.6 3.5 0 2.9 0 1|1.5 1.4 1.5 2.8 3.5 2.8 3.5 1.4|1.5 4.2 1.5 5.6 3.5 5.6 3.5 4.2",
        "9": "4 7 1 7 0 6 0 3.7 1 2.7 3.5 2.7 3.5 1.5 1.5 1.5 1.5 2.05 0 2.05 0 1 1 0 4 0 5 1 5 6|3.5 5.5 3.5 4.1 1.5 4.1 1.5 5.5",
    ]
    /// The outlines of a letter, `high` millimetres tall.
    static func glyph(_ c: Character, _ high: Double) -> [[V2]] {
        glyphs[c]!.split(separator: "|").map { ring in
            let v = ring.split(separator: " ").map { Double($0)! }
            return stride(from: 0, to: v.count, by: 2).map { V2(v[$0], v[$0 + 1]) * (high / 7) }
        }
    }
    /// A letter or a digit: a back in its shape, a wall around it and one around every hole. With a lid that goes over the outer wall, or open to be filled.
    static func filled(_ s: BoxSpec, _ c: Character) -> [Piece] {
        let t = s.stock.mm, all = glyph(c, s.d), teeth = clamp(s.d * 0.045, 5, 9) + max(0, t - 0.5), lidH = min(s.lid, s.h), shut = s.lid > 0
        func walls(_ name: String, _ p: [V2], _ d: Double, _ h: Double, lid: Bool = false) -> (pieces: [Piece], at: [V2]) {
            rings(name, Poly.swell(p, d), h, t, seam: 0, teeth: teeth, lid: lid, 0.04, 0.23, teethFrom: shut ? 0.24 : 0.25, teethTo: shut ? 0.31 : 0.33)
        }
        let outer = walls("wall", all[0], t / 2, s.h), rest = all.dropFirst().map { walls("inner", $0, t / 2, s.h) }
        var used = outer.pieces.count
        let more = rest.flatMap { r in defer { used += r.pieces.count }; return Array(zip(numbered(r.pieces, from: used + 1), r.at)) }
        func at(_ p: V2, _ z: Double) -> V3 { V3(p.x - outer.at[0].x, p.y - outer.at[0].y, z) }
        var out = numbered(outer.pieces)
        let join = shut ? 0.33 : 0.35, joined = shut ? 0.46 : 0.52, hole = shut ? 0.48 : 0.54, holed = shut ? 0.59 : 0.76
        let one = (joined - join) / Double(max(1, out.count - 1)), two = (holed - hole) / Double(max(1, more.count))
        for k in out.indices.dropFirst() { let a = join + one * Double(k - 1); out[k].place = Place(at: at(outer.at[k], 0), from: a, to: a + one, lift: s.h + 12, drop: 0.5) }
        for (k, (p, m)) in more.enumerated() { var p = p; let a = hole + two * Double(k); p.place = Place(at: at(m, 0), from: a, to: a + two, lift: s.h + 12, drop: 0.45); out.append(p) }
        var back = Piece("back")
        let flat = all.map { Poly.swell($0, -0.3 - t * 0.2) }
        back.root(flat[0]); back.panels[0].holes = Array(flat.dropFirst())
        back.place = Place(at: at(Box2(flat[0])!.center, 0.8 + t), from: more.isEmpty ? joined + 0.03 : holed + 0.02, to: shut ? 0.74 : 1, lift: s.h + 8, drop: 0.45)
        out.append(back)
        guard shut else { return out }
        let rims = walls("rim", all[0], reach(t), lidH, lid: true), first = out.count, z = s.h + t + 0.8 - lidH, turn = (joined - join) / Double(max(1, rims.pieces.count - 1))
        for (k, p) in numbered(rims.pieces, from: used + 1).enumerated() {
            var p = p
            let a = join + turn * Double(k - 1)
            p.place = k == 0 ? Place(at: at(rims.at[0], z), from: 0.76, to: 1, lift: lidH + 8, drop: 0.32) : Place(at: at(rims.at[k], z), from: a, to: a + turn, lift: lidH + 12, drop: 0.5, on: first)
            out.append(p)
        }
        // the holes go through the lid as well, as wide as the walls below leave them
        let cover = Poly.swell(all[0], reach(t) + t / 2 + s.stock.drawn)
        var top = Piece("top")
        top.root(Poly.mirrored(cover)); top.panels[0].holes = all.dropFirst().map { Poly.mirrored(Poly.swell($0, t)) } // it is turned over on its way
        top.place = Place(at: at(Box2(cover)!.center, s.h + t + 0.95 + s.stock.drawn), turnX: 180, from: back.place.from, to: 0.74, lift: max(lidH + 8, s.d * 0.55), drop: 0.45, on: first)
        return out + [top]
    }
}

extension Poly {
    /// Whether two shapes without inward corners cover some of the same ground.
    static func overlap(_ p: [V2], _ q: [V2]) -> Bool {
        !(p.indices.map { (p[$0], p[($0 + 1) % p.count]) } + q.indices.map { (q[$0], q[($0 + 1) % q.count]) }).contains { a, b in
            let n = (b - a).unit.left, x = p.map(n.dot), y = q.map(n.dot)
            return x.max()! < y.min()! + 0.02 || y.max()! < x.min()! + 0.02
        }
    }
}
