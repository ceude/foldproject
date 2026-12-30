import Foundation

/// Drafts the flat pieces of every box.
public enum Drafter {
    public static func build(_ s: BoxSpec) -> [Piece] {
        let t = s.stock.mm
        switch s.style {
        case .tray:
            return [tray("box", s.w + 3 * t, s.d + t, s.h + t / 2, t, 0.05, 0.95)]
        case .gift:
            // the glue tabs lie inside the side walls: one more layer on the left and on the right, of the base and of the lid
            let base = tray("base", s.w + 3 * t, s.d + t, s.h + t / 2, t, 0.05, 0.6), gap = clearance(t)
            var top = tray("lid", s.w + 7 * t + gap, s.d + 3 * t + gap, min(s.lid, s.h + t) + t / 2, t, 0.05, 0.6)
            top.place = Place(at: V3(0, 0, s.h + 1.5 * t - min(s.lid, s.h + t) + 0.4), turnX: 180, from: 0.61, to: 1, lift: min(s.lid, s.h + t) + 8, drop: 0.32)
            return [base, top]
        case .tuck: return [carton(s, bottomGlue: false)]
        case .card: return [carton(s, bottomGlue: true)]
        case .drawer: return drawer(s)
        case .pillow: return [pillow(s)]
        case .mailer: return [mailer(s)]
        case .bag: return [bag(s)]
        case .envelope: return [envelope(s)]
        case .hex:
            let gap = clearance(t), k = 1 / cos(.pi / Double(max(3, s.count)))
            let base = ngon("base", s.count, across: s.w + 3 * t, s.h + t / 2, t, 0.05, 0.6)
            let lidH = min(s.lid, s.h + t)
            var top = ngon("lid", s.count, across: s.w + 7.2 * t + gap * min(k, 1.4), lidH + t / 2, t, 0.05, 0.6)
            // an odd polygon looks the other way once it is turned over
            top.place = Place(at: V3(0, 0, s.h + 1.5 * t - lidH + 0.4), turnX: 180, turnZ: s.count % 2 == 1 ? 180 : 0, from: 0.61, to: 1, lift: lidH + 8, drop: 0.32)
            return [base, top]
        case .pyramid: return [pyramid(s)]
        case .slice: return [slice(s)]
        case .round: return round(s)
        case .explosion: return explosion(s)
        case .cone: return [cone("box", s.w, s.d, s.h, t, 0.05, 0.85)]
        case .popcorn: return [popcorn(s)]
        case .divider: return divider(s)
        case .heart: return outlined(s, seam: 15) { heart(s.w, $0) }
        case .oval: return outlined(s, seam: 9) { oval(s.w, s.d, $0) }
        case .star: return outlined(s, seam: 1) { star(s.w, s.count, $0) }
        case .flower: return outlined(s, seam: 11) { flower(s.w, s.count, $0) }
        case .moon: return shaped(s) { moon(s.w, $0) }
        case .egg: return shaped(s) { egg(s.w, s.d, $0) }
        case .cloud: return shaped(s) { cloud(s.w, $0) }
        case .bone: return shaped(s) { bone(s.w, $0) }
        case .bear: return shaped(s) { bear(s.w, $0) }
        case .bunny: return shaped(s) { bunny(s.w, $0) }
        case .butterfly: return shaped(s) { butterfly(s.w, $0) }
        case .arch: return shaped(s) { arch(s.w, s.d, $0) }
        case .fir: return shaped(s) { fir(s.w, s.d, $0) }
        case .cross: return shaped(s) { cross(s.w, s.d, $0) }
        case .pumpkin: return shaped(s) { pumpkin(s.w, $0) }
        case .ghost: return shaped(s) { ghost(s.w, s.d, $0) }
        case .drawers: return drawers(s)
        case .tissue: return [tissue(s)]
        case .crate: return [crate(s)]
        case .organizer: return organizer(s)
        case .castle: return [castle(s)]
        case .crown: return crown(s)
        case .wrapper: return [wrapper(s)]
        case .valet: return [valet(s)]
        case .pine: return pine(s)
        case .purse: return purse(s)
        case .bowl: return [bowl(s)]
        case .twist: return [twist(s)]
        case .ball: return [ball(s)]
        case .riser: return [riser(s)]
        case .tent: return [tent(s)]
        case .pencil: return [pencil(s)]
        case .fliptop: return fliptop(s)
        case .coffin: return covered(s, coffin(s.w, s.d))
        case .cutcorner: return covered(s, cutcorner(s.w, s.d))
        case .petal: return [petal(s)]
        case .book: return book(s)
        case .hinged: return [hinged(s)]
        case .shoulder: return shoulder(s)
        case .chest: return [chest(s)]
        case .gem: return [gem(s)]
        case .tetra: return [tetra(s)]
        case .sleeve:
            let gap = clearance(t) * 0.5
            return [sleeve(s.w + 2 * t + gap, s.h + 2 * t + gap, s.d, 0.05, 1)]
        case .hangtab: return [hangtab(s)]
        case .shipper: return [shipper(s)]
        case .bookwrap: return [bookwrap(s)]
        case .display: return [display(s)]
        case .prism: return [prism(s)]
        case .locktray: return [locktray(s)]
        case .dispenser: return [dispenser(s)]
        case .insert: return [insert(s)]
        case .slipcase: return [slipcase(s)]
        case .file: return [file(s)]
        case .frame: return frame(s)
        case .takeout: return [takeout(s)]
        case .burger: return [burger(s)]
        case .fries: return [fries(s)]
        case .cakebox: return [cakebox(s)]
        case .sandwich: return [sandwich(s)]
        case .cup: return cup(s)
        case .milk: return [milk(s)]
        case .carry: return [carry(s)]
        case .cracker: return [cracker(s)]
        case .house: return [house(s)]
        case .lantern: return [lantern(s)]
        case .basket: return basket(s)
        case .pointed: return [pointed(s)]
        case .pocket: return [pocket(s)]
        case .matchbook: return [matchbook(s)]
        case .folder: return [folder(s)]
        default: return filled(s, s.style.sign ?? "A")
        }
    }

    /// Room for a lid or a sleeve to slide.
    static func clearance(_ t: Double) -> Double { 0.8 + t * 0.4 + max(0, 0.3 - t) * 5 }

    // MARK: Shapes

    static func rect(_ l: Double, _ h: Double, _ i: Double = 0) -> [V2] { [V2(i, 0), V2(l - i, 0), V2(l - i, h), V2(i, h)] }
    /// A glue tab with slanted ends.
    static func tab(_ l: Double, _ h: Double, _ i: Double = 0.4, slant: Double = 1) -> [V2] {
        let c = min(h * slant, (l - 2 * i) * 0.35)
        return [V2(i, 0), V2(l - i, 0), V2(l - i - c, h), V2(i + c, h)]
    }
    /// A tab between two walls that leave only `wedge` degrees between them when flat.
    static func wedgeTab(_ l: Double, _ h: Double, wedge: Double, _ i: Double = 0.5) -> [V2] {
        let k = 1 / tan(rad(clamp(wedge - 4, 8, 75))), high = min(h, (l - 2 * i) * 0.55 / (k + 0.4))
        // x starts at the rim, so the wedge is at the far end
        return [V2(i, 0), V2(l - i, 0), V2(l - i - high * k, high), V2(i + high * 0.4, high)]
    }
    static func tabWidth(_ a: Double, _ b: Double) -> Double { clamp(min(a, b) * 0.4, 5, 15) }
    /// How much further in a flap of this length has to be held for its edge to pass the wall opposite, on a lid of this depth.
    static func hold(_ flap: Double, _ lid: Double) -> Double { asin(min(0.95, flap / 2 / lid)) * 180 / .pi * 1.15 }
    /// A flap with round corners, to slip in.
    static func tongue(_ l: Double, _ h: Double, _ i: Double) -> [V2] {
        let r = min(h * 0.8, (l - 2 * i) * 0.25)
        return [V2(i, 0), V2(l - i, 0)] + Poly.arc(V2(l - i - r, h - r), r, 0, .pi / 2, steps: 8) + Poly.arc(V2(i + r, h - r), r, .pi / 2, .pi, steps: 8)
    }
    static func center(_ w: Double, _ d: Double) -> [V2] { [V2(-w / 2, -d / 2), V2(w / 2, -d / 2), V2(w / 2, d / 2), V2(-w / 2, d / 2)] }
    static func at(_ t: Double, _ a: Double, _ b: Double) -> Double { a + (b - a) * t }

    // MARK: Boxes

    static func tray(_ name: String, _ w: Double, _ d: Double, _ h: Double, _ t: Double, _ a: Double, _ b: Double, notch: Double = 0, ends: (shape: [V2], holes: [[V2]])? = nil, brim: ((Double) -> [V2])? = nil, low: Double = 0, holes: [[V2]] = []) -> Piece {
        var p = Piece(name)
        let r = p.root(center(w, d)), tw = min(tabWidth(h, d), d * 0.45)
        for s in [0, 2] {
            var shape = rect(w, h)
            if notch > 0, s == 0 { shape = [V2(0, 0), V2(w, 0), V2(w, h)] + Poly.arc(V2(w / 2, h), notch, 0, -.pi, steps: 16) + [V2(0, h)] }
            if let brim { shape = [V2(0, 0), V2(w, 0)] + brim(w) }
            let wall = p.add(r, side: s, shape, fold: 90, at(0.05, a, b), at(0.45, a, b), holes: s == 0 ? holes : [])
            // under battlements the tabs end below the gaps
            for e in [1, shape.count - 1] { p.add(wall, side: e, tab(h - low, tw, 0.4 + t / 2, slant: 0.5).map { V2($0.x + (e == 1 ? low : 0), $0.y) }, fold: 90, at(0.2, a, b), at(0.44, a, b), .glue, layer: 1) }
        }
        for s in [1, 3] { p.add(r, side: s, ends?.shape ?? rect(d, h, t * 0.5), fold: 90, at(0.55, a, b), at(1, a, b), holes: ends?.holes ?? []) }
        return p
    }

    /// Four walls in a row, closed at both ends. The wall at the back stays put, so the lid hangs on it.
    static func carton(_ s: BoxSpec, bottomGlue: Bool, slim: Bool = false) -> Piece {
        var p = Piece("box")
        // behind the front lie the glue tab and the flap that is tucked in, the small flaps are one more layer at either end
        let t = s.stock.mm, w = s.w + t, d = s.d + 3 * t, h = s.h + (bottomGlue ? 4 : 3) * t
        let back = p.root([V2(-w / 2, 0), V2(w / 2, 0), V2(w / 2, h), V2(-w / 2, h)])
        let right = p.add(back, side: 1, rect(h, d), fold: 90, 0.12, 0.27)
        // the front: x runs down from the top edge, y across
        let i = 0.3 + t * 0.6, dust = min(d * 0.85, w * 0.45, h * 0.45), glass = s.window != .none
        let tuck = min(clamp(d * 0.35, 9, 20), h * (glass ? 0.26 : 0.4), max(5, d)), r = s.notch ? clamp(w * 0.14, 5, 11) : 0
        // neither the glue tab nor what is tucked in looks out of a window
        let long = min(tabWidth(w, d * 2), w * (slim ? 0.17 : 0.4)), high = glass ? min(long, max(4.5, w * 0.17)) : long
        var front = rect(h, w)
        if s.notch { front = [V2(0, 0), V2(h, 0), V2(h, w)] + [V2(0, w)] + Poly.arc(V2(0, w / 2), r, .pi / 2, -.pi / 2, steps: 16) }
        let f = p.add(right, side: 2, front, fold: 90, 0.2, 0.36, holes: window(s.window, h, w, edge: max(tuck + 1.5, r > 0 ? r + 3 : 0), side: high + 2).map { [$0] } ?? [])
        // the side with the tab goes first, so that the front can be pressed onto it
        let left = p.add(back, side: 3, rect(h, d - 0.3), fold: 90, 0.05, 0.2)
        p.add(left, side: 2, tab(h, high, 0.8 + t, slant: 0.6), fold: 90, 0.04, 0.16, .glue, layer: 1)
        func close(top: Bool, _ a: Double, _ b: Double) {
            p.add(right, side: top ? 3 : 1, tab(d, dust, i, slant: 0.18), fold: 90, a, at(0.35, a, b), .flap, layer: 1)
            p.add(left, side: top ? 1 : 3, tab(d - 0.3, dust, i, slant: 0.18), fold: 90, a, at(0.35, a, b), .flap, layer: 1)
            let lid = p.add(back, side: top ? 2 : 0, rect(w, d - 0.35, i), fold: 90, at(0.3, a, b), b)
            let q = p.add(lid, side: 2, tongue(w - 2 * i, tuck, 0.5), fold: 90, at(0.2, a, b), at(0.75, a, b), .tuck, layer: 2)
            p.panels[q].held = (hold(tuck, d), at(0.45, a, b), b)
        }
        if bottomGlue { glued(&p, back: back, right: right, front: f, left: left, w, d, dust, i, 0.45, 0.66) } else { close(top: false, 0.45, 0.66) }
        close(top: true, 0.76, 1)
        p.stand = 90; p.over = [0.37...0.45, 0.67...0.76]
        return p
    }

    static func glued(_ p: inout Piece, back: Int, right: Int, front: Int, left: Int, _ w: Double, _ d: Double, _ dust: Double, _ i: Double, _ a: Double, _ b: Double) {
        p.add(right, side: 1, tab(d, dust, i, slant: 0.18), fold: 90, a, at(0.45, a, b), .flap, layer: 2)
        p.add(left, side: 3, tab(d - 0.3, dust, i, slant: 0.18), fold: 90, a, at(0.45, a, b), .flap, layer: 2)
        p.add(back, side: 0, tab(w, d * 0.92, i, slant: 0.05), fold: 90, at(0.3, a, b), at(0.75, a, b), .glue, layer: 1)
        p.add(front, side: 1, rect(w, d - 0.6, i), fold: 90, at(0.55, a, b), b)
    }

    /// In a wall whose x runs down: `edge` stays free above and below, `side` left and right.
    static func window(_ k: Window, _ h: Double, _ w: Double, edge: Double, side: Double) -> [V2]? {
        let c = V2(h / 2, w / 2), a = min(h * 0.28, h / 2 - edge), b = min(w * 0.3, w / 2 - side), r = min(h * 0.3, h / 2 - edge, b)
        guard k != .none, min(a, b) >= 3 else { return nil }
        switch k {
        case .none: return nil
        case .round: return Poly.arc(c, r, 0, 2 * .pi, steps: 48).dropLast()
        case .square: return soft(c, 2 * a, 2 * b, min(a, b) * 0.2)
        case .heart:
            // x points down the wall
            return (0..<56).map { let a = 2 * Double.pi * Double($0) / 56, k = min(r * 1.2, b, h / 2 - edge) / 16
                let h = Poly.heart(a), x = h.x, y = h.y
                return V2(c.x - (y + 2.5) * k, c.y - x * k) }
        }
    }

    static func drawer(_ s: BoxSpec) -> [Piece] {
        let t = s.stock.mm, gap = clearance(t)
        var inner = tray("tray", s.w + 3 * t, s.d + t, s.h + t / 2, t, 0.05, 0.5, notch: s.notch ? clamp(s.w * 0.1, 4, min(9, s.h * 0.5)) : 0)
        var p = Piece("sleeve")
        let w = s.w + 5 * t + gap, h = s.h + 3 * t + gap, l = s.d + 2 * t
        let bottom = p.root(center(w, l))
        let left = p.add(bottom, side: 3, rect(l, h - 0.3), fold: 90, 0.52, 0.6)
        p.add(left, side: 2, tab(l, tabWidth(w, l), 1.5), fold: 90, 0.51, 0.58, .glue, layer: 1)
        let right = p.add(bottom, side: 1, rect(l, h), fold: 90, 0.56, 0.66)
        p.add(right, side: 2, rect(l, w), fold: 90, 0.61, 0.73)
        // it is held a little up until it is in, so that it does not scrape along the bottom of the sleeve
        inner.place = Place(at: V3(0, -s.d * 0.42, t + 0.3), from: 0.75, to: 1, lift: t + 0.6)
        return [p, inner]
    }

    /// Both faces bend like a lens. The creases at the ends lie in a tilted plane, so an end flap is the mirror image of the face going on behind that plane.
    static func pillow(_ s: BoxSpec) -> Piece {
        var p = Piece("box")
        let n = 21, sag = min(s.d, s.w * 0.9) / 2 + s.stock.mm / 2, chord = s.w + s.stock.mm
        let radius = (chord * chord / 4 + sag * sag) / (2 * sag), half = sag >= chord / 2 ? Double.pi / 2 : asin(min(1, chord / 2 / radius))
        let bend = 2 * half / Double(n), cell = 2 * radius * sin(half / Double(n))
        var z = [0.0]
        for i in 0..<n { z.append(z[i] - cell * sin((Double(i) - Double(n - 1) / 2) * bend)) }
        // Deeper curves than the box is thick would leave the ends gaping, so both go together.
        let k = min(0.96, s.h * 0.3 / sag), l = s.h / 2
        // one strip of a face, its left edge at x0. `m` counts along the face.
        func strip(_ m: Int, _ x0: Double) -> [V2] { [V2(x0, -l + k * z[m]), V2(x0 + cell, -l + k * z[m + 1]), V2(x0 + cell, l - k * z[m + 1]), V2(x0, l - k * z[m])] }
        func add(_ poly: [V2], _ parent: Int, _ hinge: (V2, V2), _ fold: Double, _ a: Double, _ b: Double, _ part: Part = .face, soft: Bool, layer: Double = 0) -> Int {
            var q = Panel(poly: poly); q.parent = parent; q.hinge = hinge; q.angle = fold; q.from = a; q.to = b; q.part = part; q.soft = soft; q.layer = layer
            p.panels.append(q); return p.panels.count - 1
        }
        // the flaps at the back go in first, the ones of the front come over them: they stop where they touch
        let peak = z.max()!, long = 2 * k * peak, lean = atan2(1 - k * k, 2 * k)
        var stop = 0.0
        while stop < 0.7 {
            let own = lean - stop, tip = V2(-long * sin(own), 2 * peak - long * cos(own)), under = V2(-long * sin(lean), long * cos(lean) - 2 * peak)
            let far = tip.dot(V2(-sin(lean), cos(lean))), back = under.dot(V2(-sin(own), -cos(own)))
            if far >= long || tip.dot(V2(cos(lean), sin(lean))) >= 0.15, back >= long || under.dot(V2(-cos(own), sin(own))) >= 0.15 { break }
            stop += 0.002
        }
        func ends(_ panel: Int, _ m: Int, _ x0: Double, _ a: Double, _ b: Double, under: Bool) {
            let g = (z[m + 1] - z[m]) / cell, c = V3((1 - g * g).squareRoot(), -k * g, g).unit, e2 = V3(0, 1, 0)
            let v = (e2 - c * e2.dot(c)).unit, plane = V3(0, 1, k).unit, fold = 2 * asin(min(1, abs(v.dot(plane)))) * 180 / .pi - (under ? 0 : stop * 180 / .pi)
            for up in [1.0, -1.0] {
                let q0 = V2(x0, up * (l - k * z[m])), q1 = V2(x0 + cell, up * (l - k * z[m + 1]))
                let r0 = V2(x0, up * (l + k * z[m])), r1 = V2(x0 + cell, up * (l + k * z[m + 1]))
                var poly = [q0, q1, r1, r0].reduce(into: [V2]()) { if let e = $0.last, (e - $1).length < 1e-6 { return }; $0.append($1) }
                if let f = poly.first, let e = poly.last, (f - e).length < 1e-6 { poly.removeLast() }
                if Poly.area(poly) < 0 { poly.reverse() }
                if m < n - 1 { p.joins.append((q1, r1)) }
                _ = add(poly, panel, (q0, q1), fold, a, b, .flap, soft: false, layer: under ? 1 : 0)
            }
        }
        let deg = bend * 180 / .pi, corner = 180 - Double(n - 1) * deg, mid = (n - 1) / 2
        let x = { (m: Int) in (Double(m) - Double(n) / 2) * cell }
        var lower = [Int](repeating: 0, count: n)
        lower[mid] = p.root(strip(mid, x(mid)))
        for m in (mid + 1)..<n { lower[m] = add(strip(m, x(m)), lower[m - 1], (V2(x(m), -l + k * z[m]), V2(x(m), l - k * z[m])), deg, 0.05, 0.55, soft: true) }
        for m in stride(from: mid - 1, through: 0, by: -1) { lower[m] = add(strip(m, x(m)), lower[m + 1], (V2(x(m + 1), -l + k * z[m + 1]), V2(x(m + 1), l - k * z[m + 1])), deg, 0.05, 0.55, soft: true) }
        for m in 0..<n { ends(lower[m], m, x(m), 0.7, 0.86, under: true) }
        var last = lower[n - 1]
        for m in 0..<n {
            let x0 = x(n + m)
            last = add(strip(m, x0), last, (V2(x0, -l + k * z[m]), V2(x0, l - k * z[m])), m == 0 ? corner : deg, m == 0 ? 0.15 : 0.05, m == 0 ? 0.66 : 0.55, soft: m > 0)
            ends(last, m, x0, 0.8, 1, under: false)
        }
        // the glue tab bends along with the face it goes under
        let x0 = x(0), i = k * z[1] + 1.5
        let one = add([V2(x0, -l + 1), V2(x0, l - 1), V2(x0 - cell, l - i - 1), V2(x0 - cell, -l + i + 1)], lower[0], (V2(x0, -l + 1), V2(x0, l - 1)), corner, 0.1, 0.6, .glue, soft: false, layer: 1)
        _ = add([V2(x0 - cell, -l + i + 1), V2(x0 - cell, l - i - 1), V2(x0 - 2 * cell, l - 2.6 * i - 1), V2(x0 - 2 * cell, -l + 2.6 * i + 1)], one, (V2(x0 - cell, -l + i + 1), V2(x0 - cell, l - i - 1)), deg, 0.1, 0.6, .glue, soft: true, layer: 1)
        for j in p.panels.indices where Poly.area(p.panels[j].poly) < 0 { p.panels[j].poly.reverse() }
        return p
    }

    /// The usual shipping box: the side walls roll over the corner tabs and lock into the base.
    static func mailer(_ s: BoxSpec, lid: Bool = true) -> Piece {
        var p = Piece("box")
        // the corner tabs lie between the rolled walls, inside of them go the side flaps of the lid, behind the front wall its front flap
        let t = s.stock.mm, r = 2 * t + 0.8, wing = r + 2 * s.stock.drawn + 0.5, w = s.w + 2 * wing + t + 0.4, d = s.d + 2 * t + 1, h = s.h + 1.5 * t
        let lock = min(26, d * 0.2), slot = t + 0.6
        var base = Panel(poly: center(w, d))
        for x in [-1.0, 1.0] { for y in [-0.25, 0.25] {
            let c = V2(x * (w / 2 - r), y * d), a = slot / 2, b = lock / 2 + 0.5
            base.holes.append([V2(c.x - a, c.y - b), V2(c.x + a, c.y - b), V2(c.x + a, c.y + b), V2(c.x - a, c.y + b)])
        } }
        p.panels = [base]
        let tw = min(d * 0.42, h * 1.2, 60)
        let rear = lid ? h : h - t, front = p.add(0, side: 0, rect(w, h - t), fold: 90, 0.05, 0.24), back = p.add(0, side: 2, rect(w, rear), fold: 90, 0.05, 0.24)
        for (wall, high) in [(front, h - t), (back, rear)] {
            for e in [1, 3] { p.add(wall, side: e, tab(high, tw, 0.5 + t * 0.5, slant: 0.08), fold: 90, 0.18, 0.36, .flap, layer: 1) }
        }
        for sd in [1, 3] {
            let outer = p.add(0, side: sd, rect(d, h, t * 0.5), fold: 90, 0.36, 0.52), l = d - t
            let ridge = p.add(outer, side: 2, rect(l, r), fold: 90, 0.46, 0.6)
            let a = l * 0.5 - d * 0.25, b = l * 0.5 + d * 0.25, hi = h - t, k = t + 0.8, m = lock / 2
            let shape = [V2(t, 0), V2(l - t, 0), V2(l - t, hi), V2(b + m, hi), V2(b + m - 1, hi + k), V2(b - m + 1, hi + k), V2(b - m, hi),
                         V2(a + m, hi), V2(a + m - 1, hi + k), V2(a - m + 1, hi + k), V2(a - m, hi), V2(t, hi)]
            p.add(ridge, side: 2, shape, fold: 90, 0.54, 0.7)
        }
        guard lid else { return p }
        let lid = p.add(back, side: 2, rect(w, d - t - 0.3, wing), fold: 90, 0.76, 1), lw = w - 2 * wing
        // as the lid comes down, the far end of its side flaps swings along a circle around the hinge: what is cut along it passes the front wall
        let far = d - t - 0.3, reach = far - 1.2, deep = min(h * 0.8, h - t - 1, reach * 0.8), ease = min(deep * 0.12, far * 0.35)
        let shape = [V2(t + 1, 0), V2(reach, 0)] + (1...8).map { let v = deep * Double($0) / 8; return V2((reach * reach - v * v).squareRoot(), v) } + [V2(t + 1 + ease, deep)]
        for e in [1, 3] {
            let q = p.add(lid, side: e, e == 3 ? shape : shape.reversed().map { V2(far - $0.x, $0.y) }, fold: 90, 0.7, 0.78, .flap)
            p.panels[q].held = (min(9, asin(min(1, 9 / deep)) * 180 / .pi), 0.74, 0.96)
        }
        let lip = max(6, min(h - 2 * t - 1, far * 1.1)), front2 = p.add(lid, side: 2, tongue(lw, lip, 1 + lip * 0.06), fold: 90, 0.72, 0.88, .tuck, layer: 1.5)
        p.panels[front2].held = (hold(lip, far), 0.75, 1)
        return p
    }

    static func bag(_ s: BoxSpec) -> Piece {
        var p = Piece("box")
        let t = s.stock.mm, w = s.w + 3 * t, d = s.d + 4 * t, h = s.h + 3 * t, hem = clamp(h * 0.16, 14, 40), i = 0.4 + t
        let e = hem * 0.5, hx = w * 0.2, r = 2.5
        func hole(_ x: Double, _ y: Double) -> [V2] { Poly.arc(V2(x, y), r, 0, 2 * .pi, steps: 20).dropLast() }
        var backPanel = Panel(poly: [V2(-w / 2, 0), V2(w / 2, 0), V2(w / 2, h), V2(-w / 2, h)])
        backPanel.holes = [hole(-hx, h - e), hole(hx, h - e)]
        p.panels = [backPanel]
        let right = p.add(0, side: 1, rect(h, d), fold: 90, 0.24, 0.36)
        let front = p.add(right, side: 2, rect(h, w), fold: 90, 0.3, 0.44, holes: [hole(e, w / 2 - hx), hole(e, w / 2 + hx)])
        let left = p.add(0, side: 3, rect(h, d - 0.4), fold: 90, 0.17, 0.3)
        // the tab ends below the hem of the front
        p.add(left, side: 2, tab(h - hem, min(tabWidth(w, d * 2), 16), 1, slant: 0.5), fold: 90, 0.16, 0.26, .glue, layer: 1)
        let holes = [hole(w / 2 - hx, e), hole(w / 2 + hx, e)]
        p.add(0, side: 2, rect(w, hem, i), fold: 179.6, 0.02, 0.16, .flap, layer: -1, holes: holes)
        p.add(right, side: 3, rect(d, hem, i), fold: 179.6, 0.02, 0.16, .flap, layer: -1)
        p.add(front, side: 3, rect(w, hem, i), fold: 179.6, 0.02, 0.16, .flap, layer: -1, holes: holes)
        p.add(left, side: 1, rect(d - 0.4, hem, i), fold: 179.6, 0.02, 0.16, .flap, layer: -1)
        glued(&p, back: 0, right: right, front: front, left: left, w, d, min(d * 0.85, w * 0.45), i, 0.53, 0.77)
        p.over = [0.45...0.53, 0.79...0.9]
        // side folds, so the bag lies flat
        for (x, r) in [(w / 2 + d / 2, d / 2), (-w / 2 - d / 2 + 0.2, d / 2 - 0.2)] {
            p.creases.append((V2(x, h + hem), V2(x, h))); p.creases.append((V2(x, h), V2(x, r)))
            p.creases.append((V2(x - r, 0), V2(x, r))); p.creases.append((V2(x, r), V2(x + r, 0)))
        }
        p.stand = 90
        return p
    }

    static func envelope(_ s: BoxSpec) -> Piece {
        var p = Piece("box")
        let w = s.w + 7, h = s.h + 6, r = p.root(center(w, h)), side = min(w * 0.2, clamp(h * 0.13, 12, 26)), low = h * 0.91, high = h * 0.5 // narrow sides, so that a card fits on one sheet
        for e in [1, 3] { p.add(r, side: e, tab(h, side, 1.5, slant: 0.5), fold: 179.8, e == 1 ? 0.05 : 0.12, e == 1 ? 0.32 : 0.4, .glue, layer: -1) }
        // a point on an envelope that is nearly square, a straight edge on a long one
        func flap(_ depth: Double, _ cut: Double, lean: Double, round: Double) -> [V2] {
            let x0 = min(w / 2 - 0.5, depth * lean), a = V2(w - 1 - cut, 0), b = V2(w - x0, depth), c = V2(x0, depth), e = V2(1 + cut, 0)
            func soft(_ p: V2, _ m: V2, _ n: V2) -> [V2] {
                let q = min(round, w * 0.1, depth * 0.35), p0 = m + (p - m).unit * q, p2 = m + (n - m).unit * min(q, (n - m).length / 2)
                return (0...10).map { let x = Double($0) / 10; return p0 * ((1 - x) * (1 - x)) + m * (2 * x * (1 - x)) + p2 * (x * x) }
            }
            return [e, a] + soft(a, b, c) + Array(soft(e, c, b).reversed())
        }
        p.add(r, side: 0, flap(low, 0, lean: 0.05, round: 7), fold: 179.95, 0.42, 0.7, .flap, layer: -2)
        p.add(r, side: 2, flap(high, 0, lean: 1.02, round: 60), fold: 179.3, 0.72, 1, .flap, layer: -3)
        return p
    }

    static func ngon(_ name: String, _ n: Int, across: Double, _ h: Double, _ t: Double, _ a: Double, _ b: Double) -> Piece {
        var p = Piece(name)
        let k = max(3, n), r = p.root(Poly.regular(k, radius: across / 2 / cos(.pi / Double(k)))), l = p.side(r, 0), tw = min(tabWidth(h, l * 2), l * 0.5)
        for i in 0..<k {
            let wall = p.add(r, side: i, rect(l, h), fold: 90, at(0.1, a, b), at(0.8, a, b))
            p.add(wall, side: 1, wedgeTab(h, tw, wedge: 360 / Double(k), 0.4 + t / 2), fold: 360 / Double(k), at(0.05, a, b), at(0.5, a, b), .glue, layer: 1)
        }
        return p
    }

    /// How far below the tip of a triangle a hole for a ribbon goes: where 2.5 mm of card stay on either side.
    static func eyelet(_ l: Double, _ slant: Double, _ hole: Double) -> Double {
        let edge = (slant * slant + l * l / 4).squareRoot()
        return min(slant * 0.45, max(10, hole * 5, (hole + 2.5) * 2 * edge / l))
    }

    static func pyramid(_ s: BoxSpec) -> Piece {
        var p = Piece("box")
        let n = max(3, s.count), l = s.w + s.stock.mm, inr = l / 2 / tan(.pi / Double(n)), slant = (s.h * s.h + inr * inr).squareRoot()
        let r = p.root(Poly.regular(n, radius: l / 2 / sin(.pi / Double(n))))
        let up = atan2(s.h, inr), a = 2 * Double.pi / Double(n)
        let n1 = V3(sin(up), 0, cos(up)), n2 = V3(sin(up) * cos(a), sin(up) * sin(a), cos(up))
        let turn = acos(clamp(n1.dot(n2), -1, 1)) * 180 / .pi
        let edge = (slant * slant + l * l / 4).squareRoot(), hole = clamp(l * 0.03, 1.2, 2.5), tip = Self.eyelet(l, slant, hole)
        // the face next door, on which the tab is glued: its angles at the top and at the base
        let top = 2 * atan2(l / 2, slant), base = atan2(slant, l / 2)
        for i in 0..<n {
            let c = V2(l / 2, slant - tip)
            let holes = [Array(Poly.arc(c, hole, 0, 2 * .pi, steps: 20).dropLast())]
            let wall = p.add(r, side: i, [V2(0, 0), V2(l, 0), V2(l / 2, slant)], fold: 180 - up * 180 / .pi, 0.08, 0.95, holes: holes)
            // the tab stops short of the holes for the ribbon
            let stop = max(min(edge * 0.2, 18), min(edge * 0.6, tip + hole + 1.5)), corner = 360 - (180 - 360 / Double(n)) - 2 * atan2(slant, l / 2) * 180 / .pi
            let room: Double = 1 / tan(rad(clamp(corner - 4, 15, 60))), low: Double = max(room, 1.08 / tan(base))
            let high: Double = top < 1.4 ? max(1, 1.12 / tan(top)) : 1
            // it gets narrower where it would look out on the other side
            let most: Double = (edge - 2 - stop) * 0.9 / (low + high), usual: Double = min(tabWidth(edge, l), 12)
            let tw: Double = min(usual, most), from: Double = max(stop, high * 0.6)
            let shape: [V2] = [V2(from, 0), V2(edge - 2, 0), V2(edge - 2 - tw * low, tw), V2(from + tw * high, tw)]
            // not glued: the ribbon holds it, so it can be filled and opened again
            p.add(wall, side: 1, shape, fold: turn, 0.05, 0.6, .tuck, layer: 1)
            p.panels[p.panels.count - 1].held = (16, 0.2, 0.95)
        }
        return p
    }

    static func slice(_ s: BoxSpec) -> Piece {
        var p = Piece("box")
        let t = s.stock.mm, n = Double(max(5, s.count)), a = Double.pi / n, r = s.w + t, c = 2 * r * sin(a), h = s.h + 1.5 * t, i = 0.4 + t * 0.5
        let back = p.root([V2(-c / 2, 0), V2(c / 2, 0), V2(c / 2, h), V2(-c / 2, h)]), ext = 90 + a * 180 / .pi
        let right = p.add(back, side: 1, rect(h, r), fold: ext, 0.05, 0.26)
        p.add(back, side: 3, rect(h, r - 0.3), fold: ext, 0.16, 0.36)
        p.add(right, side: 2, tab(h, min(tabWidth(h, r), 12), 0.8 + t, slant: 0.5), fold: 180 - 2 * a * 180 / .pi, 0.05, 0.2, .glue, layer: 1)
        let tip = r * cos(a)
        for top in [false, true] {
            let x = top ? 0.76 : 0.45, y = top ? 1.0 : 0.66
            let lid = p.add(back, side: top ? 2 : 0, [V2(i, 0), V2(c - i, 0), V2(c / 2, tip - 2 * i)], fold: 90, at(0.3, x, y), y)
            let l = p.side(lid, 1), f = min(h * 0.4, 14)
            for e in [1, 2] {
                // the point of the slice is too narrow for a flap
                let q = l * 0.42, shape = e == 1 ? [V2(q, 0), V2(l - 1, 0), V2(l - 1 - f * 0.4, f), V2(q + f, f)] : [V2(1, 0), V2(l - q, 0), V2(l - q - f, f), V2(1 + f * 0.4, f)]
                let q2 = p.add(lid, side: e, shape, fold: 90, x, at(0.6, x, y), top ? .tuck : .glue, layer: 1.2)
                p.panels[q2].held = (22, at(0.4, x, y), y)
            }
        }
        p.stand = 90; p.over = [0.37...0.45, 0.67...0.76]
        return p
    }

    /// A ring of narrow strips: a cylinder, a cone or a cup. The seam is at the front, out of `n` strips the middle one stays put at the back.
    static func cone(_ name: String, _ lower: Double, _ upper: Double, _ h: Double, _ t: Double, _ a: Double, _ b: Double, teeth: Double = 0, teethFrom: Double = 0, teethTo: Double = 0, crest: ((Double) -> Double)? = nil) -> Piece {
        var p = Piece(name)
        let n = 36, r1 = lower < 1 ? 0 : lower / 2 + t / 2, r2 = upper < 1 ? 0 : upper / 2 + t / 2, da = 2 * Double.pi / Double(n)
        let slant = (h * h + (r1 - r2) * (r1 - r2)).squareRoot(), lean = atan2(r1 - r2, h)
        let b1 = 2 * Double.pi * r1 / Double(n), b2 = 2 * Double.pi * r2 / Double(n)
        let n1 = V3(cos(lean), 0, sin(lean)), n2 = V3(cos(lean) * cos(da), cos(lean) * sin(da), sin(lean))
        let turn = acos(clamp(n1.dot(n2), -1, 1)) * 180 / .pi
        // flat, the strips lie on a sector around `apex`; each takes the angle `step`
        let straight = abs(r1 - r2) < 0.05, wideUp = r2 > r1
        // a cup is a cone upside down: its apex lies below
        let far = straight ? 0 : slant * max(r1, r2) / abs(r1 - r2), step = straight ? 0 : max(b1, b2) / far
        func at(_ u: Double, _ up: Bool) -> V2 { // u counts strips from the middle one
            if straight { return V2(u * b1, up ? h : 0) }
            let q = up == wideUp ? far : far - slant, f = u * step
            return wideUp ? V2(q * sin(f), q * cos(f) - (far - slant)) : V2(q * sin(f), far - q * cos(f))
        }
        func rim(_ u: Double) -> V2 {
            let v = at(u, true)
            guard let c = crest else { return v }
            return v + (straight ? V2(0, 1) : (v - V2(0, wideUp ? slant - far : far)).unit * (wideUp ? 1 : -1)) * c(u)
        }
        func strip(_ m: Double) -> [V2] {
            let k = straight ? 1 : 4
            let foot = teeth > 0 ? 1 : k // teeth hang on straight lines
            var low = (0...foot).map { at(m - 0.5 + Double($0) / Double(foot), false) }, high = (0...k).map { at(m + 0.5 - Double($0) / Double(k), true) }
            // the upper edge goes up and down
            if crest != nil { high = (0...8).map { rim(m + 0.5 - Double($0) / 8) } }
            if r2 == 0 { high = [at(m, true)] }
            if r1 == 0 { low = [at(m, false)] }
            return low + high
        }
        func add(_ poly: [V2], _ parent: Int, _ u: Double, _ fold: Double, _ from: Double, _ to: Double, _ part: Part, layer: Double = 0) -> Int {
            var q = Panel(poly: Poly.area(poly) < 0 ? poly.reversed() : poly)
            q.parent = parent; q.hinge = part == .glue ? (poly[0], poly[3]) : (at(u, false), rim(u)); q.angle = fold; q.from = from; q.to = to; q.part = part; q.layer = layer; q.soft = true
            p.panels.append(q); return p.panels.count - 1
        }
        let mid = p.root(strip(0))
        var l = mid, r = mid, all = [(mid, 0.0)]
        for i in 1...(n / 2) {
            r = add(strip(Double(i)), r, Double(i) - 0.5, turn, a, b, .face); all.append((r, Double(i)))
            if i < n / 2 { l = add(strip(Double(-i)), l, Double(-i) + 0.5, turn, a, b, .face); all.append((l, Double(-i))) }
        }
        // the glue tab goes on where the last strip ends, and bends along
        let wide = clamp(min(lower, h) * 0.12, 6, 12) / max(b1, b2), end = Double(n) / 2 + 0.5
        let trim = min(3.0, slant * 0.04) / slant
        func inner(_ u: Double, _ k: Double) -> V2 { at(u, false) * (1 - k) + at(u, true) * k }
        let x = add([inner(end, trim), inner(end + wide / 2, trim * 2), inner(end + wide / 2, 1 - trim * 2), inner(end, 1 - trim)], r, end, turn, a, b, .glue, layer: teeth > 0 ? 1 : 1.2)
        _ = add([inner(end + wide / 2, trim * 2), inner(end + wide, trim * 4), inner(end + wide, 1 - trim * 4), inner(end + wide / 2, 1 - trim * 2)], x, end + wide / 2, turn * wide / 2, a, b, .glue, layer: teeth > 0 ? 1 : 1.2)
        if teeth > 0 {
            for (panel, m) in all {
                let p0 = at(m - 0.5, false), p1 = at(m + 0.5, false), u = (p1 - p0).unit, w = (p1 - p0).length, o = V2(u.y, -u.x)
                var q = Panel(poly: [p0 + u * (w * 0.04), p0 + u * (w * 0.2) + o * teeth, p1 - u * (w * 0.2) + o * teeth, p1 - u * (w * 0.04)])
                q.parent = panel; q.hinge = (p0 + u * (w * 0.04), p1 - u * (w * 0.04)); q.angle = 90; q.from = teethFrom; q.to = teethTo; q.part = .glue
                p.panels.append(q)
            }
        }
        p.stand = 90 + lean * 180 / .pi
        return p
    }

    static func round(_ s: BoxSpec) -> [Piece] {
        let t = s.stock.mm, gap = clearance(t), lidH = min(s.lid, s.h), teeth = clamp(s.w * 0.09, 5, 10) + max(0, t - 0.5)
        func disc(_ name: String, _ d: Double) -> Piece { var p = Piece(name); p.root(Poly.arc(V2(0, 0), d / 2, 0, 2 * .pi, steps: 72).dropLast()); return p }
        // where the strips overlap there is one more layer inside
        let lidIn = s.w + 3 * t + gap + 0.7
        var wall = cone("wall", s.w, s.w, s.h, t, 0.05, 0.36, teeth: teeth, teethFrom: 0.38, teethTo: 0.48)
        var bottom = disc("bottom", s.w - 0.6 - t * 0.4)
        var rim = cone("rim", lidIn, lidIn, lidH, t, 0.05, 0.36, teeth: teeth, teethFrom: 0.38, teethTo: 0.48)
        var top = disc("top", lidIn + t + 2 * s.stock.drawn)
        // half rolled, they are deeper than a ring
        wall.room = s.w * 1.22 + 2 * teeth; rim.room = lidIn * 1.22 + 2 * teeth
        bottom.place = Place(at: V3(0, 0, 0.8 + t), from: 0.5, to: 0.7, lift: s.h + 8, drop: 0.45)
        // the rim stands with its teeth at the top, its disc is turned over and lies on them
        rim.stand = -90
        // the lid sits off the middle by half of its glue tab, which lies at the seam
        let seam = 0.65 * s.stock.drawn
        rim.place = Place(at: V3(0, seam, s.h + t + 0.8 - lidH), from: 0.72, to: 1, lift: lidH + 8, drop: 0.32)
        top.place = Place(at: V3(0, seam, s.h + t + 0.95 + s.stock.drawn), turnX: 180, from: 0.5, to: 0.7, lift: max(lidH + 8, lidIn * 0.55), drop: 0.45, on: 2)
        return [wall, bottom, rim, top]
    }

    static func explosion(_ s: BoxSpec) -> [Piece] {
        let t = s.stock.mm, gap = clearance(t), i = s.w - 2 * t - 5, lidH = min(s.lid, s.h)
        func cross(_ name: String, _ w: Double, _ h: Double, _ a: Double, _ b: Double) -> Piece {
            var p = Piece(name)
            let r = p.root(center(w, w))
            for e in 0..<4 { p.add(r, side: e, rect(w, h, 0.3 + t * 0.5), fold: 90, a, b) }
            return p
        }
        let outer = cross("outer", s.w + t, s.h, 0.6, 0.74)
        var inner = cross("inner", i, s.h - 4, 0.43, 0.56)
        var lid = tray("lid", s.w + 5 * t + gap, s.w + 3 * t + gap, lidH + t / 2, t, 0.01, 0.24)
        inner.place = Place(at: V3(0, 0, t + 0.5), from: 0.26, to: 0.42, lift: 25, drop: 0.35)
        lid.place = Place(at: V3(0, 0, s.h + 1.5 * t - lidH + 0.4), turnX: 180, from: 0.77, to: 1, lift: lidH + 8, drop: 0.32)
        return [outer, inner, lid]
    }

    static func popcorn(_ s: BoxSpec) -> Piece {
        var p = Piece("box")
        let t = s.stock.mm, w = s.w + 3 * t, d = s.d + t, f = s.lid, slant = (s.h * s.h + f * f).squareRoot(), up = atan2(s.h, f)
        let r = p.root(center(w, d)), turn = acos(clamp(cos(up) * cos(up), -1, 1)) * 180 / .pi
        let edge = (slant * slant + f * f).squareRoot(), tw = tabWidth(edge, min(w, d))
        func wall(_ l: Double) -> [V2] { [V2(0, 0), V2(l, 0), V2(l + f, slant), V2(-f, slant)] }
        for e in [0, 2] {
            let x = p.add(r, side: e, wall(w), fold: up * 180 / .pi, 0.05, 0.55)
            let wedge = 90 - 2 * atan2(f, slant) * 180 / .pi, shape = wedgeTab(edge, tw, wedge: wedge, 1 + t)
            p.add(x, side: 1, shape, fold: turn, 0.25, 0.5, .glue, layer: 1)
            p.add(x, side: 3, shape.reversed().map { V2(edge - $0.x, $0.y) }, fold: turn, 0.25, 0.5, .glue, layer: 1)
        }
        for e in [1, 3] { p.add(r, side: e, wall(d), fold: up * 180 / .pi, 0.55, 1) }
        return p
    }

    static func divider(_ s: BoxSpec) -> [Piece] {
        let t = s.stock.mm, slot = t + 0.4, cols = max(2, s.count), rows = max(2, s.count2), w = s.w - 1, d = s.d - 1, h = s.h
        func strip(_ name: String, _ l: Double, _ cuts: Int, top: Bool) -> Piece {
            var p = Piece(name), a = [V2(0, 0)], b = [V2(l, h)]
            p.both = true
            for i in 1..<cuts {
                let x = l * Double(i) / Double(cuts)
                if !top { a += [V2(x - slot / 2, 0), V2(x - slot / 2, h / 2 + 0.5), V2(x + slot / 2, h / 2 + 0.5), V2(x + slot / 2, 0)] }
                let y = l - x
                if top { b += [V2(y + slot / 2, h), V2(y + slot / 2, h / 2 - 0.5), V2(y - slot / 2, h / 2 - 0.5), V2(y - slot / 2, h)] }
            }
            p.root(a + [V2(l, 0)] + b + [V2(0, h)])
            return p
        }
        var out: [Piece] = []
        for i in 1..<rows {
            var p = strip("long", w, cols, top: true)
            p.place = Place(at: V3(0, d * (Double(i) / Double(rows) - 0.5), 0), turnX: 90, from: 0.02 + 0.46 * Double(i - 1) / Double(rows - 1), to: 0.02 + 0.46 * Double(i) / Double(rows - 1), lift: h + 8, drop: 0.35)
            out.append(p)
        }
        for i in 1..<cols {
            var p = strip("short", d, rows, top: false)
            p.place = Place(at: V3(w * (Double(i) / Double(cols) - 0.5), 0, 0), turnX: 90, turnZ: 90, from: 0.5 + 0.5 * Double(i - 1) / Double(cols - 1), to: 0.5 + 0.5 * Double(i) / Double(cols - 1), lift: h + 8, drop: 0.45)
            out.append(p)
        }
        return out
    }
}
