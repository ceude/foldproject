import Foundation
import FoldCore

/// Two short films that tell a story instead of showing a product: a present for somebody who wanted none, and an order with a note.
/// The boxes are the templates of the app, the pictures and notes in them are made here. Words, messages, the phone and the sounds come from tools/reel.py.
public enum Story {
    static func part(_ t: Double, _ a: Double, _ b: Double) -> Double { Reel.part(t, a, b) }
    static func soft(_ x: Double) -> Double { Reel.soft(x) }
    static func mix(_ a: Double, _ b: Double, _ k: Double) -> Double { a + (b - a) * k }

    // MARK: cards

    /// A flat piece of paper with something on it, seen from above.
    struct Leaf { var rig: Rig, print: Print?, art: Art, ink: RGB?, w: Double, h: Double }
    static func leaf(_ w: Double, _ h: Double, r: Double = 1.2, _ paper: Paper, _ ink: RGB, _ solid: [[V2]] = [], _ light: [[V2]] = []) -> Leaf {
        var p = Piece("leaf"), ring: [V2] = []
        for (k, m) in [V2(w / 2 - r, h / 2 - r), V2(-w / 2 + r, h / 2 - r), V2(-w / 2 + r, -h / 2 + r), V2(w / 2 - r, -h / 2 + r)].enumerated() { ring += Poly.arc(m, r, Double(k) * .pi / 2, Double(k + 1) * .pi / 2, steps: 3) }
        p.root(ring)
        // it lies on its face, so what is drawn is seen from behind
        let rig = Rig([p]), back = { (q: [V2]) in q.map { V2(-$0.x, $0.y) } }, a = solid.map(back), b = light.map(back)
        return Leaf(rig: rig, print: solid.isEmpty && light.isEmpty ? nil : Print(rig) { _, _, _ in (a, b) }, art: Art(paper), ink: ink, w: w, h: h)
    }
    static func lay(_ l: Leaf, _ m: Move, _ z: Double) -> Prop {
        var p = Prop(l.rig, l.art, .paper, print: l.print); p.ink = l.ink; p.through = true
        p.pose = m.after(.shift(V3(0, 0, z))).after(.around(V3(0, 1, 0), .pi)); return p
    }
    static let pen = RGB(0x24336B)
    static func disc(_ x: Double, _ y: Double, _ r: Double) -> [V2] { Poly.arc(V2(x, y), r, 0, 2 * .pi, steps: 40).dropLast() }
    static func rect(_ x: Double, _ y: Double, _ w: Double, _ h: Double, turn: Double = 0) -> [V2] {
        let c = cos(rad(turn)), s = sin(rad(turn)); return [(-w, -h), (w, -h), (w, h), (-w, h)].map { V2(x + ($0.0 * c - $0.1 * s) / 2, y + ($0.0 * s + $0.1 * c) / 2) }
    }
    static func heart(_ x: Double, _ y: Double, _ r: Double) -> [V2] {
        (0..<40).map { let a = Double($0) / 40 * 2 * .pi; return V2(x + 16 * pow(sin(a), 3) * r / 16, y + (13 * cos(a) - 5 * cos(2 * a) - 2 * cos(3 * a) - cos(4 * a) + 2) * r / 16) }
    }

    /// An instant picture: white card, a picture cut from two papers, a line underneath.
    struct Shot { var card: Leaf, picture: Leaf }
    static func instant(_ words: String, _ paper: Paper, _ ink: RGB, _ solid: [[V2]], _ light: [[V2]]) -> Shot {
        Shot(card: leaf(82, 88, .white, pen, Hand.write(words, 17, V2(0, -36))), picture: leaf(72, 62, r: 0.6, paper, ink, solid, light))
    }
    static func put(_ s: Shot, _ m: Move, _ z: Double) -> [Prop] { [lay(s.card, m, z), lay(s.picture, m.after(.shift(V3(0, 7, 0))), z + 0.47)] }
    static let shots: [Shot] = {
        // two people on a hill, under a moon
        func person(_ x: Double, _ s: Double) -> [[V2]] { [disc(x, -3 + 3 * s, 4.6), [V2(x - 7, -24), V2(x - 6.4, -12), V2(x - 3, -7.5), V2(x + 3, -7.5), V2(x + 6.4, -12), V2(x + 7, -24)]] }
        let hill = (0...30).map { let x = -36 + Double($0) * 2.4; return V2(x, -19 + 5 * cos(x / 36 * 1.4)) } + [V2(36, -31), V2(-36, -31)]
        let stars = [(-27.0, 20.0), (-14, 25), (-4, 14), (8, 26), (-31, 6), (30, 3)].map { disc($0.0, $0.1, 0.9) }
        // a pizza that was in for too long
        var pizza: [V2] = [V2(2, -2)]; pizza += Poly.arc(V2(2, -2), 23, rad(62), rad(385), steps: 60)
        let spots = [(-8.0, 6.0), (-10, -8), (4, -15), (13, -7), (-1, -4)].map { disc($0.0, $0.1, 3.6) }
        func smoke(_ x: Double) -> [V2] { let q = (0...16).map { let y = 12 + Double($0) * 0.95; return V2(x + 2 * sin(y * 0.75), y) }; return q.map { $0 + V2(-0.8, 0) } + q.reversed().map { $0 + V2(0.8, 0) } }
        // a tape
        let tape = [rect(0, 0, 56, 36), rect(0, 5, 46, 17).reversed()].map { Array($0) }
        let reel = { (x: Double) -> [[V2]] in [disc(x, 5, 6.2)] + (0..<3).map { rect(x, 5, 1.6, 9, turn: Double($0) * 60) } }
        // a clock at nine and somebody who sleeps
        let hands = [rect(0 - 4.4, 6, 9, 2), rect(0, 6 + 6.4, 2, 13)]
        return [
            instant("first date", .navy, RGB(0xF6E7C8), [disc(18, 16, 8)] + stars + person(-7.6, 1) + person(6.4, 0), [hill]),
            instant("burnt pizza", .sun, RGB(0x3A2420), [pizza], [smoke(10), smoke(17), smoke(24)] + spots.map { $0.map { V2($0.x, $0.y) } }),
            instant("our song", .rose, RGB(0xFFF4E2), [ring(tape[0], tape[1]), rect(0, -11, 26, 3)] + reel(-13) + reel(13), []),
            instant("asleep by 9", .lilac, RGB(0x2C2A5C), [ringed(0, 6, 20, 17.4)] + hands + Hand.write("z", 15, V2(24, 14)) + Hand.write("z", 21, V2(29, 21)), [disc(0, 6, 17.4)]),
        ]
    }()
    /// An outline with a hole: out to it and back.
    static func ring(_ a: [V2], _ b: [V2]) -> [V2] { a + [a[0]] + b + [b[0], a[0]] }
    static func ringed(_ x: Double, _ y: Double, _ r: Double, _ q: Double) -> [V2] { ring(disc(x, y, r), disc(x, y, q).reversed()) }

    static let coupons: [Leaf] = [
        ("breakfast", "in bed", Paper.sun), ("your movie", "tonight", .sky), ("no dishes", "all week", .mint), ("back rub,", "20 minutes", .blush),
    ].map { leaf(82, 62, $0.2, pen, Hand.write("good for one", 12, V2(0, 20)) + Hand.write($0.0, 21, V2(0, -4), within: 66) + Hand.write($0.1, 21, V2(0, -21), within: 66) + [rect(0, 15.4, 62, 0.7)], []) }
    static let note = leaf(80, 80, .white, RGB(0xC2274F), Hand.write("I didn't", 25, V2(-2, 16), tilt: 2) + Hand.write("buy", 25, V2(-2, -3), tilt: 2) + Hand.write("anything.", 25, V2(-2, -22), tilt: 2, within: 64) + [heart(29, 1, 4.4)], [])

    // MARK: the box that falls open

    static let spec = BoxSpec(.explosion, 100, 0, 100, lid: 28), parts = Drafter.build(spec), art = Art(.black, .hearts, .rose)
    private static let prints = parts.map { Print(Rig([$0]), art) }
    /// One of its two crosses with every wall at its own angle; the middle stays where it is, `z` above the table.
    struct Cross {
        var prop: Prop, frames: [Move], middles: [V2]
        /// A place on the inside of a wall (1 front, 2 right, 3 back, 4 left; 0 is the middle), upright for somebody in front of it once all lies flat.
        func at(_ n: Int, _ d: V2 = V2(0, 0), tilt: Double = 0) -> Move { frames[n].after(.shift(V3(middles[n].x + d.x, middles[n].y + d.y, 0))).after(.around(V3(0, 0, 1), rad(tilt))) }
    }
    static func cross(_ i: Int, _ angles: [Double], z: Double, at: V2 = V2(0, 0), turn: Double = 0) -> Cross {
        var p = parts[i]; for k in 0..<4 { p.panels[k + 1].angle = angles[k]; p.panels[k + 1].from = 0; p.panels[k + 1].to = 1 }
        p.place = Place(from: 0, to: 1)
        let rig = Rig([p]), all = rig.panels(at: 1, hand: Stock.card.hand)[0]
        var frames = zip(p.panels, all).map { (panel, q) -> Move in
            let a = panel.poly[0], d1 = panel.poly[1] - a, d2 = panel.poly[2] - a, D1 = q[1] - q[0], D2 = q[2] - q[0], det = d1.cross(d2)
            var m = Move(); m.ex = (D1 * d2.y - D2 * d1.y) * (1 / det); m.ey = (D2 * d1.x - D1 * d2.x) * (1 / det); m.ez = m.ex.cross(m.ey); m.o = q[0] - m.ex * a.x - m.ey * a.y; return m
        }
        let c = frames[0](V3(0, 0, 0)), to = Move.shift(V3(at.x, at.y, z)).after(.around(V3(0, 0, 1), rad(turn))).after(.shift(V3(-c.x, -c.y, -c.z)))
        frames = frames.map { to.after($0) }
        var prop = Prop(rig, art, .card, print: prints[i]); prop.pose = to; prop.through = true
        return Cross(prop: prop, frames: frames, middles: p.panels.map { let b = Box2($0.poly)!; return b.center })
    }
    private static let lidRig: Rig = { var p = parts[2]; p.place = Place(turnX: 180, from: 0, to: 0.5); return Rig([p]) }(), lidPrint = Print(lidRig, art)
    static func lid(_ up: V3, tilt: Double = 0) -> Prop {
        var p = Prop(lidRig, art, .card, print: lidPrint); p.through = true
        p.pose = Move.shift(V3(0, 0, top) + up).after(.around(V3(0, 1, 0), rad(tilt), at: V3(0, 0, 14))); return p
    }
    /// The lid stands with its rim this high when it is on.
    static let base = 0.5, top = base + spec.h + 1.5 * Stock.card.mm - spec.lid + 0.6
    /// How a wall falls that nobody holds: slowly at first, and it comes down on its own air.
    static func fall(_ t: Double, _ d: Double) -> Double {
        if t <= 0 { return 90 }
        if t < d { return 90 * (1 - (cosh(3.2 * t / d) - 1) / (cosh(3.2) - 1)) }
        return 2.6 * exp(-(t - d) * 11) * abs(sin((t - d) * 15))
    }
    static let late = [0.0, 0.07, 0.03, 0.1], tilts = [-2.0, 1.5, 2.5, -1.5]
    /// Something small that is put down by hand: from above and a little turned.
    static func drop(_ m: Move, _ u: Double, high: Double = 120, turn: Double = 14) -> Move {
        let r = pow(1 - u, 2.2); return Move.shift(V3(26 * r, -10 * r, high * r)).after(m).after(.around(V3(0, 0, 1), rad(turn * r))).after(.around(V3(1, 0.4, 0), rad(16 * r)))
    }

    static let pink = Ground.sheet(RGB(0xF0A0AD))
    /// When things happen, for the sounds as well.
    public static let landing = [7.35, 8.05, 8.75, 9.45]

    static func gift(_ t: Double, _ k: Double) -> (Photo, [Reel.Mark]) {
        let flat = [0.0, 0, 0, 0]
        if t < 5.5 { // the pictures are lying about while the two write to each other
            let u = min(t, 3.4), places: [(V2, Double)] = [(V2(-52, 46), 9), (V2(47, 52), -7), (V2(-46, -52), -12), (V2(56, -47), 6)]
            var all: [Prop] = []
            for (n, p) in places.enumerated() { all += put(shots[n], Move.shift(V3(p.0.x, p.0.y, 0)).after(.around(V3(0, 0, 1), rad(p.1))), 0.5 + (n == 3 ? 0 : 0)) }
            return (Reel.photo(all, pink, k, yaw: -3 + 1.6 * u, pitch: 60, look: V3(2, 0, 0), scale: 4.5 + 0.1 * u, at: V2(540, 1270), dist: 1000), [])
        }
        if t < 9.8 { // the template, and the pictures go on its walls
            let u = t - 5.5, c = cross(0, flat, z: base)
            var all = [c.prop]
            for (n, w) in [1, 2, 3, 4].enumerated() { let v = part(t, landing[n] - 0.42, landing[n]); if v > 0 { all += put(shots[n], drop(c.at(w, tilt: tilts[n]), v), 0.1) } }
            let p = Reel.photo(all, pink, k, yaw: 0, pitch: 66, look: V3(0, 0, 0), scale: 3.12 + 0.03 * u, at: V2(540, 1090), dist: 1300)
            let on = 1 - part(u, 1.42, 1.65), l = parts[0].lines(), draw = part(u, 0.1, 0.55), cut = part(u, 0.5, 1.2)
            func marks(_ q: [[V2]], _ kind: String, _ to: Double) -> [Reel.Mark] {
                q.map { r in Reel.Mark(kind: kind, p: Reel.upTo(r, zip(r, r.dropFirst()).reduce(0) { $0 + ($1.1 - $1.0).length } * to).map { let s = Reel.seen(c.frames[0](V3($0.x, $0.y, 0.2)), p); return [s.x, s.y] }, text: nil, on: on) }
            }
            return (p, on <= 0 ? [] : (draw > 0 ? marks(l.folds, "fold", draw) : []) + (cut > 0 ? marks(l.cuts, "cut", cut) : []))
        }
        if t < 12.5 { // the second one goes in, both close, the lid goes on
            let u = t - 9.8, come = part(u, 0, 0.5), inA = 90 * soft(part(u, 0.55, 1.15)), outA = (0..<4).map { 90 * soft(part(u, 0.95 + late[$0], 1.6 + late[$0])) }, shut = part(u, 1.55, 2.3), m = soft(part(u, 0.3, 2.1))
            let o = cross(0, outA, z: base); var all = [o.prop]
            for n in 0..<4 { all += put(shots[n], o.at(n + 1, tilt: tilts[n]), 0.1) }
            if come > 0 { all += second([Double](repeating: inA, count: 4), up: 240 * pow(1 - come, 2.2)) }
            if shut > 0 { all.append(lid(V3(0, 0, 260 * pow(1 - shut, 2.6)))) }
            return (Reel.photo(all, pink, k, yaw: 26 * m, pitch: mix(66, 32, m), look: V3(0, 0, 46 * m), scale: mix(3.25, 5.0, soft(part(u, 0.9, 2.3))), at: V2(540, mix(1090, 1080, m)), dist: 1300), [])
        }
        // his birthday: the lid comes off, the walls fall, and then the walls inside
        let u = min(t, 18.4) - 12.5, off = part(u, 0.75, 1.5), first = u - 1.0, then = u - 3.05, back = soft(part(u, 0.8, 1.9)), near = soft(part(u, 3.3, 4.5))
        let o = cross(0, late.map { fall(first - $0, 0.62) }, z: base); var all = [o.prop]
        for n in 0..<4 { all += put(shots[n], o.at(n + 1, tilt: tilts[n]), 0.1) }
        all += second([0.06, 0, 0.1, 0.03].map { fall(then - $0, 0.55) }, up: 0)
        // straight up until it is clear of the walls, then away to the side
        if off < 1 { let e = off * off * (3 - 2 * off), side = pow(max(0, off - 0.32) / 0.68, 1.7); all.append(lid(V3(340 * side, 50 * side, 150 * e), tilt: 14 * side)) }
        return (Reel.photo(all, pink, k, yaw: mix(mix(26 - 2 * min(u, 0.8), 9, back), 0, near), pitch: mix(mix(32, 50, back), 66, near), look: V3(0, 0, mix(mix(46, 24, back), 0, near)),
                           scale: mix(mix(5.0 + 0.1 * min(u, 0.8), 3.15, back) + 0.05 * max(0, min(u, 3.3) - 1.9), 3.42, near), at: V2(mix(540, 530, near), mix(1080, 1090, near)), dist: 1300), [])
    }
    /// The box inside the box, with four coupons and the note.
    static func second(_ angles: [Double], up: Double) -> [Prop] {
        let c = cross(1, angles, z: base + 1.7 + up); var all = [c.prop, lay(note, c.at(0, tilt: 2), 0.1)]
        for n in 0..<4 { all.append(lay(coupons[n], c.at(n + 1, V2(0, 0), tilt: -tilts[n]), 0.1)) }
        return all
    }

    // MARK: an order with a note

    static let blue = Ground.sheet(RGB(0x9CC7E6)), jarR = 34.0, jarH = 76.0
    static func tube(_ r: Double, _ h: Double, _ n: Int = 40) -> Piece {
        var p = Piece("tube"); let c = 2 * r * sin(.pi / Double(n))
        var last = p.root([V2(0, 0), V2(c, 0), V2(c, h), V2(0, h)])
        for i in 1..<n { last = p.add(last, side: i == 1 ? 1 : 2, [V2(0, 0), V2(h, 0), V2(h, c), V2(0, c)], fold: 360 / Double(n), 0, 0.9, soft: true) }
        p.stand = 90; return p
    }
    static let jar: [(rig: Rig, art: Art, print: Print?, ink: RGB?, z: Double)] = {
        let wall = Rig([tube(jarR, jarH)]), long = 2 * jarR * .pi, b = V2(long / 2, 0)
        let label = Hand.write("honey", 27, b + V2(0, 42)) + Hand.write("+ fig", 24, b + V2(0, 27)) + [rect(b.x, 21, 30, 0.8)] + Hand.write("poured by hand", 10.5, b + V2(0, 12))
        let words = Print(wall) { _, _, _ in (label.map { $0.map { V2(long - $0.x, $0.y) } }, []) }
        func flat(_ r: Double, hole: Double) -> Rig { var p = Piece("ring"); p.root(Poly.arc(V2(0, 0), r, 0, 2 * .pi, steps: 60).dropLast()); if hole > 0 { p.panels[0].holes = [Array(Poly.arc(V2(0, 0), hole, 0, 2 * .pi, steps: 60).dropLast().reversed())] }; return Rig([p]) }
        return [(wall, Art(.cream), words, RGB(0x7A4A22), 0), (Rig([tube(jarR - 2.6, jarH - 0.2)]), Art(.cream), nil, nil, 0), (flat(jarR + 0.2, hole: jarR - 2.7), Art(.cream), nil, nil, jarH + 0.3),
                (flat(jarR - 2.8, hole: 0), Art(.cream), nil, nil, jarH - 8), (Rig([tube(0.9, 7, 8)]), Art(.black), nil, nil, jarH - 7.6)]
    }()
    static func candle(_ at: V3, turn: Double = 0) -> [Prop] { jar.map { var p = Prop($0.rig, $0.art, .card, fold: 1, at: at + V3(0, 0, $0.z), turn: turn - 1, print: $0.print); p.ink = $0.ink; p.through = true; return p } }

    static let round = BoxSpec(.round, 76.2, 0, 88.9, lid: 30), roundArt = Art(.sun, .hearts, .white)
    static let roundRig = Rig(Drafter.build(round)), roundPrint = Print(roundRig, roundArt)
    static let brown = Rig(Drafter.build(BoxSpec(.gift, 96, 96, 92, lid: 34, stock: .kraft)))
    static let tag = leaf(60, 38, r: 3, .white, RGB(0xC2274F), Hand.write("Happy 70th,", 14, V2(0, 4)) + Hand.write("Mom", 18, V2(0, -11)), [])
    /// Three more orders. Only boxes that the app had from the start.
    static let next: [(rig: Rig, art: Art, print: Print?, stock: Stock, show: Double, yaw: Double, ground: RGB)] = [
        (BoxSpec(.drawer, 66, 92, 30), Art(.navy, .stars, .sun), 0xF2C14E), (BoxSpec(.hex, 86, 0, 46, lid: 24, count: 6), Art(.white, .hearts, .rose), 0x8FB59A), (BoxSpec(.pillow, 92, 34, 120), Art(.white, .stripes, .rose), 0xC3B1E8),
    ].map { let i = Catalog.info($0.0.style), r = Rig(Drafter.build($0.0)); return (r, $0.1, Print(r, $0.1), $0.0.stock, i.show, i.yaw, RGB(UInt32($0.2))) }

    /// The candle, the note, the lid: when they are down.
    public static let packed = [11.5, 12.0, 13.0]
    static func order(_ t: Double, _ k: Double) -> (Photo, [Reel.Mark]) {
        if t < 9.2 { // the candle; a brown box stands next to it for a moment
            let come = part(t, 3.35, 3.95), go = part(t, 5.1, 5.6), x = 46 + 330 * pow(1 - come, 2.4) + 420 * pow(go, 2.2), side = soft(part(t, 3.3, 4.0)) * (1 - soft(part(t, 5.1, 5.9)))
            var all = candle(V3(-48 * side, 0, 0.5), turn: 8 - 2 * min(t, 6))
            if come > 0, go < 1 { all.append(Prop(brown, Art(.kraft), .kraft, fold: 1, at: V3(x + 6, 6, 0.5), turn: 10, print: nil)) }
            return (Reel.photo(all, blue, k, yaw: 14, pitch: 24, look: V3(0, 0, 38), scale: mix(5.2 + 0.08 * min(t, 3), 3.95, side), at: V2(540, mix(1240, 1180, side)), dist: 900), [])
        }
        if t < 15.2 { // the box for it
            let u = t - 9.2, f = u < 1.7 ? 0.7 * part(u, 0, 1.6) : 0.7, shut = part(u, 3.0, 3.8), m = soft(part(u, 0.2, 1.9)), over = soft(part(u, 1.5, 2.2)), c = part(u, 1.75, 2.3), d = part(u, 2.35, 2.8), near = soft(part(u, 3.0, 4.2))
            let fold = shut > 0 ? 0.72 + 0.28 * shut : f
            var b = Prop(roundRig, roundArt, round.stock, fold: fold, print: roundPrint); b.through = true
            let space = roundRig.panels(at: fold, hand: round.stock.hand)[0].flatMap { $0 }, mid = V3((space.map(\.x).min()! + space.map(\.x).max()!) / 2, (space.map(\.y).min()! + space.map(\.y).max()!) / 2, 0)
            b.at = V3(-mid.x, -mid.y, 0.5)
            var all = [b]
            if c > 0 { all += candle(V3(0, 0, 2.6 + 260 * pow(1 - c, 2.2)), turn: 0) }
            if d > 0 { all.append(lay(tag, drop(Move.shift(V3(0, 0, jarH + 3.7)).after(.around(V3(0, 0, 1), rad(25))), d), 0.1)) }
            return (Reel.photo(all, blue, k, yaw: mix(8, 24, m) + 1.4 * u, pitch: mix(mix(62, 42, m), 30, near), look: V3(mix(0, 0, over), 0, mix(10, 44, m)), scale: mix(mix(2.3, 4.7, over), 6.2, near) , at: V2(540, 1130), dist: 1300), [])
        }
        let u = min(t - 15.2, 2.499) / 2.5 * 3, i = Int(u), v = u - Double(i), s = next[i], e = 1 - pow(1 - v, 3)
        var p = Photo([Prop(s.rig, s.art, s.stock, fold: mix(max(0.3, s.show - 0.16), s.show, e), print: s.print)], w: Int(1080 * k), h: Int(1920 * k), room: Box2(V2(120, 640) * k, V2(960, 1500) * k))
        p.ground = .sheet(s.ground); p.camera = Camera(yaw: s.yaw - 10 + 14 * v, pitch: 27); p.margin = 0.02
        return (p, [])
    }
    /// Everything at one moment, for measuring. What lies on each other has a gap of its own, so nothing may touch.
    public static func scene(_ name: String, _ t: Double) -> [(name: String, prop: Prop)] {
        (name == "gift" ? gift(t, 1) : order(t, 1)).0.props.enumerated().map { ("\($0.offset) \($0.element.rig.pieces[0].name)", $0.element) }
    }
}
