import Foundation

/// Boxes that are put together from trays, sleeves and lids.
extension Drafter {
    /// Matchboxes glued to each other: a small chest of drawers.
    static func drawers(_ s: BoxSpec) -> [Piece] {
        let t = s.stock.mm, gap = clearance(t), cols = max(1, s.count), rows = max(1, s.count2), n = cols * rows
        let W = s.w + 5 * t + gap, H = s.h + 3 * t + gap, L = s.d + 2 * t
        var cases: [Piece] = [], trays: [Piece] = []
        for k in 0..<n {
            let c = Double(k % cols), r = Double(k / cols)
            var p = sleeve(W, H, L, 0.27, 0.46)
            p.name = "case"
            if k > 0 { let a = 0.5 + 0.16 * Double(k - 1) / Double(max(1, n - 1)); p.place = Place(at: V3(c * (W + t * 1.4 + 0.8), 0, r * (H + t * 1.4 + 0.8)), from: a, to: a + 0.16 / Double(max(1, n - 1)), lift: 12, drop: 0.35) }
            cases.append(p)
            var q = tray("tray", s.w + 3 * t, s.d + t, s.h + t / 2, t, 0.03, 0.24, notch: s.notch ? clamp(s.w * 0.1, 4, min(9, s.h * 0.5)) : 0)
            // all but a few are pushed in to the end
            let out = k == n - 1 ? 0.42 : k % 3 == 1 ? 0.18 : 0, a = 0.7 + 0.3 * Double(k) / Double(n)
            q.place = Place(at: V3(c * (W + t * 1.4 + 0.8), -s.d * out - 0.2, r * (H + t * 1.4 + 0.8) + t + 0.3), from: a, to: a + 0.3 / Double(n), lift: t + 0.6)
            q.place.level = true
            trays.append(q)
        }
        return cases + trays
    }

    /// Goes over a box of tissues.
    static func tissue(_ s: BoxSpec) -> Piece {
        let t = s.stock.mm, w = s.w + 3 * t + 2, d = s.d + t + 2
        var p = tray("box", w, d, s.h + t / 2, t, 0.05, 0.62)
        let long = s.w * 0.58, wide = min(s.d * 0.44, long * 0.8)
        p.panels[0].holes = [soft(V2(0, 0), long, wide, wide / 2 - 0.01)]
        p.place = Place(turnX: 180, from: 0.7, to: 1, lift: max(s.h, d * 0.5) + 8)
        return p
    }

    /// A tray whose ends go up to handles.
    static func crate(_ s: BoxSpec) -> Piece {
        let t = s.stock.mm, w = s.w + 3 * t, d = s.d + t, h = s.h + t / 2, H = s.lid + t / 2
        let wide = clamp(d * 0.42, 34, 92), high = clamp(wide * 0.3, 14, 24), half = wide / 2 + 13, e = d / 2 - t / 2
        let foot = max(half + 4, e - min(tabWidth(h, d), d * 0.45) - 3) // level as far as the glue tabs go
        var right = [V2(d / 2 + e, 0), V2(d / 2 + e, h)]
        for i in 0...10 { let u = Double(i) / 10; right.append(V2(d / 2 + mix(foot, half, u), mix(h, H - 10, ease(u)))) }
        right += Poly.arc(V2(d / 2 + half - 10, H - 10), 10, 0, .pi / 2, steps: 6).dropFirst()
        let shape = right + right.reversed().map { V2(d - $0.x, $0.y) }
        // the outline starts below on the left
        return tray("box", w, d, h, t, 0.05, 0.95, ends: ([shape[shape.count - 1]] + shape.dropLast(), [soft(V2(d / 2, H - 12 - high / 2), wide, high, high / 2 - 0.01)]))
    }

    /// Open boxes in a row, tall at the back and low in front.
    static func organizer(_ s: BoxSpec) -> [Piece] {
        let t = s.stock.mm, n = max(2, s.count), D = s.d + t
        return (0..<n).map { k in
            let u = Double(k) / Double(n - 1), h = mix(s.h, min(s.lid, s.h), u), a = 0.6 + 0.4 * Double(k - 1) / Double(n - 1)
            var p = tray("box", s.w + 3 * t, D, h + t / 2, t, 0.05, 0.55)
            if k > 0 { p.place = Place(at: V3(0, -Double(k) * (D + t * 1.4 + 0.8), 0), from: a, to: a + 0.4 / Double(n - 1), lift: s.h + 12, drop: 0.5) }
            return p
        }
    }

    /// A tray with battlements and a gate.
    static func castle(_ s: BoxSpec) -> Piece {
        let t = s.stock.mm, w = s.w + 3 * t, d = s.d + t, h = s.h + t / 2, deep = clamp(h * 0.16, 5, 16), one = clamp(min(w, d) * 0.14, 7, 24)
        // merlons at both corners and an even way in between
        func crest(_ l: Double) -> [V2] {
            let n = max(3, 2 * Int((l / one / 2).rounded()) + 1), e = l / Double(n)
            return (0..<n).flatMap { i -> [V2] in let x = l - Double(i) * e, y = i % 2 == 0 ? h : h - deep; return [V2(x, y), V2(x - e, y)] }
        }
        let gate = min(w * 0.3, h * 0.42), high = min(h * 0.55, h - deep - 8), r = gate / 2, low = 4.0
        let arch = [V2(w / 2 - r, low), V2(w / 2 + r, low)] + Poly.arc(V2(w / 2, max(low + 1, high - r)), r, 0, .pi, steps: 14)
        let side = [V2(t / 2, 0), V2(d - t / 2, 0)] + crest(d - t).map { V2($0.x + t / 2, $0.y) }
        return tray("box", w, d, h, t, 0.05, 0.95, ends: (side, []), brim: crest, low: deep + 0.5, holes: [arch])
    }

    // MARK: Rounds

    /// A band with points for a birthday child, in parts that fit on a sheet.
    static func crown(_ s: BoxSpec) -> [Piece] {
        let points = max(4, s.count), half = Int((18 / Double(points)).rounded(.up)), n = 2 * points * half // so many sides from a point to the next gap
        let o = Poly.regular(n, radius: (s.w + s.stock.mm) / 2 / cos(.pi / Double(n)))
        var (p, at) = rings("band", o, s.h, s.stock.mm, seam: 0, teeth: 0, lid: false, 0.05, 0.45, teethFrom: 0.45, teethTo: 0.45) { i in
            s.lid * Double(abs((i + half) % (2 * half) - half)) / Double(half)
        }
        let one = 0.5 / Double(max(1, p.count - 1))
        for k in p.indices.dropFirst() { let a = 0.5 + one * Double(k - 1); p[k].place = Place(at: V3(at[k].x - at[0].x, at[k].y - at[0].y, 0), from: a, to: a + one, lift: s.h + s.lid + 12, drop: 0.5) }
        return numbered(p)
    }
    /// Goes around a cupcake, with a scalloped edge.
    static func wrapper(_ s: BoxSpec) -> Piece {
        cone("box", s.w, s.d, s.h, s.stock.mm, 0.05, 0.85) { u in
            let x = ((u + 18) / 3).truncatingRemainder(dividingBy: 1)
            return .pi * s.d / 12 * 0.42 * sin(.pi * clamp(x, 0, 1))
        }
    }

    // MARK: Corners that stay whole

    /// For keys and coins: the corners are pinched together and held with a stud.
    static func valet(_ s: BoxSpec) -> Piece {
        let t = s.stock.mm, h = s.h, f = h * 0.18, S = (h * h + f * f).squareRoot()
        var (p, _) = pinched(s.w + t, s.d + t, h, f, reach: S * 2.0.squareRoot() / (S * S + f * f).squareRoot() * 0.94, flat: false)
        p.retime([(0, 0), (0.4, 1)])
        // a hole for the stud through both halves of every corner
        for i in p.panels.indices where p.panels[i].part == .flap { let q = p.panels[i].poly; p.panels[i].holes = [Array(Poly.arc(Poly.middle(q), 1.6, 0, 2 * .pi, steps: 20).dropLast())] }
        return p
    }

    // MARK: Two sheets with slots

    /// A tree that stands: two outlines pushed into each other.
    static func pine(_ s: BoxSpec) -> [Piece] {
        let t = s.stock.mm, slot = t + 0.4, w = s.w, h = s.h, tip = max(4.5, slot / 2 + 3.2)
        let half = [V2(0.19 * w, 0), V2(0.13 * w, 0.13 * h), V2(0.5 * w, 0.13 * h), V2(0.27 * w, 0.42 * h), V2(0.39 * w, 0.42 * h), V2(0.18 * w, 0.7 * h), V2(0.28 * w, 0.7 * h), V2(tip, h)]
        func tree(_ name: String, top: Bool) -> Piece {
            var p = Piece(name)
            p.both = true
            let left = half.reversed().map { V2(-$0.x, $0.y) }, m = h / 2
            let above = top ? [V2(slot / 2, h), V2(slot / 2, m - 0.5), V2(-slot / 2, m - 0.5), V2(-slot / 2, h)] : []
            let below = top ? [] : [V2(-slot / 2, 0), V2(-slot / 2, m + 0.5), V2(slot / 2, m + 0.5), V2(slot / 2, 0)]
            p.root(half + above + left + below)
            return p
        }
        var one = tree("front", top: true), two = tree("side", top: false)
        one.place = Place(turnX: 90, from: 0.03, to: 0.4, lift: 6)
        two.place = Place(turnX: 90, turnZ: 90, from: 0.45, to: 1, lift: h + 8, drop: 0.45)
        return [one, two]
    }
}
