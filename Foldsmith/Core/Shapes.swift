import Foundation

/// Boxes to give away: hearts, stars and other outlines, and boxes with lids that hang on them.
extension Drafter {
    // MARK: Outlines. Each one is drawn `d` further out than the room inside, corners against the clock, the middle of the room at zero.

    /// A square on its tip with a half circle on both upper sides.
    static func heart(_ w: Double, _ d: Double) -> [V2] {
        // side of the square: the lobes reach furthest at the middle of the half circles
        let a = w / (1 + 0.5.squareRoot()), r = a / 2 + d, k = a / 2 * 0.5.squareRoot() // the middles of the lobes lie k to the side and k above the middle of the square
        let tip = V2(0, -a * 0.5.squareRoot() - d * 2.0.squareRoot()), c = V2(k, k)
        // from the straight side to where the lobes meet
        let a0 = -Double.pi / 4, a1 = Double.pi - acos(min(1, k / r)), right = Poly.arc(c, r, a0, a1, steps: 14)
        return [tip] + right + right.dropLast().reversed().map { V2(-$0.x, $0.y) }
    }
    static func oval(_ w: Double, _ h: Double, _ d: Double) -> [V2] {
        // points that lie the same way apart: many where the curve is tight
        let a = w / 2, b = h / 2, n = 36
        var way = [0.0], last = V2(a, 0)
        let fine = 720
        for i in 1...fine { let u = 2 * Double.pi * Double(i) / Double(fine), p = V2(a * cos(u), b * sin(u)); way.append(way[i - 1] + (p - last).length); last = p }
        return (0..<n).map { i in
            let want = way[fine] * (Double(i) + 0.5) / Double(n), k = way.firstIndex { $0 >= want }!, u = 2 * Double.pi * Double(k) / Double(fine)
            return V2(a * cos(u), b * sin(u)) + V2(b * cos(u), a * sin(u)).unit * d
        }
    }
    static func star(_ w: Double, _ n: Int, _ d: Double) -> [V2] {
        let r = w / 2, k = n <= 5 ? 0.54 : n == 6 ? 0.64 : 0.72, m = n * 2
        // a tip at the back, away from whoever looks at it
        return Poly.grown((0..<m).map { let a = Double.pi / 2 + 2 * Double.pi * Double($0) / Double(m), q = $0 % 2 == 0 ? r : r * k; return V2(q * cos(a), q * sin(a)) }, d)
    }
    /// Round petals next to each other.
    static func flower(_ w: Double, _ n: Int, _ d: Double) -> [V2] {
        let half = Double.pi / Double(n), k = 1.12 // how far a petal is rounder than half of the way to the next one
        let c = w / 2 / (1 + k * sin(half)), r0 = c * k * sin(half), r = r0 + d
        // where two petals meet, seen from the middle of one of them
        let reach = half + (Double.pi - acos(min(1, c * sin(half) / r)) - Double.pi / 2)
        var out: [V2] = []
        for i in 0..<n {
            let a = Double.pi / 2 + 2 * half * Double(i), m = V2(c * cos(a), c * sin(a))
            out += Poly.arc(m, r, a - reach, a + reach, steps: 12).dropFirst()
        }
        return out
    }
    static func coffin(_ w: Double, _ l: Double) -> [V2] {
        let y = l * 0.2
        return [V2(-w * 0.22, -l / 2), V2(w * 0.22, -l / 2), V2(w / 2, y), V2(w * 0.29, l / 2), V2(-w * 0.29, l / 2), V2(-w / 2, y)]
    }
    static func cutcorner(_ w: Double, _ l: Double) -> [V2] {
        let c = min(w, l) * 0.2, a = w / 2, b = l / 2
        return [V2(c - a, -b), V2(a - c, -b), V2(a, c - b), V2(a, b - c), V2(a - c, b), V2(c - a, b), V2(-a, b - c), V2(-a, c - b)]
    }

    // MARK: Walls around an outline

    /// One strip that is bent around `o` and closed with a tab, with teeth to glue it to the bottom. `seam` is the corner where it closes. A strip for a lid has its teeth at the top. With `run` it is only the part that goes over so many sides from the seam. `rise`: how much higher it is at every corner.
    static func ring(_ name: String, _ o: [V2], _ h: Double, _ t: Double, seam: Int, teeth: Double, lid: Bool, _ a: Double, _ b: Double, teethFrom: Double, teethTo: Double, run: Int? = nil, rise: ((Int) -> Double)? = nil) -> Piece {
        var p = Piece(name)
        let n = o.count
        func corner(_ i: Int) -> V2 { o[((i % n) + n) % n] }
        func length(_ i: Int) -> Double { (corner(i + 1) - corner(i)).length }
        func turn(_ i: Int) -> Double { let u = (corner(i) - corner(i - 1)).unit, v = (corner(i + 1) - corner(i)).unit; return atan2(u.cross(v), u.dot(v)) * 180 / .pi }
        // sides are counted from the seam; the one half way round stays where it is
        let count = run ?? n, all = (0..<count).map { seam + $0 }, total = all.reduce(0) { $0 + length($1) }, mid = middle(o, seam, count)
        // seen from inside, a wall goes round to the left; a strip for a lid lies the other way up
        let s = lid ? 1.0 : -1.0
        func top(_ i: Int) -> Double { h + (rise?(((i % n) + n) % n) ?? 0) }
        func strip(_ x: Double, _ i: Int) -> [V2] {
            let e = x + s * length(i), a = top(i), b = top(i + 1)
            return [V2(min(x, e), 0), V2(max(x, e), 0), V2(max(x, e), s > 0 ? b : a), V2(min(x, e), s > 0 ? a : b)]
        }
        // teeth lie flat on the bottom, so they may not come closer to the next side than half of the corner
        func slope(_ v: Int) -> Double { let c = turn(v); return c > 1 ? max(0.25, tan(rad(c / 2)) * 1.08 + 0.12) : 0.08 }
        func gap(_ i: Int) -> Double { min(0.4 + t * 0.4, length(i) * 0.06) }
        var far = (0..<n).map { i in min(teeth, length(i) * 1.4, (length(i) - 2 * gap(i)) * 0.8 / (slope(i) + slope(i + 1))) }
        // where the outline is narrow, as at the tip of a moon, they would meet teeth from across
        func lying(_ i: Int) -> [V2] {
            let a = corner(i), b = corner(i + 1), u = (b - a).unit, e = gap(i), h = far[i]
            return [a + u * e, b - u * e, b - u * (e + slope(i + 1) * h) + u.left * h, a + u * (e + slope(i) * h) + u.left * h]
        }
        let whole = far
        var tight = true
        while tight {
            tight = false
            for i in 0..<n { for j in 0..<i where far[i] > 0.8 && far[j] > 0.8 && Poly.overlap(lying(i), lying(j)) { if far[i] > far[j] { far[i] *= 0.85 } else { far[j] *= 0.85 }; tight = true } }
        }
        // one that is left too short to reach the bottom holds nothing
        for i in 0..<n where (run != nil || far[i] < whole[i]) && far[i] < 2.4 + 2.2 * t { far[i] = 0 }
        // teeth on side `i`, whose strip starts at `x`
        func bite(_ panel: Int, _ i: Int, _ x: Double) {
            let l = length(i), k0 = slope(i), k1 = slope(i + 1), e = gap(i), deep = far[((i % n) + n) % n]
            guard deep > 0.8, l - 2 * e > (run == nil ? 1.5 : 2.5) else { return } // nobody can fold a smaller one
            let q = [V2(x + s * e, 0), V2(x + s * (e + k0 * deep), -deep), V2(x + s * (l - e - k1 * deep), -deep), V2(x + s * (l - e), 0)]
            p.hang(panel, q, on: (q[0], q[3]), fold: 90, teethFrom, teethTo, .glue)
        }
        let l0 = length(all[mid])
        let root = p.root(strip(-s * l0 / 2, all[mid]))
        var left = root, right = root, x0 = -s * l0 / 2, x1 = s * l0 / 2, strips = [(root, all[mid], x0)]
        for k in (mid + 1)..<count {
            let i = all[k], c = turn(i)
            left = p.hang(left, strip(x1, i), on: (V2(x1, 0), V2(x1, top(i))), fold: c, a, b, soft: abs(c) < 24)
            strips.append((left, i, x1)); x1 += s * length(i)
        }
        for k in stride(from: mid - 1, through: 0, by: -1) {
            let i = all[k], c = turn(i + 1)
            x0 -= s * length(i)
            right = p.hang(right, strip(x0, i), on: (V2(x0 + s * length(i), 0), V2(x0 + s * length(i), top(i + 1))), fold: c, a, b, soft: abs(c) < 24)
            strips.append((right, i, x0))
        }
        // the tab goes on around the corner, behind the first sides
        var room = clamp(total * 0.03, 6, 11), at = x1, on = left, i = seam + count, first = true
        let trim = min(1.5, h * 0.05)
        while room > 1.2 {
            let l = length(i), c = turn(i), w = min(room, l), end = room - w < 1.2 || l > room, e = at + s * w, d = first ? trim * 0.4 : trim
            let q = [V2(at, d), V2(e, end ? min(h * 0.25, trim + w * 0.5) : trim), V2(e, h - (end ? min(h * 0.25, trim + w * 0.5) : trim)), V2(at, h - d)]
            on = p.hang(on, q, on: (q[0], q[3]), fold: c, a, b, .glue, layer: 1, soft: abs(c) < 24)
            room -= w; at = e; i += 1; first = false
            if end { break }
        }
        for (panel, i, x) in strips { bite(panel, i, x) }
        let u = corner(all[mid] + 1) - corner(all[mid]), way0 = atan2(u.y, u.x) * 180 / .pi
        p.stand = lid ? -90 : 90
        p.spin = lid ? way0 : way0 - 180
        while p.spin > 180 { p.spin -= 360 }; while p.spin < -180 { p.spin += 360 }
        let box = Box2(o)!
        p.room = max(max(max(box.w, box.h) * 1.1, total * 0.4) + 2 * teeth, p.swept(to: teethTo) + 4)
        return p
    }

    /// Which of the sides from the seam on lies in the middle of the strip.
    private static func middle(_ o: [V2], _ seam: Int, _ count: Int) -> Int {
        let l = (0..<count).map { k -> Double in let i = ((seam + k) % o.count + o.count) % o.count; return (o[(i + 1) % o.count] - o[i]).length }, half = l.reduce(0, +) / 2
        var way = 0.0, mid = 0
        for (k, x) in l.enumerated() { if way + x / 2 <= half { mid = k }; way += x }
        return mid
    }

    /// The longest strip that fits on a sheet of A4 or Letter and on a mat of 12 inches.
    static let sheet = 255.0

    /// A wall around `o` in as many strips as it takes for each of them to fit on a sheet, all about as long as each other. The gray end of every one goes behind the next.
    /// `at` says where the middle of what each of them covers ends up, in the measures of the outline.
    static func rings(_ name: String, _ o: [V2], _ h: Double, _ t: Double, seam: Int, teeth: Double, lid: Bool, _ a: Double, _ b: Double, teethFrom: Double, teethTo: Double, rise: ((Int) -> Double)? = nil) -> (pieces: [Piece], at: [V2]) {
        let n = o.count, l = (0..<n).map { (o[($0 + 1) % n] - o[$0]).length }, total = l.reduce(0, +), tab = 11.0
        var runs = [(seam, n)]
        if total + tab > sheet {
            let most = sheet - tab // a side that is longer than that is a strip of its own
            var m = Int((total / most).rounded(.up)), best = Double.infinity
            while best == .infinity {
                for s in 0..<n { for j in 0...10 {
                    let cap = mix(total / Double(m), most, Double(j) / 10) + 1e-6
                    var cut = [(s, 0)], long = 0.0
                    for k in 0..<n {
                        let x = l[(s + k) % n]
                        if long > 0, long + x > cap { cut.append(((s + k) % n, 0)); long = 0 }
                        long += x; cut[cut.count - 1].1 += 1
                    }
                    guard cut.count <= m else { continue }
                    // better where the next side is long enough for the tab
                    let bad = cap + cut.reduce(0) { $0 + max(0, tab + 2 - l[$1.0]) * 3 }
                    if bad < best { best = bad; runs = cut }
                    break
                } }
                m += 1
            }
        }
        var pieces: [Piece] = [], at: [V2] = []
        for r in runs {
            var p = ring(name, o, h, t, seam: r.0, teeth: teeth, lid: lid, a, b, teethFrom: teethFrom, teethTo: teethTo, run: r.1, rise: rise)
            p.place = Place(from: 0, to: 0.001)
            let end = Rig([p]).panels(at: 1)[0].map { $0.map { V2($0.x, $0.y) } }, i = (r.0 + middle(o, r.0, r.1)) % n
            at.append((o[i] + o[(i + 1) % n]) * 0.5 + Box2(end.flatMap { $0 })!.center - Box2(end[0])!.center)
            pieces.append(p)
        }
        // the first one stays where it is and the others come to it, so nothing else may lie there
        if runs.count > 1 { pieces[0].room = max(pieces[0].room, 2 * o.map { max(abs($0.x - at[0].x), abs($0.y - at[0].y)) }.max()! + 2 * teeth + 10) }
        return (pieces, at)
    }

    /// Strips of a ring look alike once they are cut out, so their gray ends say which one comes next.
    static func numbered(_ p: [Piece], from: Int = 1) -> [Piece] {
        guard p.count > 1 else { return p }
        return p.enumerated().map { k, q in
            var q = q
            if let end = Box2(q.panels.filter { $0.part == .glue && $0.layer > 0 }.flatMap(\.poly)) { q.note = ("\(from + k) > \(from + (k + 1) % p.count)", end.center) }
            return q
        }
    }

    /// How far out the wall of a lid stands: the gray ends lie around bends between it and the wall of the box.
    static func reach(_ t: Double) -> Double { max(1.5 * t + clearance(t) / 2 + 0.5, 2.9 * t + 0.63) }

    /// A box of any outline with a lid, like the one below, with walls that fit on a sheet.
    static func shaped(_ s: BoxSpec, _ o: (Double) -> [V2]) -> [Piece] {
        let t = s.stock.mm, lidH = min(s.lid, s.h), teeth = clamp(min(s.w, s.d > 0 ? s.d : s.w) * 0.08, 5, 9) + max(0, t - 0.5)
        let far = reach(t), floor = o(-0.3 - t * 0.2), cover = o(far + t / 2 + s.stock.drawn)
        let walls = rings("wall", o(t / 2), s.h, t, seam: 0, teeth: teeth, lid: false, 0.04, 0.26, teethFrom: 0.28, teethTo: 0.36), rims = rings("rim", o(far), lidH, t, seam: 0, teeth: teeth, lid: true, 0.04, 0.26, teethFrom: 0.28, teethTo: 0.36)
        func at(_ p: V2, _ z: Double) -> V3 { V3(p.x - walls.at[0].x, p.y - walls.at[0].y, z) }
        func joined(_ k: Int, _ n: Int, _ z: Double, _ p: V2, _ high: Double, on: Int?) -> Place {
            let one = 0.15 / Double(max(1, n - 1)), a = 0.38 + one * Double(k - 1)
            return Place(at: at(p, z), from: a, to: a + one, lift: high + 12, drop: 0.5, on: on)
        }
        var out = numbered(walls.pieces)
        for k in out.indices.dropFirst() { out[k].place = joined(k, out.count, 0, walls.at[k], s.h, on: nil) }
        var bottom = Piece("bottom")
        bottom.root(floor)
        bottom.place = Place(at: at(Box2(floor)!.center, 0.8 + t), from: 0.55, to: 0.72, lift: s.h + 8, drop: 0.45)
        out.append(bottom)
        let first = out.count, z = s.h + t + 0.8 - lidH
        for (k, p) in numbered(rims.pieces, from: walls.pieces.count + 1).enumerated() {
            var p = p
            p.place = k == 0 ? Place(at: at(rims.at[0], z), from: 0.74, to: 1, lift: lidH + 8, drop: 0.32) : joined(k, rims.pieces.count, z, rims.at[k], lidH, on: first)
            out.append(p)
        }
        var top = Piece("top")
        top.root(Poly.mirrored(cover)) // it is turned over on its way
        top.place = Place(at: at(Box2(cover)!.center, s.h + t + 0.95 + s.stock.drawn), turnX: 180, from: 0.55, to: 0.72, lift: max(lidH + 8, s.w * 0.55), drop: 0.45, on: first)
        return out + [top]
    }

    /// A box of any outline with a lid: two strips with teeth, a bottom and a top.
    static func outlined(_ s: BoxSpec, seam: Int, _ o: (Double) -> [V2]) -> [Piece] {
        let t = s.stock.mm, gap = clearance(t), lidH = min(s.lid, s.h), teeth = clamp(min(s.w, s.d > 0 ? s.d : s.w) * 0.08, 5, 9) + max(0, t - 0.5)
        let far = max(1.5 * t + gap / 2 + 0.35, 2.9 * t + 0.48), inside = o(t / 2), over = o(far), c0 = Box2(inside)!.center
        func flat(_ name: String, _ p: [V2]) -> Piece { var q = Piece(name); q.root(p); return q }
        func away(_ p: [V2]) -> V2 { Box2(p)!.center - c0 }
        var wall = ring("wall", inside, s.h, t, seam: seam, teeth: teeth, lid: false, 0.05, 0.36, teethFrom: 0.38, teethTo: 0.48)
        let floor = o(-0.3 - t * 0.2)
        var bottom = flat("bottom", floor)
        bottom.place = Place(at: V3(away(floor).x, away(floor).y, 0.8 + t), from: 0.5, to: 0.7, lift: s.h + 8, drop: 0.45)
        var rim = ring("rim", over, lidH, t, seam: seam, teeth: teeth, lid: true, 0.05, 0.36, teethFrom: 0.38, teethTo: 0.48)
        let cover = o(far + t / 2 + s.stock.drawn), top0 = Poly.mirrored(cover) // it is turned over on its way
        var top = flat("top", top0)
        rim.place = Place(at: V3(away(over).x, away(over).y, s.h + t + 0.8 - lidH), from: 0.72, to: 1, lift: lidH + 8, drop: 0.32)
        top.place = Place(at: V3(away(cover).x, away(cover).y, s.h + t + 0.95 + s.stock.drawn), turnX: 180, from: 0.5, to: 0.7, lift: max(lidH + 8, s.w * 0.55), drop: 0.45, on: 2)
        wall.place = Place(from: 0, to: 0.001)
        return [wall, bottom, rim, top]
    }

    // MARK: Trays with corners

    /// A tray over any outline without inward corners.
    static func tub(_ name: String, _ o: [V2], _ h: Double, _ t: Double, _ a: Double, _ b: Double) -> Piece {
        var p = Piece(name)
        let r = p.root(o), n = o.count
        for i in 0..<n {
            let l = p.side(r, i), before = p.side(r, (i + n - 1) % n)
            let u = (o[i] - o[(i + n - 1) % n]).unit, v = (o[(i + 1) % n] - o[i]).unit, turn = acos(clamp(u.dot(v), -1, 1)) * 180 / .pi
            let wall = p.add(r, side: i, rect(l, h), fold: 90, at(0.1, a, b), at(0.8, a, b))
            p.add(wall, side: 1, wedgeTab(h, min(tabWidth(h, before * 2), before * 0.5), wedge: turn, 0.4 + t / 2), fold: turn, at(0.05, a, b), at(0.5, a, b), .glue, layer: 1)
        }
        return p
    }
    /// A tub and a lid of the same outline.
    static func covered(_ s: BoxSpec, _ o: [V2]) -> [Piece] {
        let t = s.stock.mm, gap = clearance(t), lidH = min(s.lid, s.h + t), base = Poly.grown(o, 1.5 * t), over = Poly.grown(o, 3.6 * t + gap * 0.6), c = Box2(base)!.center
        var lid = tub("lid", Poly.mirrored(over), lidH + t / 2, t, 0.05, 0.6)
        lid.place = Place(at: V3(Box2(over)!.center.x - c.x, Box2(over)!.center.y - c.y, s.h + 1.5 * t - lidH + 0.4), turnX: 180, from: 0.61, to: 1, lift: lidH + 8, drop: 0.32)
        return [tub("base", base, s.h + t / 2, t, 0.05, 0.6), lid]
    }

    // MARK: Boxes with a lid that stays on

    /// A box whose lid hangs on the back and goes over the outside of the walls.
    static func hinged(_ s: BoxSpec) -> Piece {
        let t = s.stock.mm, gap = clearance(t), a = (s.w + 3 * t) / 2, b = (s.d + t) / 2, h = s.h + t / 2, hl = min(s.lid, s.h)
        var p = Shell.tray("box", a, b, a, b, h, t, 0.05, 0.42, back: t * 0.4)
        let A = a + 2 * t + gap / 2 + 0.2, y = -b - t - gap / 2, z = h + t * 0.4, g = 0.8 + t * 0.6
        let top = [V3(-a, b, z), V3(a, b, z), V3(a, b - g, z), V3(A, b - g, z), V3(A, y, z), V3(-A, y, z), V3(-A, b - g, z), V3(-a, b - g, z)]
        let w = A * 2, d = b - y
        let l = p.wall(3, side: 2, top, 0.76, 1, angle: 90, holes: pane(s.window, V2(a, d / 2 + g * 0.3), w * 0.62, d * 0.62))
        let front = p.wall(l, side: 4, [V3(-A, y, z), V3(A, y, z), V3(A, y, z - hl), V3(-A, y, z - hl)], 0.44, 0.58)
        let right = p.wall(l, side: 3, [V3(A, y, z), V3(A, b - g, z), V3(A, b - g, z - hl), V3(A, y, z - hl)], 0.56, 0.72, trim: t * 0.4)
        let left = p.wall(l, side: 5, [V3(-A, b - g, z), V3(-A, y, z), V3(-A, y, z - hl), V3(-A, b - g, z - hl)], 0.56, 0.72, trim: t * 0.4)
        let high = min(tabWidth(hl, d), d * 0.4)
        p.tab(front, side: 1, on: right, high, 0.46, 0.57, inset: 0.4 + t / 2)
        p.tab(front, side: 3, on: left, high, 0.46, 0.57, inset: 0.4 + t / 2)
        return p.piece
    }

    /// The box of a bakery: the lid has flaps that slip inside, and a window.
    static func cakebox(_ s: BoxSpec) -> Piece {
        let t = s.stock.mm, a = (s.w + 4.2 * t + 1) / 2, b = (s.d + 2 * t + 0.3) / 2, h = s.h + t * 1.5
        var p = Shell.tray("box", a, b, a, b, h - t * 0.4, t, 0.05, 0.6, back: t * 0.4)
        let i = 0.5 + 1.6 * t, far = 2 * b - t - 0.3, w = 2 * (a - i)
        let lid = p.piece.add(3, side: 2, rect(2 * a, far, i), fold: 90, 0.76, 1, holes: pane(s.window, V2(a, far * 0.5), w * 0.7, far * 0.66))
        let reach = far - 1.2, deep = min(h * 0.6, h - t - 2, reach * 0.6, 45), ease = min(deep * 0.16, far * 0.3)
        // cut along the circle its far end swings on, so that it passes the front
        let shape = [V2(t + 1, 0), V2(reach, 0)] + (1...8).map { let v = deep * Double($0) / 8; return V2((reach * reach - v * v).squareRoot(), v) } + [V2(t + 1 + ease, deep)]
        for e in [1, 3] {
            let q = p.piece.add(lid, side: e, e == 3 ? shape : shape.reversed().map { V2(far - $0.x, $0.y) }, fold: 90, 0.68, 0.77, .flap, layer: 1)
            p.piece.panels[q].held = (min(9, asin(min(1, 9 / deep)) * 180 / .pi), 0.74, 0.96)
        }
        let lip = min(max(8, min(h - 2 * t - 1, far * 0.3)), 34), q = p.piece.add(lid, side: 2, tongue(w, lip, 1 + lip * 0.06), fold: 90, 0.7, 0.86, .tuck, layer: 1.5)
        p.piece.panels[q].held = (hold(lip, far), 0.75, 1)
        return p.piece
    }

    /// Bound like a book: a cover with a spine, and a tray glued to its back.
    static func book(_ s: BoxSpec) -> [Piece] {
        let t = s.stock.mm, w = s.w + 3 * t, d = s.d + t, h = s.h + t / 2, over = clamp(min(w, d) * 0.025, 2, 4)
        // from the spine to the front edge: the tray, and a little more
        let W = w + t + over + 0.6 + t / 2, D = d + t + 2 * over, spine = h + 2.1 * t + 0.9
        var cover = Piece("cover")
        let r = cover.root(center(W, D)), back = cover.add(r, side: 3, rect(D, spine), fold: 90, 0.72, 0.84)
        cover.add(back, side: 2, rect(D, W), fold: 90, 0.8, 1)
        var box = tray("tray", w, d, h, t, 0.05, 0.44)
        // it stands against the spine
        box.place = Place(at: V3(-W / 2 + t / 2 + 0.6 + (w + t) / 2, 0, t + 0.4), from: 0.46, to: 0.7, lift: 26, drop: 0.35, on: 0)
        return [cover, box]
    }

    /// Base and lid are the same size and meet; a collar inside the base holds the lid.
    static func shoulder(_ s: BoxSpec) -> [Piece] {
        let t = s.stock.mm, gap = clearance(t) * 0.7, lidH = min(s.lid, s.h - 8), low = s.h - lidH
        // the collar: four walls and a tab, which makes the front thicker
        let nw = s.w + t, nd = s.d + 2 * t, w = nw + 5 * t + gap + 0.2, d = nd + 2 * t + gap
        let base = tray("base", w, d, low + 1.5 * t, t, 0.05, 0.42)
        var neck = Piece("neck")
        let h = s.h - 0.6, back = neck.root([V2(-nw / 2, 0), V2(nw / 2, 0), V2(nw / 2, h), V2(-nw / 2, h)])
        let right = neck.add(back, side: 1, rect(h, nd), fold: 90, 0.14, 0.32)
        neck.add(right, side: 2, rect(h, nw), fold: 90, 0.24, 0.42)
        let left = neck.add(back, side: 3, rect(h, nd - 0.3), fold: 90, 0.06, 0.24)
        neck.add(left, side: 2, tab(h, min(tabWidth(nw, nd * 2), nw * 0.4), 0.8 + t, slant: 0.4), fold: 90, 0.05, 0.18, .glue, layer: 1)
        neck.stand = 90; neck.room = (nw + nd) * 1.05
        neck.place = Place(at: V3(0, 0, t + 0.3), from: 0.45, to: 0.7, lift: low + 10, drop: 0.4)
        var lid = tray("lid", w, d, lidH + 1.5 * t, t, 0.05, 0.42)
        lid.place = Place(at: V3(0, 0, low + 2 * t + 0.35), turnX: 180, from: 0.72, to: 1, lift: lidH + 10, drop: 0.36)
        return [base, neck, lid]
    }

    /// A treasure chest: the lid is a vault over two round ends.
    static func chest(_ s: BoxSpec) -> Piece {
        let t = s.stock.mm, gap = clearance(t), a = (s.w + 3 * t) / 2, b = (s.d + t) / 2, h = s.h + t
        var p = Shell.tray("box", a, b, a, b, h, t, 0.05, 0.38)
        let A = a + 2 * t + gap / 2 + 0.2, y = -b - 2 * t - gap / 2 - 0.2, skirt = clamp(s.h * 0.24, 8, 22), n = 7
        let mid = (b + y) / 2, r = (b - y) / 2, rise = s.lid
        // where the vault is bent: at even steps along the curve
        let e = (0...n).map { i -> V2 in let u = Double.pi * Double(i) / Double(n); return V2(mid + r * cos(u), h + rise * sin(u)) }
        func at(_ x: Double, _ v: V2) -> V3 { V3(x, v.x, v.y) }
        let u = (e[1] - e[0]).unit, g = e[0] + u * (1 + t)
        let first = p.wall(3, side: 2, [at(-a, e[0]), at(a, e[0]), at(a, g), at(A, g), at(A, e[1]), at(-A, e[1]), at(-A, g), at(-a, g)], 0.8, 1)
        p.piece.panels[first].held = (-68, 0.36, 1)
        var strips = [first]
        for i in 1..<n { strips.append(p.wall(strips[i - 1], side: i == 1 ? 4 : 2, [at(-A, e[i]), at(A, e[i]), at(A, e[i + 1]), at(-A, e[i + 1])], 0.5, 0.7)) }
        let lip = p.wall(strips[n - 1], side: 2, [at(-A, e[n]), at(A, e[n]), at(A, e[n] - V2(0, skirt)), at(-A, e[n] - V2(0, skirt))], 0.5, 0.7)
        // the ends hang on the strip at the top
        let k = n / 2, low = V2(e[0].x - 2 - t, h - skirt), corner = V2(e[0].x - 2 - t, h + 1)
        var round: [V2] = (0...k).reversed().map { (i: Int) -> V2 in i == 0 ? corner : e[i] }
        round += [low, e[n] - V2(0, skirt)]
        round += (k + 1...n).reversed().map { (i: Int) -> V2 in e[i] }
        // `round` starts at the strip at the top, goes down at the back, along the bottom and up in front
        let end = round.count - 1
        var one: [V3] = [at(A, round[end])], mirrored: [V3] = [at(-A, round[0]), at(-A, round[end])]
        for i in 0..<end { one.append(at(A, round[i])) }
        for i in (1..<end).reversed() { mirrored.append(at(-A, round[i])) }
        let right = p.wall(strips[k], side: 1, one, 0.42, 0.52)
        let left = p.wall(strips[k], side: 3, mirrored, 0.42, 0.52)
        // tabs under every strip it touches, and under the front
        let high = clamp(min(s.d, s.w) * 0.1, 5, 10)
        func tabs(_ end: Int, _ x: Double) {
            let q = p.space[end]
            for side in 1..<q.count {
                let m = (q[side] + q[(side + 1) % q.count]) * 0.5
                for (i, strip) in (strips + [lip]).enumerated() where i != k {
                    let c = i < n ? (e[i] + e[i + 1]) * 0.5 : e[n] - V2(0, skirt / 2)
                    if i > 0, (V2(m.y, m.z) - c).length < 0.5 { p.tab(end, side: side, on: strip, high, 0.4, 0.48, inset: 0.4 + t * 0.4) }
                }
            }
        }
        tabs(right, A); tabs(left, -A)
        return p.piece
    }

    // MARK: Bodies

    /// Two pyramids, base to base. It lies on one of its lower faces.
    static func gem(_ s: BoxSpec) -> Piece {
        let n = max(3, s.count), t = s.stock.mm, l = s.w + t, r = l / 2 / sin(.pi / Double(n)), inr = r * cos(.pi / Double(n)), up = s.h, low = s.lid
        func ring(_ i: Int) -> V3 { let a = 2 * Double.pi * Double(i) / Double(n); return V3(r * cos(a), r * sin(a), 0) }
        func index(_ i: Int) -> Int { ((i % n) + n) % n }
        let top = V3(0, 0, up), tip = V3(0, 0, -low)
        // the lower faces are a fan around the tip, every one with an upper face on its long side
        var p = Shell("box", root: [ring(0), ring(1), tip], right: ring(1) - ring(0)), under = [0: 0], last = 0
        let some = (n - 1) / 2, more = n - 1 - some
        for i in 1...more { last = p.wall(last, side: p.side(last, ring(i), tip), [tip, ring(i), ring(i + 1)], 0.06 + 0.02 * Double(more - i), 0.34 + 0.02 * Double(more - i)); under[i] = last }
        last = 0
        for k in 0..<some { let i = -1 - k; last = p.wall(last, side: p.side(last, ring(i + 1), tip), [ring(i + 1), tip, ring(i)], 0.08 + 0.02 * Double(some - k), 0.36 + 0.02 * Double(some - k)); under[index(i)] = last }
        let slant = (up * up + inr * inr).squareRoot(), hole = clamp(l * 0.03, 1.2, 2.5), inn = Self.eyelet(l, slant, hole)
        let holes = [Array(Poly.arc(V2(l / 2, slant - inn), hole, 0, 2 * .pi, steps: 20).dropLast())]
        let over = (0..<n).map { i in p.wall(under[i]!, side: p.side(under[i]!, ring(i), ring(i + 1)), [ring(i + 1), ring(i), top], 0.5, 0.97, holes: holes) }
        // the seam of the lower half
        let a = under[more]!
        p.tab(a, side: p.side(a, ring(more + 1), tip), on: under[index(more + 1)]!, min(l * 0.24, 12), 0.05, 0.2, inset: 1)
        // the upper half is held by a ribbon, so that it can be opened: loose tabs that stop short of the holes
        let edge = (r * r + up * up).squareRoot(), point = 2 * atan2(l / 2, slant), base = atan2(slant, l / 2), foot = atan2((low * low + inr * inr).squareRoot(), l / 2)
        let spare = (2 * Double.pi - 2 * foot - 2 * base) * 180 / .pi // between two upper faces on the template
        let stop = min(edge * 0.6, inn + hole + 1.5), wide = edge - 2 - stop
        let k = max(1.1 / tan(base), 1 / tan(rad(clamp(spare - 6, 12, 75)))), m = max(1, point < 1.4 ? 1.12 / tan(point) : 1), high = min(l * 0.24, 12, wide * 0.8 / (k + m))
        for i in 0..<n {
            let f = over[i], fold = Shell.fold(p.space[f], p.space[over[index(i - 1)]], at: ring(i)), from = max(stop, high * 0.6)
            // this side starts at the top
            let g = p.piece.add(f, side: 1, [V2(from, 0), V2(edge - 1.5, 0), V2(edge - 1.5 - high * k, high), V2(from + high * m, high)], fold: fold, 0.42, 0.6, .tuck, layer: 1)
            p.piece.panels[g].held = (16, 0.44, 0.97)
        }
        return p.piece
    }

    /// Four equal triangles. Three are glued together, the last one closes it.
    static func tetra(_ s: BoxSpec) -> Piece {
        let t = s.stock.mm, w = (s.w + 2 * t) / 2, face = max(s.h, w * 1.05), z = (face * face - w * w).squareRoot() / 2
        let A = V3(-w, 0, -z), B = V3(w, 0, -z), C = V3(0, w, z), D = V3(0, -w, z), high = clamp(s.w * 0.14, 6, 12), slack = clamp(s.w * 0.04, 1.6, 5)
        var p = Shell("box", root: [B, A, D])
        let second = p.wall(0, side: 2, [B, D, C], 0.08, 0.36), third = p.wall(second, side: 2, [B, C, A], 0.18, 0.5)
        let last = p.wall(third, side: 1, [A, C, D], 0.66, 1)
        p.tab(0, side: 0, on: third, high, 0.05, 0.2, inset: 1)
        p.tab(last, side: 1, on: second, high, 0.53, 0.68, .tuck, inset: slack, held: (18, 0.66, 1))
        p.tab(last, side: 2, on: 0, high, 0.53, 0.68, .tuck, layer: 2, inset: slack * 2.2, held: (26, 0.66, 1))
        return p.piece
    }

    /// Four round petals that lock each other.
    static func petal(_ s: BoxSpec) -> Piece {
        var p = Piece("box")
        let t = s.stock.mm, w = s.w + 2.4 * t, h = s.h + 4 * t, i = 0.3 + t * 0.6
        let back = p.root([V2(-w / 2, 0), V2(w / 2, 0), V2(w / 2, h), V2(-w / 2, h)])
        let right = p.add(back, side: 1, rect(h, w), fold: 90, 0.12, 0.27), front = p.add(right, side: 2, rect(h, w), fold: 90, 0.2, 0.36), left = p.add(back, side: 3, rect(h, w - 0.3), fold: 90, 0.05, 0.2)
        p.add(left, side: 2, tab(h, min(tabWidth(w, w * 2), w * 0.4), 0.8 + t, slant: 0.6), fold: 90, 0.04, 0.16, .glue, layer: 1)
        glued(&p, back: back, right: right, front: front, left: left, w, w, min(w * 0.45, h * 0.45), i, 0.45, 0.66)
        for (wall, side, l) in [(back, 2, w), (right, 3, w), (front, 3, w), (left, 1, w - 0.3)] {
            let r = l / 2 - i, m = p.add(wall, side: side, [V2(i, 0), V2(l - i, 0), V2(l / 2, r)], fold: 90, 0.76, 1)
            // beyond the line from the corner to the middle it lies on the next petal on one side, and under it on the other
            let c = r * 2.0.squareRoot(), bow = [V2(0, 0), V2(c, 0)] + (1..<10).map { let a = Double.pi / 4 + Double.pi / 2 * Double($0) / 10; return V2(c / 2 + r * cos(a), r * sin(a) - r * 0.5.squareRoot()) }
            for e in [1, 2] {
                let q = p.add(m, side: e, bow, fold: 0, 0.76, 1, .flap, layer: e == 1 ? -1 : 1, soft: true)
                p.panels[q].held = (e == 1 ? -52 : 52, 0.76, 1)
            }
        }
        p.stand = 90; p.over = [0.37...0.45, 0.67...0.76]
        return p
    }
}
