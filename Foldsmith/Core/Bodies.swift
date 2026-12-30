import Foundation

/// Boxes with slanted walls and roofs, drafted from what they look like when they are finished.
extension Drafter {
    /// The angle over time of something that is opened and closed again.
    static func swing(_ all: [(t: Double, angle: Double)]) -> [(t: Double, angle: Double)] {
        zip(all, all.dropFirst()).flatMap { a, b in (0..<12).map { i in let u = Double(i) / 12; return (mix(a.t, b.t, u), mix(a.angle, b.angle, ease(u))) } } + [all[all.count - 1]]
    }

    /// A handbag: narrower at the top, a flap over the front, and a handle.
    static func purse(_ s: BoxSpec) -> [Piece] {
        let t = s.stock.mm, a = s.w / 2 + 1.5 * t, b = s.d / 2 + t / 2, h = s.h + t / 2, A = a - min(s.w * 0.07, s.h * 0.12), B = b - min(s.d * 0.14, s.h * 0.1)
        var p = Shell.tray("box", a, b, A, B, h, t, 0.05, 0.4, back: t * 0.4)
        let z = h + t * 0.4, y = -B - t - 0.4, k = (b - B) / h
        let lid = p.wall(3, side: 2, [V3(-A, B, z), V3(A, B, z), V3(A, y, z), V3(-A, y, z)], 0.44, 0.6)
        // the flap lies on the slanting front
        let L = min(s.h * 0.6, 110), q = min(A * 0.55, L * 0.7), down = 1 / (1 + k * k).squareRoot()
        func at(_ v: V2) -> V3 { V3(v.x, y - k * v.y * down, z - v.y * down) }
        let shape = [V2(-A, 0), V2(A, 0)] + Poly.arc(V2(A - q, L - q), q, 0, .pi / 2, steps: 9) + Poly.arc(V2(q - A, L - q), q, .pi / 2, .pi, steps: 9)
        p.wall(lid, side: 2, shape.map(at), 0.56, 0.68)
        let glue = min(s.h * 0.45, 30), r = A + t + 0.35
        var strip = strap(bow(r, s.lid, foot: V2(r + (a - A) * glue / h, -glue)), clamp(s.d * 0.3, 10, 22), 0.05, 0.3)
        strip.place = Place(at: V3(0, (k * L * down + t + 0.4 - (b - B)) / 2, h - glue), from: 0.72, to: 1, lift: 14, drop: 0.4)
        return [p.piece, strip]
    }

    /// A bowl with flat sides that lean out.
    static func bowl(_ s: BoxSpec) -> Piece {
        let t = s.stock.mm, n = max(3, s.count), c = cos(.pi / Double(n)), h = s.h + t / 2, lay = 1.5 * t
        let P = Poly.regular(n, radius: (s.w / 2 + lay) / c).map { V3($0.x, $0.y, 0) }, R = Poly.regular(n, radius: (s.d / 2 + lay) / c).map { V3($0.x, $0.y, h) }
        var p = Shell("box", root: P)
        let walls = (0..<n).map { i in p.wall(0, side: i, [P[(i + 1) % n], P[i], R[i], R[(i + 1) % n]], 0.15, 0.95) }
        let long = (R[0] - P[0]).length, l = min((P[1] - P[0]).length, (R[1] - R[0]).length)
        for i in 0..<n { p.tab(walls[i], side: 1, on: walls[(i + n - 1) % n], min(tabWidth(long, l * 2), l * 0.5), 0.05, 0.5, inset: 0.6 + t / 2) }
        return p.piece
    }

    /// The bottom and the top have the same number of sides, one is turned against the other: triangles all around.
    static func twist(_ s: BoxSpec) -> Piece {
        let n = max(3, s.count), t = s.stock.mm, l = s.w + 2.4 * t * tan(.pi / Double(n)), r = l / 2 / sin(.pi / Double(n)), h = s.h + 1.5 * t, a0 = Double.pi / 2 - .pi / Double(n)
        func low(_ i: Int) -> V3 { let a = a0 + 2 * Double.pi * Double(i) / Double(n); return V3(r * cos(a), r * sin(a), 0) }
        func high(_ i: Int) -> V3 { let a = a0 + 2 * Double.pi * (Double(i) + 0.5) / Double(n); return V3(r * cos(a), r * sin(a), h) }
        func m(_ i: Int) -> Int { ((i % n) + n) % n }
        var p = Shell("box", root: (0..<n).map(low))
        var up: [Int: Int] = [:], down: [Int: Int] = [:]
        /// Hangs a triangle on the side it shares with `on`.
        func hang(_ on: Int, _ q: [V3], _ a: Double, _ b: Double) -> Int {
            let e = p.space[on], k = e.indices.first { i in q.contains { ($0 - e[i]).length < 1e-6 } && q.contains { ($0 - e[(i + 1) % e.count]).length < 1e-6 } }!
            let first = q.firstIndex { ($0 - e[(k + 1) % e.count]).length < 1e-6 }!
            return p.wall(on, side: k, (0..<q.count).map { q[(first + $0) % q.count] }, a, b)
        }
        func upper(_ i: Int) -> [V3] { [low(i + 1), low(i), high(i)] }
        func lower(_ i: Int) -> [V3] { [low(i + 1), high(i), high(i + 1)] }
        up[0] = hang(0, upper(0), 0.12, 0.52)
        // to the left n triangles, to the right all others
        var last = up[0]!
        for k in 1...n { let i = k / 2; if k % 2 == 1 { last = hang(last, lower(i), 0.12, 0.52); down[m(i)] = last } else { last = hang(last, upper(i), 0.12, 0.52); up[m(i)] = last } }
        let end = last
        last = up[0]!
        for k in 1..<n { let i = -(k + 1) / 2; if k % 2 == 1 { last = hang(last, lower(i), 0.1, 0.45); down[m(i)] = last } else { last = hang(last, upper(-k / 2), 0.1, 0.45); up[m(-k / 2)] = last } }
        // the seam: the side that both ends share
        let x = p.space[end], y = p.space[last], both = x.filter { v in y.contains { ($0 - v).length < 1e-6 } }, wide = clamp(l * 0.2, 5, 12)
        p.tab(end, side: p.side(end, both[0], both[1]), on: last, wide * 0.9, 0.04, 0.2, inset: 2 + wide * 1.25, held: (30, 0.34, 0.56))
        for i in 1..<n { p.tab(0, side: i, on: up[i]!, wide, 0.04, 0.2, inset: 1, held: (28, 0.2, 0.56)) }
        // the lid hangs at the back on the triangle beside the first one
        let g = down[0]!, H = [high(1), high(0)] + (1..<(n - 1)).map { high(-$0) }, mid = (H[0] + H[1]) * 0.5, k = 1 - (0.5 + 0.6 * t) / r
        let lid = p.wall(g, side: p.side(g, high(0), high(1)), H.map { mid + ($0 - mid) * k }, 0.74, 1)
        for i in 1..<n { p.tab(lid, side: i, on: down[m(-i)]!, wide * 1.2, 0.56, 0.7, .tuck, inset: 1.2 + t, held: (22, 0.74, 1)) }
        return p.piece
    }

    /// Twelve pentagons: a ball that opens in the middle.
    static func ball(_ s: BoxSpec) -> Piece {
        let t = s.stock.mm, l = s.w + 1.4 * t, R = l / 2 / sin(.pi / 5), R1 = R * (1 + 5.0.squareRoot()) / 2, z1 = (l * l - (R1 - R) * (R1 - R)).squareRoot(), H = l * ((25 + 11 * 5.0.squareRoot()) / 10).squareRoot()
        func ring(_ r: Double, _ z: Double, _ i: Double) -> V3 { let a = -Double.pi / 2 + 2 * Double.pi / 5 * (i - 0.5); return V3(r * cos(a), r * sin(a), z) }
        func low(_ i: Int) -> V3 { ring(R, 0, Double(i)) }
        func one(_ i: Int) -> V3 { ring(R1, z1, Double(i)) }
        func two(_ i: Int) -> V3 { ring(R1, H - z1, Double(i) + 0.5) }
        func top(_ i: Int) -> V3 { ring(R, H, Double(i) + 0.5) }
        var p = Shell("box", root: (0..<5).map(low))
        let under = (0..<5).map { i in p.wall(0, side: i, [low(i + 1), low(i), one(i), two(i), one(i + 1)], 0.12, 0.46) }
        let wide = clamp(l * 0.18, 4, 11)
        for i in 0..<5 { p.tab(under[i], side: 1, on: under[(i + 4) % 5], wide, 0.04, 0.2, inset: 0.8 + t / 2) }
        // the upper half hangs on the one at the back, and is made like the lower one
        func over(_ i: Int) -> [V3] { [one(i), two(i - 1), top(i - 1), top(i), two(i)] }
        func hang(_ on: Int, _ q: [V3], _ a: Double, _ b: Double) -> Int {
            let e = p.space[on], k = e.indices.first { i in q.contains { ($0 - e[i]).length < 1e-6 } && q.contains { ($0 - e[(i + 1) % 5]).length < 1e-6 } }!
            let first = q.firstIndex { ($0 - e[(k + 1) % 5]).length < 1e-6 }!
            return p.wall(on, side: k, (0..<5).map { q[(first + $0) % 5] }, a, b)
        }
        let back = hang(under[2], over(3), 0.74, 1), lid = hang(back, [top(4), top(3), top(2), top(1), top(0)], 0.5, 0.7)
        var upper = [3: back]
        for i in [0, 1, 2, 4] { upper[i] = hang(lid, over(i), 0.5, 0.7) }
        for i in 0..<5 { p.tab(upper[i]!, side: p.side(upper[i]!, two(i), top(i)), on: upper[(i + 1) % 5]!, wide, 0.49, 0.6, inset: 0.8 + t / 2) }
        // flaps that slip into the lower half
        for i in [0, 1, 4] { for (v, on) in [(two(i), under[i]), (two(i - 1), under[(i + 4) % 5])] {
            p.tab(upper[i]!, side: p.side(upper[i]!, one(i), v), on: on, wide * 1.1, 0.56, 0.7, .tuck, inset: 1.4 + t, held: (24, 0.74, 1), share: 0.5)
        } }
        return p.piece
    }

    /// Steps for a stall, so that what stands behind is seen as well.
    static func riser(_ s: BoxSpec) -> Piece {
        let t = s.stock.mm, n = max(2, s.count), a = s.w / 2, D = s.d, R = s.h, H = R * Double(n), y0 = D * Double(n) / 2
        func y(_ k: Int) -> Double { -y0 + D * Double(k) } // where step k begins, counted from the front
        var p = Shell("box", root: [V3(-a, y0, 0), V3(a, y0, 0), V3(a, y0, H), V3(-a, y0, H)])
        var rim: [V2] = [V2(y(0), 0)] // from the front up to the back
        for k in 0..<n { rim += [V2(y(k), R * Double(k + 1)), V2(y(k + 1), R * Double(k + 1))] }
        let edge = Array(rim.dropLast())
        let right = p.wall(0, side: 1, [V3(a, y0, H), V3(a, y0, 0)] + edge.map { V3(a, $0.x, $0.y) }, 0.12, 0.3)
        let left = p.wall(0, side: 3, [V3(-a, y0, 0), V3(-a, y0, H)] + edge.reversed().map { V3(-a, $0.x, $0.y) }, 0.12, 0.3)
        // one strip from the top down: a step, the front below it, and so on
        var strip: [Int] = [], last = 0
        for i in stride(from: rim.count - 1, to: 0, by: -1) {
            let u = rim[i], v = rim[i - 1], first = strip.isEmpty
            last = p.wall(last, side: 2, [V3(-a, u.x, u.y), V3(a, u.x, u.y), V3(a, v.x, v.y), V3(-a, v.x, v.y)], first ? 0.62 : 0.34, first ? 1 : 0.58)
            strip.append(last)
        }
        // the edges of the sides, in the order of the strip
        let high = clamp(min(D, R) * 0.3, 6, 14)
        for (i, on) in strip.enumerated() {
            let u = rim[rim.count - 1 - i], v = rim[rim.count - 2 - i]
            for (wall, x) in [(right, a), (left, -a)] { p.tab(wall, side: p.side(wall, V3(x, u.x, u.y), V3(x, v.x, v.y)), on: on, high, 0.04, 0.16, inset: 0.8 + t) }
        }
        return p.piece
    }

    /// A triangle that stands: a name at the table, or a price.
    static func tent(_ s: BoxSpec) -> Piece {
        let t = s.stock.mm, a = s.w / 2, b = s.d / 2, h = s.h, P = [V3(-a, -b, 0), V3(a, -b, 0), V3(a, b, 0), V3(-a, b, 0)], T0 = V3(-a, 0, h), T1 = V3(a, 0, h)
        var p = Shell("box", root: P)
        let front = p.wall(0, side: 0, [P[1], P[0], T0, T1], 0.2, 0.9)
        let back = p.wall(front, side: 2, [T1, T0, P[3], P[2]], 0.25, 1)
        p.tab(0, side: 2, on: back, clamp(h * 0.25, 7, 14), 0.05, 0.22, inset: 1 + t)
        return p.piece
    }

    /// A pencil: a tube with flat sides and a point. It is filled from below.
    static func pencil(_ s: BoxSpec) -> Piece {
        let t = s.stock.mm, n = 6, turn = tan(.pi / Double(n)), l = s.w + 4.4 * t * turn, r = l / 2 / sin(.pi / Double(n)), h = s.h + 1.5 * t, top = V3(0, 0, h + s.lid)
        // side 0 is at the back; the corners run against the clock seen from above
        func at(_ i: Int, _ z: Double) -> V3 { let a = Double.pi / 2 - .pi / Double(n) + 2 * .pi * Double(i) / Double(n); return V3(r * cos(a), r * sin(a), z) }
        // seen from inside the first corner of a side lies on the right
        var p = Shell("box", root: [at(1, 0), at(0, 0), at(0, h), at(1, h)]), wall = [0: 0], last = 0
        for k in 1...3 { last = p.wall(last, side: k == 1 ? 3 : 2, [at(k, 0), at(k, h), at(k + 1, h), at(k + 1, 0)], 0.09 + 0.04 * Double(3 - k), 0.26 + 0.04 * Double(3 - k)); wall[k] = last }
        last = 0
        for k in 1...2 { let i = -k; last = p.wall(last, side: k == 1 ? 1 : 2, [at(i + 1, h), at(i + 1, 0), at(i, 0), at(i, h)], 0.05 + 0.04 * Double(2 - k), 0.22 + 0.04 * Double(2 - k), trim: 0); wall[n + i] = last }
        p.tab(wall[4]!, side: 2, on: wall[3]!, min(l * 0.55, 12), 0.03, 0.16, inset: 0.8 + t)
        let tips = (0..<n).map { i in p.wall(wall[i]!, side: p.side(wall[i]!, at(i, h), at(i + 1, h)), [at(i + 1, h), at(i, h), top], 0.42, 0.62) }
        for i in 0..<n { let on = tips[(i + n - 1) % n]; p.tab(tips[i], side: 1, on: on, clamp(l * 0.24, 4, 9), 0.36, 0.44, inset: 1, held: (14, 0.42, 0.62)) }
        cap(&p.piece, 0, n, l, h, t, top: false, under: 3, 0.75, 0.9, .tuck)
        p.piece.stand = 90; p.piece.over = [0.64...0.74, 0.91...1]
        return p.piece
    }

    /// The box with a lid that flips open at the back, and a collar inside that holds it shut.
    static func fliptop(_ s: BoxSpec) -> [Piece] {
        let t = s.stock.mm, a = s.w / 2 + 3.3 * t + 0.6, b = s.d / 2 + 2 * t + 0.3, H = s.h + 1.5 * t, back = H - clamp(H * 0.2, 9, 26), front = back - clamp(b * 1.1, 6, 16), e = 0.3
        let P = [V3(-a, -b, 0), V3(a, -b, 0), V3(a, b, 0), V3(-a, b, 0)], T = P.map { V3($0.x, $0.y, H) }
        let K2 = V3(a, b, back), K3 = V3(-a, b, back), F0 = V3(-a, -b, front), F1 = V3(a, -b, front)
        var p = Shell("box", root: [P[3], P[2], K2, K3])
        let right = p.wall(0, side: 1, [K2, P[2], P[1], F1], 0.1, 0.26), left = p.wall(0, side: 3, [P[3], K3, F0, P[0]], 0.1, 0.26)
        let bottom = p.wall(0, side: 0, [P[2], P[3], P[0], P[1]], 0.24, 0.38), low = p.wall(bottom, side: 2, [P[1], P[0], F0, F1], 0.22, 0.34)
        let wide = clamp(b * 0.9, 5, 13)
        p.tab(right, side: 1, on: bottom, wide, 0.04, 0.14, inset: 0.8 + t); p.tab(right, side: 2, on: low, wide, 0.04, 0.14, inset: 0.8 + t)
        p.tab(left, side: 3, on: bottom, wide, 0.04, 0.14, inset: 0.8 + t); p.tab(left, side: 2, on: low, wide, 0.04, 0.14, inset: 0.8 + t)
        let up = V3(0, 0, e)
        let hinge = p.wall(0, side: 2, [K3, K2, T[2], T[3]], 0.1, 0.2), lid = p.wall(hinge, side: 2, [T[3], T[2], T[1], T[0]], 0.6, 0.72)
        p.piece.panels[hinge].track = swing([(0, 0), (0.1, 0), (0.3, -88), (0.76, -88), (1, 0)])
        let face = p.wall(lid, side: 2, [T[0], T[1], F1 + up, F0 + up], 0.6, 0.72)
        let r = p.wall(lid, side: 1, [T[1], T[2], K2 + up, F1 + up], 0.68, 0.76), q = p.wall(lid, side: 3, [T[3], T[0], F0 + up, K3 + up], 0.68, 0.76)
        for (wall, side, on) in [(face, 1, r), (face, 3, q), (hinge, 1, r), (hinge, 3, q)] { p.tab(wall, side: side, on: on, wide * 0.9, 0.58, 0.66, inset: 0.8 + t) }
        // the collar: in front and at both sides, glued to the inside of the front
        var c = Piece("collar")
        let nw = 2 * a - 5.4 * t - 1.2, foot = max(t + 1, front - max(18, front * 0.4)), nh = back - 0.6 - foot, deep = 2 * b - 4.7 * t - 1.55, bite = min(7, nw * 0.16, (back - front) * 0.8)
        let f = c.root([V2(-nw / 2, 0), V2(nw / 2, 0), V2(nw / 2, nh)] + (bite > 2 ? Poly.arc(V2(0, nh), bite, 0, -.pi, steps: 12) : []) + [V2(-nw / 2, nh)])
        c.add(f, side: 1, rect(nh, deep), fold: 90, 0.1, 0.34); c.add(f, side: c.panels[f].poly.count - 1, rect(nh, deep), fold: 90, 0.1, 0.34)
        c.stand = 90; c.spin = 180; c.room = nw + 2 * deep + 30
        p.piece.room = max(p.piece.bounds.w, p.piece.bounds.h) * 1.35
        c.place = Place(at: V3(0, -b + 2.7 * t + 0.65 + deep / 2, foot), from: 0.4, to: 0.58, lift: H + 10, drop: 0.45, on: 0)
        return [p.piece, c]
    }
}
