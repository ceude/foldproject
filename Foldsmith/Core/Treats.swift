import Foundation

/// Boxes for food and for parties.
extension Drafter {
    /// A point part of the way from `a` to `b`.
    static func between(_ a: V3, _ b: V3, _ u: Double) -> V3 { a + (b - a) * u }

    /// The folding pail of the Chinese takeaway: one sheet without a cut at the bottom, so nothing leaks.
    static func takeout(_ s: BoxSpec) -> Piece {
        let t = s.stock.mm, w = s.w + 3 * t, d = s.d + 5 * t, f = s.lid, h = s.h + 3 * t
        var (p, walls) = pinched(w, d, h, f)
        // the top: two small flaps, the back with a slit, the front with a tongue for it
        let up = atan2(h, f) * 180 / .pi, W = w + 2 * f, D = d + 2 * f, shut = 180 - up, i = 0.6 + t, reach = D * 0.6, tongue = min(11, D * 0.16), slit = W * 0.36
        for e in [1, 3] { p.add(walls[e], side: 2, Drafter.tongue(D, min(D * 0.42, W * 0.3), i + 0.4), fold: shut, 0.64, 0.76, .flap, layer: 2) }
        let deep = D - reach + max(12, D * 0.14), low = D - reach
        let over = [V2(i, 0), V2(W - i, 0)] + Poly.arc(V2(W - i - W * 0.06 - 8, deep - 8), 8, 0, .pi / 2, steps: 6) + Poly.arc(V2(i + W * 0.06 + 8, deep - 8), 8, .pi / 2, .pi, steps: 6)
        let gap = t + 1.4
        p.add(walls[2], side: 2, over, fold: shut, 0.74, 0.86, .flap, layer: 1, holes: [[V2(W / 2 - slit / 2 - 1, low - gap / 2), V2(W / 2 + slit / 2 + 1, low - gap / 2), V2(W / 2 + slit / 2 + 1, low + gap / 2), V2(W / 2 - slit / 2 - 1, low + gap / 2)]])
        let last = p.add(walls[0], side: 2, [V2(i, 0), V2(W - i, 0), V2(W - i - W * 0.06, reach * 0.5), V2(W / 2 + slit / 2, reach), V2(W / 2 - slit / 2, reach), V2(i + W * 0.06, reach * 0.5)], fold: shut, 0.84, 1)
        let lip = p.add(last, side: 3, [V2(0.4, 0), V2(slit - 0.4, 0), V2(slit - 3, tongue), V2(3, tongue)], fold: 90, 0.82, 0.88, .tuck)
        p.panels[lip].held = (min(16, 520 / reach), 0.88, 1)
        return p
    }

    /// Four walls around a bottom with corners that stay whole: they are pinched outwards. Then they lie flat against the front and the back, or stay the way they are.
    static func pinched(_ w: Double, _ d: Double, _ h: Double, _ f: Double, reach: Double = 1, flat lies: Bool = true) -> (Piece, [Int]) {
        var p = Piece("box")
        let S = (h * h + f * f).squareRoot(), up = atan2(h, f) * 180 / .pi
        let r = p.root(center(w, d)), a = w / 2, b = d / 2
        func wall(_ l: Double) -> [V2] { [V2(0, 0), V2(l, 0), V2(l + f, S), V2(-f, S)] }
        var walls: [Int] = []
        for e in 0..<4 { walls.append(p.add(r, side: e, wall(e % 2 == 0 ? w : d), fold: up, 0.05, 0.4)) }
        // the corners: two triangles each, between a side and the front or the back. They are pinched outwards and then laid against the front or the back.
        let lean = atan2(f, S), edge = (S * S + f * f).squareRoot(), flush = Double.pi / 4 - 2 * lean, m = lies ? min(S / cos(flush), 0.45 * w / max(0.05, sin(flush))) : edge * reach
        let steps = 40, from = 0.05, to = 0.4, fold0 = 0.44, fold1 = 0.6
        func moment(_ k: Double) -> (Tf: V3, Ts: V3, M: V3) { // the corner in front on the right, seen from the corner of the bottom
            let x = rad(up) * ease(k), Tf = V3(f, -S * cos(x), S * sin(x)), Ts = V3(S * cos(x), -f, S * sin(x))
            let u = (f + S * cos(x)) / 2.0.squareRoot(), v = S * sin(x), c = edge * m * cos(.pi / 4 - lean), R = (u * u + v * v).squareRoot()
            let g = atan2(v, u) - acos(clamp(c / (R * m), -1, 1)), q = m * cos(g) / 2.0.squareRoot()
            return (Tf, Ts, V3(q, -q, m * sin(g)))
        }
        // the angle of the first triangle against the side, and of the second against the first
        var one: [(t: Double, angle: Double)] = [], two = one
        let o = V3(0, 0, 0)
        for i in 0...steps {
            let k = Double(i) / Double(steps), z = moment(k), at = mix(from, to, k)
            // seen from inside: the side, the triangle on it, the triangle on that
            let side = [V3(0, d, 0), o, z.Ts, z.Ts + V3(0, d + 2 * f, 0)], first = [z.Ts, o, z.M], second = [z.M, o, z.Tf]
            func turn(_ x: [V3], _ y: [V3]) -> Double { let n = Shell.normal(x), q = Shell.normal(y); return atan2(n.cross(q).length, n.dot(q)) * 180 / .pi }
            one.append((at, i == 0 ? 0 : -turn(side, first))); two.append((at, i == 0 ? 0 : turn(first, second)))
        }
        two[steps].angle = 180
        // against the front: the triangle then points the same way as the front does
        let z = moment(1), side = [V3(0, d, 0), o, z.Ts, z.Ts + V3(0, d + 2 * f, 0)], front = [z.Tf, o, V3(-w, 0, 0), z.Tf + V3(-w - 2 * f, 0, 0)]
        let flat = { () -> Double in let n = Shell.normal(side), q = Shell.normal(front); return atan2(n.cross(q).length, n.dot(q)) * 180 / .pi }()
        let start = one[steps].angle
        for i in 1...20 { one.append((mix(fold0, fold1, Double(i) / 20), mix(start, flat, ease(Double(i) / 20)))) }
        one.insert((fold0, start), at: steps + 1)
        for (sx, sy, wall) in [(1.0, -1.0, 1), (1, 1, 1), (-1, 1, 3), (-1, -1, 3)] {
            let v = V2(sx * a, sy * b), Tf = v + V2(sx * f, sy * S), Ts = v + V2(sx * S, sy * f), M = v + V2(sx, sy) * (m / 2.0.squareRoot())
            let x = p.hang(walls[wall], [v, Ts, M], on: (v, Ts), fold: 0, from, fold1, .flap, layer: lies ? -2 : 0)
            let y = p.hang(x, [v, M, Tf], on: (v, M), fold: 180, from, fold1, lies ? .glue : .flap, layer: lies ? 1.6 : 0)
            if !lies { one.removeAll { $0.t > to + 0.001 } }
            p.panels[x].track = one; p.panels[y].track = two
            p.joins.append((v, Tf)); p.creases.append((v, Tf))
        }
        return (p, walls)
    }

    /// Two shells with walls that lean out, joined at the back.
    static func burger(_ s: BoxSpec) -> Piece {
        let t = s.stock.mm, A = s.w / 2 + 1.5 * t, B = s.d / 2 + t / 2, low = s.h * 0.52, high = s.h - low + 2 * t, f = min(s.h * 0.16, min(A, B) * 0.24), a = A - f, b = B - f
        var p = Shell.tray("box", a, b, A, B, low, t, 0.05, 0.42)
        let z = low + 0.3, H = low + 0.3 + high
        let q = [V3(-A, -B, z), V3(A, -B, z), V3(A, B, z), V3(-A, B, z)], u = [V3(-a, -b, H), V3(a, -b, H), V3(a, b, H), V3(-a, b, H)], r = [V3(-A, B, low), V3(A, B, low)]
        let back = p.wall(3, side: 2, [r[0], r[1], u[2], u[3]], 0.5, 1)
        p.piece.panels[back].held = (-84, 0.06, 1)
        let top = p.wall(back, side: 2, [u[3], u[2], u[1], u[0]], 0.46, 0.6)
        let front = p.wall(top, side: 2, [u[0], u[1], q[1], q[0]], 0.46, 0.6)
        let right = p.wall(top, side: 1, [u[1], u[2], q[2], q[1]], 0.58, 0.72, trim: t * 0.5), left = p.wall(top, side: 3, [u[3], u[0], q[0], q[3]], 0.58, 0.72, trim: t * 0.5)
        let wide = min(tabWidth(high, b * 2), b * 0.9)
        for (wall, side, on) in [(front, 1, right), (front, 3, left), (back, 1, right), (back, 3, left)] { p.tab(wall, side: side, on: on, wide, 0.48, 0.6, inset: 0.6 + t / 2) }
        // a flap in the middle of the front keeps it shut
        let l = p.piece.side(front, 2), k = min(l * 0.4, 60), deep = min(low * 0.6, 16)
        let g = p.piece.add(front, side: 2, tongue(l, deep, (l - k) / 2), fold: Shell.fold(p.space[front], p.space[1], at: q[1]), 0.72, 0.82, .tuck, layer: 1)
        p.piece.panels[g].held = (20, 0.82, 1)
        return p.piece
    }

    /// A scoop for fries: low in front, round at the back.
    static func fries(_ s: BoxSpec) -> Piece {
        let t = s.stock.mm, a = s.w / 2 + 1.5 * t, b = s.d / 2 + t / 2, A = a + s.lid, B = b + s.lid * 0.5, h = s.h + t / 2, k = 0.62
        let P = [V3(-a, -b, 0), V3(a, -b, 0), V3(a, b, 0), V3(-a, b, 0)], R = [V3(-A, -B, h), V3(A, -B, h), V3(A, B, h), V3(-A, B, h)]
        func edge(_ i: Int, _ u: Double) -> V3 { between(P[i], R[i], u) }
        var p = Shell("box", root: P)
        let n = 16, dip = min(0.24, s.w / s.h * 0.34), rise = min(0.2, s.w / s.h * 0.24)
        let front = p.wall(0, side: 0, [P[1], P[0], edge(0, k)] + (1..<n).map { let u = Double($0) / Double(n), v = k - dip * sin(.pi * u); return between(edge(0, v), edge(1, v), u) } + [edge(1, k)], 0.08, 0.46)
        let back = p.wall(0, side: 2, [P[3], P[2], R[2]] + (1..<n).map { let u = Double($0) / Double(n), v = 1 + rise * sin(.pi * u); return between(edge(2, v), edge(3, v), u) } + [R[3]], 0.08, 0.46)
        let right = p.wall(0, side: 1, [P[2], P[1], edge(1, k), R[2]], 0.55, 1, trim: t * 0.5), left = p.wall(0, side: 3, [P[0], P[3], R[3], edge(0, k)], 0.55, 1, trim: t * 0.5)
        let wide = min(tabWidth(h, b * 2), b * 0.9)
        p.tab(front, side: 1, on: left, wide, 0.22, 0.44, inset: 0.8 + t / 2); p.tab(front, side: p.space[front].count - 1, on: right, wide, 0.22, 0.44, inset: 0.8 + t / 2)
        p.tab(back, side: 1, on: right, wide, 0.22, 0.44, inset: 0.8 + t / 2); p.tab(back, side: p.space[back].count - 1, on: left, wide, 0.22, 0.44, inset: 0.8 + t / 2)
        return p.piece
    }

    /// Half a sandwich: a right-angled wedge with a slanting front.
    static func sandwich(_ s: BoxSpec) -> Piece {
        let t = s.stock.mm, a = s.w / 2 + 2.5 * t, b = s.d / 2 + t, h = s.h + t
        let P = [V3(-a, -b, 0), V3(a, -b, 0), V3(a, b, 0), V3(-a, b, 0)], K2 = V3(a, b, h), K3 = V3(-a, b, h)
        var p = Shell("box", root: P)
        let back = p.wall(0, side: 2, [P[3], P[2], K2, K3], 0.08, 0.34)
        let right = p.wall(0, side: 1, [P[2], P[1], K2], 0.34, 0.6, trim: t * 0.5), left = p.wall(0, side: 3, [P[0], P[3], K3], 0.34, 0.6, trim: t * 0.5)
        let slant = (4 * b * b + h * h).squareRoot(), w = 2 * a
        let front = p.wall(0, side: 0, [P[1], P[0], K3, K2], 0.72, 1, trim: t * 0.6, holes: pane(s.window, V2(w / 2, slant * 0.5), w * 0.62, slant * 0.56))
        let wide = min(tabWidth(h, b * 2), b * 0.8)
        p.tab(back, side: 1, on: right, wide, 0.16, 0.33, inset: 0.6 + t / 2); p.tab(back, side: 3, on: left, wide, 0.16, 0.33, inset: 0.6 + t / 2)
        // flaps along the slanting front slip in behind the ends, one more behind the back
        let f = clamp(min(s.w, s.h) * 0.2, 7, 14)
        for (side, on) in [(1, left), (3, right)] { p.tab(front, side: side, on: on, f, 0.62, 0.74, .tuck, layer: 2, inset: slant * 0.1, held: (16, 0.74, 1)) }
        p.tab(front, side: 2, on: back, f * 1.2, 0.62, 0.76, .tuck, inset: 1 + 1.4 * t, held: (32, 0.74, 1))
        return p.piece
    }

    /// A round cup with a bottom, wider at the top or not.
    static func cup(_ s: BoxSpec) -> [Piece] {
        let t = s.stock.mm, teeth = clamp(s.w * 0.1, 5, 9), lean = atan2((s.w - s.d) / 2, s.h)
        var wall = cone("wall", s.w, s.d, s.h, t, 0.05, 0.46, teeth: teeth, teethFrom: 0.5, teethTo: 0.64), bottom = Piece("bottom")
        for i in wall.panels.indices where wall.panels[i].part == .glue && wall.panels[i].layer == 0 { wall.panels[i].angle = 90 + lean * 180 / .pi }
        wall.room = max(s.w, s.d) * 1.15 + 2 * teeth
        bottom.root(Poly.arc(V2(0, 0), (s.w - 0.6 - t * 0.4) / 2, 0, 2 * .pi, steps: 72).dropLast())
        bottom.place = Place(at: V3(0, 0, 0.8 + t), from: 0.7, to: 1, lift: s.h + 8, drop: 0.45)
        return [wall, bottom]
    }

    // MARK: Roofs that fold in at the sides

    /// The top of a milk carton. The front and the back lean together while the sides are pushed in between them.
    /// `long` is the length of the slope, `ridge` the height of the edge above it.
    static func gabled(_ p: inout Piece, _ back: Int, _ right: Int, _ front: Int, _ left: Int, _ w: Double, _ d: Double, _ t: Double, long L: Double, ridge: [V2], _ holes: [[V2]], drawn: Double, _ a: Double, _ b: Double) {
        // two sheets lie between the front and the back when it is closed
        let apart = Panel.pile * drawn * 1.1, half = d / 2, lie = asin(min(1, (half - apart) / L)), tall = ridge.map(\.y).max()!
        let fall = lie * 180 / .pi, lean = atan2(apart, tall) * 180 / .pi
        for (wall, side) in [(back, 2), (front, 3)] {
            let roof = p.add(wall, side: side, rect(w, L), fold: fall, a, b)
            p.add(roof, side: 2, ridge, fold: lean - fall, a, b, holes: holes)
        }
        // the sides, worked out for every moment: a triangle that is pushed in and one more on either side of it
        let steps = 40, c1 = V3(0, -half, 0), c2 = V3(0, half, 0)
        var one: [(t: Double, angle: Double)] = [], two = one
        for i in 0...steps {
            let k = Double(i) / Double(steps), f = lie * ease(k), y = half - L * sin(f), z = (L * L + y * y + pow(L * cos(f), 2) - half * half) / (2 * L * cos(f))
            let P = V3(-max(0, L * L - z * z).squareRoot(), 0, z), e = V3(0, -y, L * cos(f))
            one.append((mix(a, b, k), atan2(-P.x, P.z) * 180 / .pi))
            let n = Shell.normal([c1, c2, P]), m = Shell.normal([c1, P, e]) // both as somebody outside sees them
            two.append((mix(a, b, k), i == 0 ? 0 : -atan2(n.cross(m).length, n.dot(m)) * 180 / .pi))
        }
        for (wall, side) in [(right, 3), (left, 1)] {
            let l = p.side(wall, side), inset = (d - l) / 2, x = p.add(wall, side: side, [V2(-inset, 0), V2(l + inset, 0), V2(l / 2, L)], fold: 0, a, b, .flap)
            p.panels[x].track = one
            let q = p.panels[x], u = (q.poly[1] - q.poly[0]).unit, up = u.left, o = q.poly[0]
            for (from, x0) in [(0, 0.0), (1, d)] {
                let foot = q.poly[from], tip = q.poly[2], corner = o + u * x0 + up * L
                let g = p.hang(x, [foot, tip, corner], on: (foot, tip), fold: 0, a, b, .flap, layer: -1)
                p.panels[g].track = two
                // it is one sheet with the slope next to it, unless the box is open there
                if wall == right || x0 > 0 { p.joins.append((foot, corner)); p.creases.append((foot, corner)) }
            }
        }
    }

    static func milk(_ s: BoxSpec) -> Piece {
        let t = s.stock.mm, w = s.w + t, d = min(s.d, s.w) + 3 * t, tall = clamp(d * 0.2, 10, 18), r = clamp(w * 0.03, 1.5, 3)
        return gable(s, w, d, long: d * 0.5 / cos(rad(48)), ridge: rect(w, tall, 0.4), holes: w > 40 ? [Array(Poly.arc(V2(w / 2, tall / 2), r, 0, 2 * .pi, steps: 20).dropLast())] : [])
    }
    static func carry(_ s: BoxSpec) -> Piece {
        let t = s.stock.mm, w = s.w + t, d = min(s.d, s.w) + 3 * t, tall = clamp(w * 0.28, 30, 44), hand = min(w * 0.5, 80), c = min(14, w * 0.12), high = min(20, tall * 0.5)
        let ridge = [V2(0.4, 0), V2(w - 0.4, 0)] + Poly.arc(V2(w - 0.4 - c, tall - c), c, 0, .pi / 2, steps: 8) + Poly.arc(V2(0.4 + c, tall - c), c, .pi / 2, .pi, steps: 8)
        return gable(s, w, d, long: d * 0.5 / cos(rad(38)), ridge: ridge, holes: [soft(V2(w / 2, tall * 0.5), hand, high, high / 2 - 0.01)])
    }
    private static func gable(_ s: BoxSpec, _ w: Double, _ d: Double, long: Double, ridge: [V2], holes: [[V2]]) -> Piece {
        var p = Piece("box")
        let t = s.stock.mm, h = s.h + 3.5 * t, i = 0.3 + t * 0.6
        let back = p.root([V2(-w / 2, 0), V2(w / 2, 0), V2(w / 2, h), V2(-w / 2, h)])
        let right = p.add(back, side: 1, rect(h, d), fold: 90, 0.12, 0.27), front = p.add(right, side: 2, rect(h, w), fold: 90, 0.2, 0.36), left = p.add(back, side: 3, rect(h, d), fold: 90, 0.05, 0.2)
        p.add(left, side: 2, tab(h, min(tabWidth(w, d * 2), w * 0.4), 0.8 + t, slant: 0.6), fold: 90, 0.04, 0.16, .glue, layer: 1)
        glued(&p, back: back, right: right, front: front, left: left, w, d, min(d * 0.85, w * 0.45, h * 0.45), i, 0.45, 0.66)
        gabled(&p, back, right, front, left, w, d, t, long: long, ridge: ridge, holes, drawn: s.stock.drawn, 0.77, 1)
        p.stand = 90; p.over = [0.37...0.45, 0.67...0.76]
        return p
    }

    // MARK: Parties

    /// A tube with six sides whose ends are drawn together and spread out again.
    static func cracker(_ s: BoxSpec) -> Piece {
        var p = Piece("box")
        let t = s.stock.mm, apothem = s.w / 2 + 1.2 * t, l = apothem * 2 * tan(.pi / 6), L = s.h, thin = 0.34, inn = 52.0, out = 36.0
        let neck = apothem * (1 - thin) / sin(rad(inn)), flare = apothem * (0.92 - thin) / sin(rad(out)), sn = l * thin, sf = l * 0.92
        let root = p.root(center(L, l))
        var walls = [root], last = root
        for k in 0..<3 { let a = 0.1 + 0.09 * Double(2 - k); last = p.add(last, side: 2, rect(L, l), fold: 60, a, a + 0.24); walls.append(last) }
        last = root
        for k in 0..<2 { let a = 0.06 + 0.09 * Double(1 - k); last = p.add(last, side: k == 0 ? 0 : 2, rect(L, l - (k == 1 ? 0.3 : 0)), fold: 60, a, a + 0.24); walls.append(last) }
        p.add(last, side: 2, tab(L, min(l * 0.5, 11), 0.8 + t, slant: 0.5), fold: 60, 0.04, 0.2, .glue, layer: 1)
        for w in walls { for e in [1, 3] {
            let m = p.side(w, e), a = p.add(w, side: e, [V2(0.15, 0), V2(m - 0.15, 0), V2(m / 2 + sn / 2, neck), V2(m / 2 - sn / 2, neck)], fold: inn, 0.62, 1, .flap)
            p.add(a, side: 2, [V2(0, 0), V2(sn, 0), V2(sn / 2 + sf / 2, flare), V2(sn / 2 - sf / 2, flare)], fold: -(inn + out), 0.62, 1, .flap)
        } }
        return p
    }

    /// A house with a roof that opens.
    static func house(_ s: BoxSpec) -> Piece {
        let t = s.stock.mm, a = s.w / 2 + 1.5 * t + 0.1, b = s.d / 2 + t / 2 + 0.1, h = s.h + t / 2 + 0.3, H = h + max(s.lid, s.w * 0.2)
        let P = [V3(-a, -b, 0), V3(a, -b, 0), V3(a, b, 0), V3(-a, b, 0)], E = P.map { V3($0.x, $0.y, h) }, G0 = V3(0, -b, H), G1 = V3(0, b, H)
        var p = Shell("box", root: P)
        let w = 2 * a, room = min(w * 0.5, h * 0.62)
        let front = p.wall(0, side: 0, [P[1], P[0], E[0], G0, E[1]], 0.06, 0.24, holes: pane(s.window, V2(w / 2, h * 0.56), room, room)), back = p.wall(0, side: 2, [P[3], P[2], E[2], G1, E[3]], 0.06, 0.24)
        let right = p.wall(0, side: 1, [P[2], P[1], E[1], E[2]], 0.24, 0.42, trim: t * 0.5), left = p.wall(0, side: 3, [P[0], P[3], E[3], E[0]], 0.24, 0.42, trim: t * 0.5)
        // the roof stands out a little at both ends
        let far = V3(0, clamp(s.d * 0.06, 2, 6), 0), slope = (H - h) / a
        func roof(_ x: Double) -> [V3] { // from the back to the front along the wall, seen from inside when x > 0
            let step = V3(-x, 0, a * slope).unit * (1 + t), e1 = V3(x, t * 0.5 - b, h), e2 = V3(x, b - t * 0.5, h), o = V3(0, far.y + t * 0.5, 0)
            return x > 0 ? [e2, e1, e1 + step, e1 + step - o, G0 - far, G1 + far, e2 + step + o, e2 + step] : [e1, e2, e2 + step, e2 + step + o, G1 + far, G0 - far, e1 + step - o, e1 + step]
        }
        let first = p.wall(left, side: 2, roof(-a), 0.46, 0.66), second = p.wall(right, side: 2, roof(a), 0.76, 1)
        let high = clamp(s.w * 0.12, 6, 12)
        for (wall, l, r) in [(front, 1, 4), (back, 4, 1)] {
            p.tab(wall, side: l, on: left, high, 0.1, 0.23, inset: 0.6 + t / 2); p.tab(wall, side: r, on: right, high, 0.1, 0.23, inset: 0.6 + t / 2)
            // only one half of the roof is glued down
            let g = l == 1 ? 2 : 3, long = p.piece.side(wall, g)
            let shape = tab(long, min(high, long * 0.3), 2 + t, slant: 1.4)
            p.piece.add(wall, side: g, shape, fold: Shell.fold(p.space[wall], p.space[first], at: p.space[wall][g]), 0.34, 0.45, .glue, layer: 1)
        }
        let long = p.piece.side(second, 4), g = p.piece.add(second, side: 4, tongue(long, min(high * 1.2, a * 0.5), far.y + 2 * t + 1), fold: Shell.fold(p.space[second], p.space[first], at: G0), 0.68, 0.77, .tuck, layer: 2)
        p.piece.panels[g].held = (24, 0.76, 1)
        return p.piece
    }

    /// Four walls with panes and a pointed roof, open below for a small electric light.
    static func lantern(_ s: BoxSpec) -> Piece {
        let t = s.stock.mm, a = s.w / 2 + t, h = s.h, H = h + s.lid
        let P = [V3(-a, -a, 0), V3(a, -a, 0), V3(a, a, 0), V3(-a, a, 0)], K = P.map { V3($0.x, $0.y, h) }, top = V3(0, 0, H), w = 2 * a
        let rim = max(7, w * 0.15), bar = max(3.5, w * 0.06), pw = (w - 2 * rim - bar) / 2, ph = (h - 2 * rim - bar) / 2
        func panes(_ along: Bool) -> [[V2]] { // `along`: the walls whose first side stands upright
            guard pw > 3, ph > 3 else { return [] }
            var all: [[V2]] = []
            for i in [-1.0, 1] { for j in [-1.0, 1] {
                let c = V2(w / 2 + i * (pw + bar) / 2, h / 2 + j * (ph + bar) / 2), r = soft(c, pw, ph, min(pw, ph) * 0.12)
                all.append(along ? r.map { V2(h - $0.y, $0.x) } : r)
            } }
            return all
        }
        var p = Shell("box", root: [P[3], P[2], K[2], K[3]])
        p.piece.panels[0].holes = panes(false).map { $0.map { V2($0.x - w / 2, $0.y - h / 2) } }
        let right = p.wall(0, side: 1, [K[2], P[2], P[1], K[1]], 0.14, 0.32, holes: panes(true)), front = p.wall(right, side: 2, [K[1], P[1], P[0], K[0]], 0.24, 0.44, holes: panes(true))
        let left = p.wall(0, side: 3, [P[3], K[3], K[0], P[0]], 0.05, 0.24, holes: panes(true))
        p.tab(left, side: 2, on: front, min(rim - 1.5, 13), 0.04, 0.18, inset: 0.8 + t)
        let r = [p.wall(0, side: 2, [K[3], K[2], top], 0.6, 1), p.wall(right, side: 3, [K[2], K[1], top], 0.6, 1), p.wall(front, side: 3, [K[1], K[0], top], 0.6, 1), p.wall(left, side: 1, [K[0], K[3], top], 0.6, 1)]
        let high = clamp(w * 0.13, 6, 11)
        // every face of the roof has a tab for the one before it
        for i in 0..<4 { let me = r[i], q = p.space[me]; let side = q.indices.first { (q[$0] - top).length < 1e-6 }!; let foot = q[(side + 1) % 3]
            let on = r.first { $0 != me && p.space[$0].contains { ($0 - foot).length < 1e-6 } }!
            p.tab(me, side: side, on: on, high, 0.03, 0.15, inset: 1, held: (16, 0.6, 1)) }
        // the edge below is turned in, so that it stands firmly
        for (wall, side) in [(0, 0), (right, 1), (front, 1), (left, 3)] { p.piece.add(wall, side: side, tab(w, min(8, w * 0.14), 0.6 + t, slant: 1.05), fold: 90, 0.46, 0.56, .flap) }
        return p.piece
    }

    /// A tray with a handle that is glued to the outside of its sides.
    static func basket(_ s: BoxSpec) -> [Piece] {
        let t = s.stock.mm, w = s.w + 3 * t, d = s.d + t, h = s.h + t / 2, r = w / 2 + t + 0.32, glue = min(s.h * 0.6, 30), wide = clamp(s.d * 0.24, 12, 26)
        var p = strap(bow(r, s.lid, foot: V2(r, -glue)), wide, 0.64, 0.78)
        p.place = Place(at: V3(0, 0, h - glue), from: 0.8, to: 1, lift: 14, drop: 0.4)
        return [tray("tray", w, d, h, t, 0.05, 0.6), p]
    }

    /// The line of a handle: legs, and half an ellipse on top of them. `foot` is where it ends on the right.
    static func bow(_ r: Double, _ high: Double, foot: V2) -> [V2] {
        let rise = min(high, r * 1.15), leg = max(0, high - rise), n = 15
        var o = [foot, V2(r, 0)]
        if leg > 0.5 { o.append(V2(r, leg)) }
        for i in 1..<n { let u = Double.pi * Double(i) / Double(n); o.append(V2(r * cos(u), leg + rise * sin(u))) }
        if leg > 0.5 { o.append(V2(-r, leg)) }
        return o + [V2(-r, 0), V2(-foot.x, foot.y)]
    }

    /// A strip that is bent along a line, with glue on both ends. The line runs from the right to the left, up and over.
    static func strap(_ o: [V2], _ wide: Double, _ a: Double, _ b: Double, stand: Double = 180) -> Piece {
        var p = Piece("handle")
        let sides = o.count - 1, mid = sides / 2
        func length(_ i: Int) -> Double { (o[i + 1] - o[i]).length }
        func turn(_ i: Int) -> Double { let u = (o[i] - o[i - 1]).unit, v = (o[i + 1] - o[i]).unit; return atan2(u.cross(v), u.dot(v)) * 180 / .pi }
        func strip(_ x: Double, _ l: Double) -> [V2] { [V2(x, -wide / 2), V2(x + l, -wide / 2), V2(x + l, wide / 2), V2(x, wide / 2)] }
        let root = p.root(strip(-length(mid) / 2, length(mid)))
        var on = root, x = length(mid) / 2
        for i in (mid + 1)..<sides { on = p.hang(on, strip(x, length(i)), on: (V2(x, -wide / 2), V2(x, wide / 2)), fold: turn(i), a, b, i == sides - 1 ? .glue : .face, soft: abs(turn(i)) < 40); x += length(i) }
        on = root; x = -length(mid) / 2
        for i in stride(from: mid - 1, through: 0, by: -1) { x -= length(i); on = p.hang(on, strip(x, length(i)), on: (V2(x + length(i), -wide / 2), V2(x + length(i), wide / 2)), fold: turn(i + 1), a, b, i == 0 ? .glue : .face, soft: abs(turn(i + 1)) < 40) }
        p.stand = stand
        return p
    }
}
