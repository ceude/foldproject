import Foundation

extension Piece {
    /// Hangs a panel whose outline is already where it lies on the template.
    @discardableResult mutating func hang(_ parent: Int, _ poly: [V2], on h: (V2, V2), fold: Double, _ from: Double, _ to: Double, _ part: Part = .face, layer: Double = 0, soft: Bool = false, holes: [[V2]] = []) -> Int {
        var q = Panel(poly: Poly.area(poly) < 0 ? poly.reversed() : poly)
        q.parent = parent; q.hinge = h; q.angle = fold; q.from = from; q.to = to; q.part = part; q.layer = layer; q.soft = soft; q.holes = holes
        panels.append(q)
        return panels.count - 1
    }
}

extension Shell {
    /// An open box with walls that may lean out: `a` and `b` are half its width and depth at the bottom, `A` and `B` at the rim. Panel 0 is the bottom, 1 the front, 2 the right, 3 the back, 4 the left. The wall at the back can be higher by `back`, so that a lid that hangs on it lies on the others.
    static func tray(_ name: String, _ a: Double, _ b: Double, _ A: Double, _ B: Double, _ h: Double, _ t: Double, _ from: Double, _ to: Double, back: Double = 0) -> Shell {
        let p = [V3(-a, -b, 0), V3(a, -b, 0), V3(a, b, 0), V3(-a, b, 0)], r = [V3(-A, -B, h), V3(A, -B, h), V3(A, B, h), V3(-A, B, h)]
        var s = Shell(name, root: p)
        let at = { (x: Double) in Drafter.at(x, from, to) }
        for i in 0..<4 {
            let j = (i + 1) % 4, side = i % 2 == 1
            let up = V3(0, 0, i == 2 ? back : 0)
            s.wall(0, side: i, [p[j], p[i], r[i] + up, r[j] + up], at(side ? 0.55 : 0.05), at(side ? 1 : 0.45), trim: side ? t * 0.5 : 0)
        }
        s.corners(1, right: 2, 4, h, min(b, B), t, from, to); s.corners(3, right: 4, 2, h, min(b, B), t, from, to)
        return s
    }
    /// Glue tabs at both ends of a wall with four corners.
    mutating func corners(_ wall: Int, right: Int, _ left: Int, _ h: Double, _ half: Double, _ t: Double, _ from: Double, _ to: Double) {
        let high = min(Drafter.tabWidth(h, half * 2), half * 0.9)
        // the first free side of a wall goes up on the left of somebody who stands inside and looks at it from outside
        tab(wall, side: 1, on: left, high, Drafter.at(0.2, from, to), Drafter.at(0.44, from, to), inset: 0.4 + t / 2)
        tab(wall, side: 3, on: right, high, Drafter.at(0.2, from, to), Drafter.at(0.44, from, to), inset: 0.4 + t / 2)
    }
}

/// Boxes for things that are sold, sent or kept.
extension Drafter {
    /// A window with its top towards positive y.
    static func pane(_ k: Window, _ c: V2, _ w: Double, _ h: Double) -> [[V2]] {
        guard k != .none, w > 6, h > 6 else { return [] }
        let r = min(w, h) / 2
        switch k {
        case .none: return []
        case .round: return [Array(Poly.arc(c, r, 0, 2 * .pi, steps: 48).dropLast())]
        case .square: return [soft(c, w, h, r * 0.24)]
        case .heart: return [(0..<56).map { let p = Poly.heart(2 * Double.pi * Double($0) / 56); return V2(c.x + p.x * r / 16.5, c.y + (p.y + 2.5) * r / 16.5) }]
        }
    }
    /// A rectangle with round corners.
    static func soft(_ c: V2, _ w: Double, _ h: Double, _ q: Double) -> [V2] {
        let a = w / 2 - q, b = h / 2 - q
        return Poly.arc(V2(c.x + a, c.y + b), q, 0, .pi / 2, steps: 6) + Poly.arc(V2(c.x - a, c.y + b), q, .pi / 2, .pi, steps: 6)
            + Poly.arc(V2(c.x - a, c.y - b), q, .pi, 1.5 * .pi, steps: 6) + Poly.arc(V2(c.x + a, c.y - b), q, 1.5 * .pi, 2 * .pi, steps: 6)
    }

    /// Open in front and at the back, or with `across` at the left and the right.
    static func sleeve(_ w: Double, _ h: Double, _ l: Double, _ a: Double, _ b: Double) -> Piece {
        var p = Piece("sleeve")
        let bottom = p.root(center(w, l)), left = p.add(bottom, side: 3, rect(l, h - 0.3), fold: 90, at(0.04, a, b), at(0.4, a, b))
        p.add(left, side: 2, tab(l, tabWidth(w, l), 0.8, slant: 0.7), fold: 90, a, at(0.32, a, b), .glue, layer: 1)
        let right = p.add(bottom, side: 1, rect(l, h), fold: 90, at(0.22, a, b), at(0.66, a, b))
        p.add(right, side: 2, rect(l, w), fold: 90, at(0.45, a, b), b)
        return p
    }

    /// A folding carton to hang up: the wall at the back is there twice, and goes on above the box.
    static func hangtab(_ s: BoxSpec) -> Piece {
        var p = Piece("box")
        let t = s.stock.mm, w = s.w + t, d = s.d + 4 * t, h = s.h + 4 * t, up = clamp(w * 0.55, 20, 34), c = min(8, w * 0.14)
        // the hole shops hang things by: a slot with a bump in the middle
        let k = min(1, (w - 12) / 34), a = 14 * k, r = 3 * k, q = 5 * k, e = asin((r - 1.5 * k) / q)
        let hole = Poly.arc(V2(a - r, 0), r, -.pi / 2, .pi / 2, steps: 10) + Poly.arc(V2(0, 1.5 * k), q, e, .pi - e, steps: 14) + Poly.arc(V2(r - a, 0), r, .pi / 2, 1.5 * .pi, steps: 10)
        var plate = Panel(poly: [V2(-w / 2, 0), V2(w / 2, 0), V2(w / 2, h)] + Poly.arc(V2(w / 2 - c, h + up - c), c, 0, .pi / 2, steps: 6) + Poly.arc(V2(c - w / 2, h + up - c), c, .pi / 2, .pi, steps: 6) + [V2(-w / 2, h)])
        plate.holes = [hole.map { V2($0.x, $0.y + h + up * 0.5) }]
        p.panels = [plate]
        let i = 0.3 + t * 0.6, dust = min(d * 0.85, w * 0.45, h * 0.45), tuck = min(clamp(d * 0.35, 9, 20), h * (s.window != .none ? 0.26 : 0.4), max(5, d))
        let right = p.add(0, side: 1, rect(h, d), fold: 90, 0.24, 0.37), front = p.add(right, side: 2, rect(h, w, t * 0.3), fold: 90, 0.17, 0.29, holes: window(s.window, h, w, edge: tuck + 1.5, side: 3).map { [$0] } ?? [])
        let left = p.add(front, side: 2, rect(h - t * 0.6, d - 0.3), fold: 90, 0.1, 0.21), inner = p.add(left, side: 2, rect(h - t * 0.6, w - 0.8 - t, 0.4), fold: 90, 0.04, 0.14, .glue, layer: 1)
        for top in [false, true] {
            let a = top ? 0.76 : 0.45, b = top ? 1 : 0.66
            for (wall, l) in [(right, d), (left, d - 0.3)] { p.add(wall, side: top ? 3 : 1, tab(l, dust, i, slant: 0.18), fold: 90, a, at(0.35, a, b), .flap, layer: top ? 3 : 1) }
            let l = top ? w - 0.8 - t : w, lid = p.add(top ? inner : 0, side: top ? 3 : 0, rect(l, d - 0.35 - (top ? t : 0), i), fold: 90, at(0.3, a, b), b, layer: top ? 1 : 0)
            let q = p.add(lid, side: 2, tongue(l - 2 * i, tuck, 0.5), fold: 90, at(0.2, a, b), at(0.75, a, b), .tuck, layer: 1)
            p.panels[q].held = (hold(tuck, d), at(0.45, a, b), b)
        }
        p.stand = 90; p.over = [0.38...0.45, 0.67...0.76]
        return p
    }

    /// The usual parcel: four flaps at either end, the long ones meet in the middle.
    static func shipper(_ s: BoxSpec) -> Piece {
        var p = Piece("box")
        let t = s.stock.mm, w = s.w + t, d = s.d + 2 * t, h = s.h + 4 * t, i = 0.3 + t * 0.6
        let back = p.root([V2(-w / 2, 0), V2(w / 2, 0), V2(w / 2, h), V2(-w / 2, h)])
        let right = p.add(back, side: 1, rect(h, d), fold: 90, 0.12, 0.27), front = p.add(right, side: 2, rect(h, w), fold: 90, 0.2, 0.36), left = p.add(back, side: 3, rect(h, d - 0.3), fold: 90, 0.05, 0.2)
        p.add(left, side: 2, tab(h, min(clamp(w * 0.16, 9, 30), w * 0.4), 0.8 + t, slant: 0.5), fold: 90, 0.04, 0.16, .glue, layer: 1)
        let short = min(d / 2, w / 2) - 0.4, long = d / 2 - 0.25
        for top in [false, true] {
            let a = top ? 0.76 : 0.45, b = top ? 1 : 0.66
            p.add(right, side: top ? 3 : 1, rect(d, short, i), fold: 90, a, at(0.4, a, b), .flap, layer: 1)
            p.add(left, side: top ? 1 : 3, rect(d - 0.3, short, i), fold: 90, a, at(0.4, a, b), .flap, layer: 1)
            p.add(back, side: top ? 2 : 0, rect(w, long, i), fold: 90, at(0.4, a, b), at(0.8, a, b))
            p.add(front, side: top ? 3 : 1, rect(w, long, i), fold: 90, at(0.55, a, b), b)
        }
        p.stand = 90; p.over = [0.37...0.45, 0.67...0.76]
        return p
    }

    /// A cross that is folded around a book: first the short ends, then the long sides over them.
    static func bookwrap(_ s: BoxSpec) -> Piece {
        var p = Piece("box")
        let t = s.stock.mm, w = s.w + 3 * t + 0.6, d = s.d + t + 0.6, h = s.h + t, r = p.root(center(w, d)), wing = min(clamp(h * 0.9, 10, 26), d * 0.3)
        let over = min(d * 0.45, max(30, d * 0.3))
        for e in [0, 2] {
            let wall = p.add(r, side: e, rect(w, h), fold: 90, 0.08, 0.32)
            for x in [1, 3] { p.add(wall, side: x, tab(h, wing, 0.3 + t * 0.6, slant: 0.12), fold: 90, 0.05, 0.24, .flap, layer: 1) }
            p.add(wall, side: 2, tongue(w, over, 1.2 + t), fold: 90, 0.3, 0.46, .flap)
        }
        let wide = w * 0.62
        for (e, a) in [(3, 0.5), (1, 0.74)] {
            let last = e == 1, wall = p.add(r, side: e, rect(d, h + (last ? 2 : 1) * t * 1.05 + (last ? 1.15 : 0.5), t * 0.5), fold: 90, a, a + 0.15)
            p.add(wall, side: 2, tongue(d - t, last ? wide : w - 1, 0.6), fold: 90, a + 0.1, a + 0.26)
        }
        return p
    }

    /// A tray for the counter: low in front, high at the back.
    static func display(_ s: BoxSpec) -> Piece {
        var p = Piece("box")
        let t = s.stock.mm, w = s.w + 3 * t, d = s.d + t, h = s.h + t / 2, low = min(s.lid, s.h) + t / 2, r = p.root(center(w, d)), tw = min(tabWidth(low, d), d * 0.3)
        for (e, high) in [(0, low), (2, h)] {
            // the wall at the back ends in a wide arch
            let bow: Double = min(w * 0.14, h * 0.3)
            let arch: [V2] = e == 2 ? (1..<16).map { (i: Int) -> V2 in let u: Double = Double(i) / 16; return V2(w * (1 - u), high + bow * sin(Double.pi * u)) } : []
            var shape: [V2] = [V2(0, 0), V2(w, 0), V2(w, high)]
            shape += arch; shape.append(V2(0, high))
            let wall = p.add(r, side: e, shape, fold: 90, 0.1, 0.46)
            for x in [1, shape.count - 1] { p.add(wall, side: x, tab(high, tw, 0.4 + t / 2, slant: 0.5), fold: 90, 0.24, 0.45, .glue, layer: 1) }
        }
        // from the back it runs level as far as the tab goes, then down in a curve
        let flat = tw + 3, end = d - max(tw, d * 0.12)
        let curve = (0...14).map { let u = Double($0) / 14; return V2(mix(end, flat, u), mix(low, h, ease(u))) }
        let side = [V2(t / 2, 0), V2(d - t / 2, 0), V2(d - t / 2, low)] + curve + [V2(t / 2, h)]
        p.add(r, side: 1, side, fold: 90, 0.55, 1)
        p.add(r, side: 3, side.reversed().map { V2(d - $0.x, $0.y) }, fold: 90, 0.55, 1)
        return p
    }

    /// A shelf with round holes that goes into a box, for cupcakes, bottles or jars.
    static func insert(_ s: BoxSpec) -> Piece {
        let t = s.stock.mm, w = s.w - 1 - t, d = s.d - 1 - t, r = s.lid / 2
        var p = tray("box", w, d, s.h - t / 2, t, 0.05, 0.62)
        for i in 0..<max(1, s.count) { for j in 0..<max(1, s.count2) {
            let c = V2(w * ((Double(i) + 0.5) / Double(max(1, s.count)) - 0.5), d * ((Double(j) + 0.5) / Double(max(1, s.count2)) - 0.5))
            p.panels[0].holes.append(Array(Poly.arc(c, r, 0, 2 * .pi, steps: max(20, min(60, Int(r * 2)))).dropLast()))
        } }
        p.place = Place(turnX: 180, from: 0.7, to: 1, lift: max(s.h, d * 0.5) + 8)
        return p
    }

    /// A box with as many sides as you like, closed at both ends.
    static func prism(_ s: BoxSpec) -> Piece {
        var p = Piece("box")
        let t = s.stock.mm, n = max(3, s.count), turn = 360 / Double(n), l = s.w + (t + 1.2 * t) * 2 * tan(.pi / Double(n)), h = s.h + 1.5 * t
        let back = p.root([V2(-l / 2, 0), V2(l / 2, 0), V2(l / 2, h), V2(-l / 2, h)]), some = (n - 1) / 2, more = n - 1 - some
        var last = back
        for k in 0..<more { let a = 0.09 + 0.16 * Double(more - 1 - k) / Double(max(1, more)); last = p.add(last, side: k == 0 ? 1 : 2, rect(h, l), fold: turn, a, a + 0.15) }
        last = back
        for k in 0..<some { let a = 0.05 + 0.12 * Double(some - 1 - k) / Double(max(1, some)); last = p.add(last, side: k == 0 ? 3 : 2, rect(h, l - (k == some - 1 ? 0.3 : 0)), fold: turn, a, a + 0.15) }
        p.add(last, side: 2, tab(h, min(tabWidth(h, l), l * 0.6, 13), 0.8 + t, slant: 0.5), fold: turn, 0.02, 0.14, .glue, layer: 1)
        for top in [false, true] { cap(&p, back, n, l, h, t, top: top, under: top ? more : some + 1, top ? 0.76 : 0.45, top ? 1 : 0.66, top ? .tuck : .glue) }
        p.stand = 90; p.over = [0.37...0.45, 0.67...0.76]
        return p
    }

    /// The end of a prism: a polygon that hangs on the back, with a flap on each of its other sides. `under` is the side with the glue tab.
    static func cap(_ p: inout Piece, _ back: Int, _ n: Int, _ l: Double, _ h: Double, _ t: Double, top: Bool, under: Int, _ a: Double, _ b: Double, _ part: Part) {
        let turn = 360 / Double(n), i = max(0.2, min(0.3 + t * 0.5, (0.45 + t * 0.42) * tan(.pi / Double(n))))
        let e = l - 2 * i, f = min(h * 0.3, 15, e * (n > 6 ? 0.25 * tan(rad(turn)) : 0.42)) // with many sides the flaps beside the hinge come close to the wall
        var q = V2(0, 0), way = 0.0, shape: [V2] = []
        for _ in 0..<n { shape.append(V2(q.x + i, q.y)); q = q + V2(cos(way), sin(way)) * e; way += rad(turn) }
        let lid = p.add(back, side: top ? 2 : 0, shape, fold: 90, at(0.3, a, b), b)
        for k in 1..<n {
            // next to the hinge a flap would run into the wall while the lid comes down, so it leans away from it
            let low = min(f * (k == 1 ? 1.1 : 0.35), e * 0.3), high = min(f * (k == n - 1 ? 1.1 : 0.35), e * 0.3)
            let g = p.add(lid, side: k, [V2(0.6 + (k == n - 1 ? 0.6 : 0), 0), V2(e - 0.6 - (k == 1 ? 0.6 : 0), 0), V2(e - 0.6 - low, f), V2(0.6 + high, f)], fold: 90, a, at(0.6, a, b), part, layer: k == under ? 2.2 : 1.2)
            p.panels[g].held = (24, at(0.4, a, b), b)
        }
    }

    /// Tea bags, sweets or gloves: filled from above, taken out below.
    static func dispenser(_ s: BoxSpec) -> Piece {
        var p = carton(s, bottomGlue: true, slim: true)
        let t = s.stock.mm, w = s.w + t, h = s.h + 4 * t, lip = clamp(h * 0.08, 7, 16), high = clamp(h * 0.27, 16, 70)
        // the front is the panel that hangs on the right wall; its x runs down from the top edge
        let q = p.panels[2], u = (q.hinge.0 - q.hinge.1).unit, down = u.y < 0 ? u : u * -1, top = q.hinge.0.y > q.hinge.1.y ? q.hinge.0 : q.hinge.1
        let across = V2(1, 0), c = top + down * (h - lip - high / 2) + across * (w / 2)
        p.panels[2].holes = [soft(c, w * 0.62, high, min(9, high * 0.3))]
        return p
    }

    /// For a set of books or records: open in front.
    static func slipcase(_ s: BoxSpec) -> Piece {
        var p = Piece("box")
        let t = s.stock.mm, w = s.w + t, d = s.d + t / 2, h = s.h + 5 * t, i = 0.3 + t * 0.6, r = min(h * 0.09, d * 0.16, 14)
        let spine = p.root([V2(-w / 2, 0), V2(w / 2, 0), V2(w / 2, h), V2(-w / 2, h)])
        let shape = [V2(0, 0), V2(h, 0), V2(h, d)] + Poly.arc(V2(h / 2, d), r, 0, -.pi, steps: 16) + [V2(0, d)], n = shape.count
        let right = p.add(spine, side: 1, shape, fold: 90, 0.12, 0.4), left = p.add(spine, side: 3, shape, fold: 90, 0.05, 0.34)
        for top in [false, true] {
            let a = top ? 0.72 : 0.44, b = top ? 1.0 : 0.7
            p.add(spine, side: top ? 2 : 0, tab(w, min(d * 0.3, 16), i, slant: 0.2), fold: 90, a, at(0.35, a, b), .flap, layer: 2)
            p.add(left, side: top ? 1 : n - 1, rect(d, w * 0.9, i), fold: 90, at(0.15, a, b), at(0.65, a, b), .glue, layer: 1)
            p.add(right, side: top ? n - 1 : 1, rect(d, w - 0.5, i), fold: 90, at(0.45, a, b), b)
        }
        p.stand = 90
        return p
    }

    /// For papers and notebooks on a shelf: high at the back, low in front.
    static func file(_ s: BoxSpec) -> Piece {
        var p = Piece("box")
        let t = s.stock.mm, w = s.w + t, d = s.d + 2 * t, h = s.h + 2.5 * t, low = min(s.lid, s.h) + 2.5 * t, i = 0.4 + t
        let r = min(12, w * 0.2)
        var spine = Panel(poly: [V2(-w / 2, 0), V2(w / 2, 0), V2(w / 2, h), V2(-w / 2, h)])
        if h > r * 5 { spine.holes = [Array(Poly.arc(V2(0, h - r - max(14, h * 0.12)), r, 0, 2 * .pi, steps: 32).dropLast())] }
        p.panels = [spine]
        // level for a while at the back, then down to the front in a straight line
        let level = d * 0.3
        let right = p.add(0, side: 1, [V2(0, 0), V2(h, 0), V2(h, d), V2(h - low, d), V2(0, level)], fold: 90, 0.14, 0.32)
        let left = p.add(0, side: 3, [V2(0, 0), V2(h, 0), V2(h, level), V2(low, d - 0.3), V2(0, d - 0.3)], fold: 90, 0.05, 0.22)
        let front = p.add(right, side: 2, rect(low, w), fold: 90, 0.24, 0.42)
        p.add(left, side: 3, tab(low, min(tabWidth(w, low), w * 0.4), 0.8 + t, slant: 0.6), fold: 90, 0.04, 0.18, .glue, layer: 1)
        let dust = min(d * 0.4, w * 0.45, 40)
        p.add(right, side: 1, tab(d, dust, i, slant: 0.3), fold: 90, 0.5, 0.68, .flap, layer: 2)
        p.add(left, side: 4, tab(d - 0.3, dust, i, slant: 0.3), fold: 90, 0.5, 0.68, .flap, layer: 2)
        p.add(0, side: 0, rect(w, d * 0.92, i), fold: 90, 0.6, 0.84, .glue, layer: 1)
        p.add(front, side: 1, rect(w, d - 0.6, i), fold: 90, 0.7, 0.92)
        p.stand = 90; p.over = [0.43...0.5, 0.93...1]
        return p
    }

    /// A deep frame for layers of cut paper: the back goes in from behind.
    static func frame(_ s: BoxSpec) -> [Piece] {
        let t = s.stock.mm, w = s.w + 3 * t, d = s.d + t, h = s.h + 2 * t, rim = min(s.lid, min(w, d) * 0.4)
        var front = tray("frame", w, d, h, t, 0.05, 0.46)
        front.panels[0].holes = [center(w - 2 * rim, d - 2 * rim)]
        // the walls of the back stand on the edge of the front, so it stays in place without anything to hold it
        let gap = clearance(t)
        var back = tray("back", s.w - t - gap - 0.2, s.d - t - gap - 0.2, s.h - 0.4, t, 0.05, 0.46)
        back.place = Place(at: V3(0, 0, t * 0.4 + 0.2), from: 0.5, to: 0.74, lift: h + d * 0.55, drop: 0.4, on: 0)
        front.place = Place(turnX: 180, from: 0.8, to: 1, lift: max(h, d * 0.55) + 6)
        return [front, back]
    }

    /// Walls that roll over the corners and lock in the bottom: no glue at all.
    static func locktray(_ s: BoxSpec) -> Piece { mailer(s, lid: false) }
}
