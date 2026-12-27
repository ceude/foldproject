import Foundation
import FoldCore

/// Two short upright films for TikTok and Reels, drawn by the engine of the app: one for people who ship what they make, one for people with a cutting machine.
/// The pictures come from here, words and sounds from tools/reel.py. Cuts fall on a beat of half a second.
public enum Reel {
    public static let w = 1080.0, h = 1920.0, fps = 30.0
    public static let names = ["etsy", "cricut", "gift", "order"]
    public static func seconds(_ name: String) -> Double { ["etsy": 16, "gift": 24.2, "order": 21.4][name] ?? 16.5 }

    /// What is drawn over a picture, in its points.
    public struct Mark: Codable { public var kind: String, p: [[Double]], text: String?, on: Double }

    static let blush = RGB(0xE8AA9F), green = Opening.table
    static func part(_ t: Double, _ a: Double, _ b: Double) -> Double { min(1, max(0, (t - a) / (b - a))) }
    static func soft(_ x: Double) -> Double { x * x * x * (x * (6 * x - 15) + 10) }
    static func out(_ x: Double) -> Double { 1 - pow(1 - x, 3) }
    static func mix(_ a: Double, _ b: Double, _ k: Double) -> Double { a + (b - a) * k }

    // MARK: things that are not boxes

    /// A block with round corners, standing: a bar of soap, the blade of a cutting machine.
    static func bar(_ w: Double, _ d: Double, _ h: Double, r: Double) -> Rig {
        let n = 5, turn = 90.0 / Double(n), c = 2 * r * sin(rad(turn / 2))
        func rect(_ l: Double) -> [V2] { [V2(0, 0), V2(h, 0), V2(h, l), V2(0, l)] }
        var wall = Piece("wall")
        var last = wall.root([V2(0, 0), V2(w - 2 * r, 0), V2(w - 2 * r, h), V2(0, h)]), side = 1
        for flat in [d - 2 * r, w - 2 * r, d - 2 * r, 0] {
            for i in 0..<n { last = wall.add(last, side: side, rect(c), fold: i == 0 ? turn / 2 : turn, 0, 0.9, soft: true); side = 2 }
            if flat > 0 { last = wall.add(last, side: 2, rect(flat), fold: turn / 2, 0, 0.9, soft: true) }
        }
        wall.stand = 90
        var top = Piece("top"), ring: [V2] = []
        for (k, m) in [V2(w / 2 - r, d / 2 - r), V2(-w / 2 + r, d / 2 - r), V2(-w / 2 + r, -d / 2 + r), V2(w / 2 - r, -d / 2 + r)].enumerated() {
            ring += Poly.arc(m, r, Double(k) * .pi / 2, Double(k + 1) * .pi / 2, steps: n)
        }
        top.root(ring); top.place = Place(at: V3(0, 0, h), turnX: 180, from: 0, to: 0.9)
        return Rig([wall, top])
    }
    static let soap = V3(81.6, 56.2, 25), soapRig = bar(81.6, 56.2, 25, r: 7), soapPrint = Print(soapRig, Art(.lilac, .waves, .white))
    static func soap(_ at: V3, _ turn: Double = 0) -> Prop { var p = Prop(soapRig, Art(.lilac, .waves, .white), .card, at: at, turn: turn, print: soapPrint); p.through = true; return p }

    static func seen(_ v: V3, _ p: Photo) -> V2 {
        let l = p.led!, yaw = rad(p.camera.yaw), pitch = rad(p.camera.pitch)
        let right = V3(cos(yaw), sin(yaw), 0), away = V3(-sin(yaw) * cos(pitch), cos(yaw) * cos(pitch), -sin(pitch)), up = right.cross(away)
        let q = v - l.c, k = l.dist / (l.dist + q.dot(away)); return V2(q.dot(right) * k * l.scale + l.at.x, -q.dot(up) * k * l.scale + l.at.y)
    }
    static func photo(_ props: [Prop], _ ground: Ground, _ k: Double, yaw: Double, pitch: Double, look: V3, scale: Double, at: V2 = V2(540, 1060), dist: Double = 1000) -> Photo {
        var p = Photo(props, w: Int(w * k), h: Int(h * k)); p.ground = ground; p.camera = Camera(yaw: yaw, pitch: pitch)
        p.led = Led(c: look, scale: scale * k, at: at * k, dist: dist); return p
    }
    private static func lines(_ p: Photo, _ all: [(cut: Bool, p: [V2], l: Double)], _ on: Double = 1) -> [Mark] {
        all.map { m in Mark(kind: m.cut ? "cut" : "fold", p: m.p.map { let q = seen(V3($0.x, $0.y, 0.2), p); return [q.x, q.y] }, text: nil, on: on) }
    }
    private static func middle(_ r: Rig, _ piece: Int, _ fold: Double) -> V3 { let q = r.panels(at: fold)[piece][0]; return q.reduce(V3(0, 0, 0), +) * (1 / Double(q.count)) }

    /// One picture and what is drawn over it; `k` is pixels per point.
    public static func shot(_ name: String, _ t: Double, _ k: Double) -> (photo: Photo, marks: [Mark]) {
        switch name {
        case "gift": t < 20.5 ? Story.gift(t, k) : (end(t - 20.5, k), [])
        case "order": t < 17.7 ? Story.order(t, k) : (end(t - 17.7, k), [])
        case "etsy": etsy(t, k)
        default: cricut(t, k)
        }
    }

    // MARK: for people who ship what they make

    static let far = Rig(Drafter.build(BoxSpec(.mailer, 250, 176, 78, stock: .eflute)))
    static let fit = BoxSpec(.gift, 3.25 * 25.4, 2.25 * 25.4, 25.4, lid: 15), fitRig = Rig(Drafter.build(fit))
    static func box(only: Int?, fold: Double = 1, at: V3 = V3(0, 0, 0)) -> Prop {
        var p = Prop(fitRig, Art(.sun), fit.stock, fold: fold, at: at, print: nil); p.only = only; p.through = true; return p
    }
    /// Where the rest of the batch comes down, and when.
    public static let batch: [(at: V2, from: Double)] = {
        var all: [(V2, Double)] = []
        for y in -3...4 { for x in -2...2 where x != 0 || y != 0 { all.append((V2(Double(x) * 104, Double(y) * 80), Double(abs(x)) * 0.09 + Double(abs(y)) * 0.13)) } }
        return all.map { (at: $0.0, from: $0.1) }
    }()

    private static func etsy(_ t: Double, _ k: Double) -> (Photo, [Mark]) {
        let ground = Ground.sheet(blush)
        if t < 2.5 { // a small thing in a large box: it slides from wall to wall and hits one on every beat
            let beat = t * 2, n = floor(beat), u = beat - n, dir = Int(n) % 2 == 0 ? 1.0 : -1.0, go = u < 0.8 ? soft(u / 0.8) : 1
            let turn = 7 * sin(t * 5.1), room = 250.0 / 2 - (82 * cos(rad(turn)) + 57 * abs(sin(rad(turn)))) / 2 - 2
            let hit = u < 0.75 ? dir * -5 * exp(-(u + 0.25) * 6) * cos((u + 0.25) * 20) : dir * 5 * exp(-(u - 0.75) * 6) * cos((u - 0.75) * 20)
            let fold = 0.845, c = middle(far, 0, fold), a = rad(16), x = dir * mix(-1, 1, go) * room, y = 14 * sin(t * 3.3)
            func put(_ v: V2) -> V3 { V3(v.x * cos(a) - v.y * sin(a), v.x * sin(a) + v.y * cos(a), 0) }
            let b = Prop(far, Art(.kraft), .eflute, fold: fold, at: put(V2(hit - c.x, -c.y)), turn: 16, print: nil)
            let s = soap(put(V2(x + hit, y)) + V3(0, 0, 2.2), 16 + turn)
            return (photo([b, s], ground, k, yaw: 38, pitch: 46 + t, look: V3(0, 30, 50), scale: 2.62 + 0.06 * t, at: V2(550, 1050)), [])
        }
        if t < 7.5 { // its size
            let u = t - 2.5, p = photo([soap(V3(-600 * pow(part(u, 2.45, 2.85), 2), 0, 0))], ground, k, yaw: 28 + 3 * u, pitch: 38, look: V3(0, 0, 10), scale: 6.1 + 0.1 * min(u, 2.5), at: V2(550, 1010), dist: 900)
            func dim(_ a: V3, _ b: V3, _ s: String, _ from: Double) -> Mark { let q = [a, b].map { seen($0, p) }; return Mark(kind: "dim", p: q.map { [$0.x, $0.y] }, text: s, on: out(part(u, from, from + 0.3))) }
            let x = soap.x / 2, y = soap.y / 2
            return (p, u > 2.45 ? [] : [dim(V3(-x, -y - 9, 0), V3(x, -y - 9, 0), "3.25 in", 0.25), dim(V3(x + 9, -y, 0), V3(x + 9, y, 0), "2.25 in", 0.75), dim(V3(-x - 5, -y - 3, 0), V3(-x - 5, -y - 3, soap.z), "1 in", 1.25)])
        }
        if t < 13 { // the box for it folds up around it, and then all the others
            let u = t - 7.5, rise = soft(part(u, 1.1, 2.25)), shut = part(u, 2.1, 3.0), z = 0.6 + 260 * pow(1 - shut, 2.6), back = soft(part(u, 3.3, 5.0))
            var props = [box(only: 0, fold: 0.6 * rise)]
            let fall = part(u, 0.35, 0.8); if u > 0.35 { props.append(soap(V3(0, 0, 0.7 + 200 * pow(1 - fall, 2.2)))) }
            if shut > 0 { props.append(box(only: 1, at: V3(0, 0, z - 0.6))) }
            for b in batch { let v = part(u, 3.4 + b.from, 4.15 + b.from); if v > 0 { props.append(box(only: nil, at: V3(b.at.x, b.at.y, 230 * pow(1 - v, 2.6)))) } }
            let p = photo(props, ground, k, yaw: mix(30, 24, back) + 3 * min(u, 3.3), pitch: mix(48, 40, soft(part(u, 1, 3))), look: V3(0, mix(0, 34, back), mix(4, 12, soft(part(u, 1, 2.4)))),
                          scale: mix(5.9, 2.55, back) + 0.1 * u, at: V2(540, mix(1040, 1100, back)), dist: 1100)
            // the lines are there first, then the soap comes down on them
            let on = 1 - part(u, 0.42, 0.6), l = fitRig.pieces[0].lines()
            return (p, on <= 0 ? [] : lines(p, l.folds.map { (false, $0.map { laid(fitRig, 0, $0) }, 0) } + l.cuts.map { (true, $0.map { laid(fitRig, 0, $0) }, 0) }, on))
        }
        return (end(t - 13, k), [])
    }

    /// The opening of the app, for the last picture.
    private static func end(_ t: Double, _ k: Double) -> Photo {
        let c = Opening.Cut(w: 390, h: 390 * h / w, head: 0, near: 1.75, start: V2(195, 330), far: 1.0, end: V2(188, 408))
        return Opening.shot(min(t, Opening.seconds) , c, w / 390 * k)
    }

    // MARK: for people with a cutting machine

    static func hexagon(_ w: Double) -> Rig { Rig(Drafter.build(BoxSpec(.hex, w, 0, 36, lid: 20, count: 6))) }
    static let wrong = hexagon(76), right = hexagon(76)
    /// The sheet they are cut from, 12 by 12 inches, and the same with the shapes gone.
    static let sheetMiddle: V2 = { let q = right.panels(at: 0).flatMap { $0 }.flatMap { $0 }; return Box2(q.map { V2($0.x, $0.y) })!.center }()
    static func laid(_ r: Rig, _ i: Int, _ v: V2) -> V2 { let a = r.panels(at: 0)[i][0][0], b = r.pieces[i].panels[0].poly[0]; return v + V2(a.x - b.x, a.y - b.y) }
    static func sheet(cut: Bool) -> Rig {
        var p = Piece("sheet"); let c = sheetMiddle, s = 152.4
        p.root([c + V2(-s, -s), c + V2(s, -s), c + V2(s, s), c + V2(-s, s)])
        if cut { for i in right.pieces.indices { for q in right.pieces[i].lines().cuts { p.panels[0].holes.append(q.dropLast().map { laid(right, i, $0) }) } } }
        return Rig([p])
    }
    static let whole = sheet(cut: false), rest = sheet(cut: true), blade = bar(19, 19, 38, r: 8)
    /// First all creases, then all cuts: what the blade does, in millimetres.
    static let way: [(cut: Bool, p: [V2], l: Double)] = {
        var all: [(cut: Bool, p: [V2], l: Double)] = []
        func add(_ cut: Bool, _ q: [V2]) { all.append((cut, q, zip(q, q.dropFirst()).reduce(0) { $0 + ($1.1 - $1.0).length })) }
        for i in right.pieces.indices { for q in right.pieces[i].lines().folds { add(false, q.map { laid(right, i, $0) }) } }
        for i in right.pieces.indices { for q in right.pieces[i].lines().cuts { add(true, q.map { laid(right, i, $0) }) } }
        return all
    }()
    static func upTo(_ q: [V2], _ l: Double) -> [V2] {
        var out = [q[0]], left = l
        for (a, b) in zip(q, q.dropFirst()) { let d = (b - a).length; if d >= left { out.append(a + (b - a) * (left / max(d, 1e-9))); return out }; out.append(b); left -= d }
        return out
    }
    static let parade: [(StyleID, Art, RGB)] = [
        (.pillow, Art(.white, .stripes, .rose), RGB(0xF2C14E)), (.popcorn, Art(.white, .stripes, .rose), RGB(0x9CC7E6)), (.pyramid, Art(.navy, .stars, .cream), RGB(0xE8AA9F)), (.mailer, Art(.kraft), RGB(0x1B5A50)),
        (.slice, Art(.white, .gingham, .rose), RGB(0xC3B1E8)), (.round, Art(.sun, .waves, .white), RGB(0x2C3E73)), (.drawer, Art(.navy, .stars, .cream), RGB(0xF2C14E)), (.bag, Art(.mint, .hearts, .white), RGB(0xE4577A)),
    ]
    static let paradeRigs: [(Rig, Print?)] = parade.map { let r = Rig(Drafter.build(Catalog.info($0.0).start)); return (r, Print(r, $0.1)) }

    private static func cricut(_ t: Double, _ k: Double) -> (Photo, [Mark]) {
        let mat = Ground.mat(cell: 12.7), sun = Art(.sun), look = V3(sheetMiddle.x, sheetMiddle.y, 0)
        if t < 2.5 { // the lid is as large as the box: it lands on the rim and stays there, whatever is tried
            let hop = [(0.0, 26.0), (0.5, 15.0), (1.0, 15.0), (1.5, 9.0), (2.0, 5.0)].last { $0.0 <= t }!, u = min(1, (t - hop.0) / 0.36), z = hop.1 * 4 * u * (1 - u), turn = [9.0, -8, 7, -5, 3, 0], i = Int(hop.0 * 2)
            var b = Prop(wrong, Art(.sky), .card, fold: 1, print: nil); b.only = 0; b.through = true
            let top = wrong.panels(at: 1)[0].flatMap { $0 }.map(\.z).max()!
            var l = Prop(lidRig, Art(.sky), .card, fold: 0.6, at: V3(0, 0, top + 0.5 + z), turn: mix(turn[i], turn[i + 1], soft(u)), print: nil); l.through = true
            return (photo([b, l], mat, k, yaw: 14 + 2 * t, pitch: 27, look: V3(0, 0, 26), scale: 7.6 + 0.15 * t, at: V2(540, 1060), dist: 800), [])
        }
        if t < 5.5 { // the size is dragged and the template follows
            let u = t - 2.5, inch = mix(2, 3, soft(part(u, 0.4, 2.0))), size = (inch * 20).rounded() / 20, r = hexagon(size * 25.4)
            var n = Prop(r, sun, .card, fold: 0, print: nil); n.through = true
            let q = r.panels(at: 0).flatMap { $0 }.flatMap { $0 }, c = Box2(q.map { V2($0.x, $0.y) })!.center
            let p = photo([n], mat, k, yaw: 0, pitch: 72, look: V3(c.x, c.y, 0), scale: 3.95, at: V2(540, 1090), dist: 1400)
            var all: [(cut: Bool, p: [V2], l: Double)] = []
            for i in r.pieces.indices { let s = r.pieces[i].lines(); all += s.folds.map { (false, $0.map { laid(r, i, $0) }, 0) } + s.cuts.map { (true, $0.map { laid(r, i, $0) }, 0) } }
            // the size is what lies between two walls
            let b = Box2(r.panels(at: 0)[0][0].map { V2($0.x, $0.y) })!, ends = [V3(b.center.x - 13, b.min.y + 1.5, 0), V3(b.center.x - 13, b.max.y - 1.5, 0)].map { seen($0, p) }
            return (p, lines(p, all) + [Mark(kind: "dim", p: ends.map { [$0.x, $0.y] }, text: String(format: "%.2f in", size), on: 1)])
        }
        if t < 8.5 { // the blade goes round
            let u = t - 5.5, total = way.reduce(0) { $0 + $1.l }, creases = way.filter { !$0.cut }.reduce(0) { $0 + $1.l }
            var run = u < 0.8 ? creases * part(u, 0.1, 0.8) : creases + (total - creases) * part(u, 0.8, 2.35), done: [(cut: Bool, p: [V2], l: Double)] = [], tip = way[0].p[0]
            for q in way where run > 0 { let s = upTo(q.p, min(run, q.l)); done.append((q.cut, s, 0)); tip = s[s.count - 1]; run -= q.l }
            // the shapes come up out of the sheet, the rest is pulled away under them
            let off = part(u, 2.4, 3.0), gone = pow(part(u, 2.55, 2.93), 2) * 620, lift = 46 * out(part(u, 2.4, 2.62)) * (1 - soft(part(u, 2.8, 3.0)))
            var s = Prop(off > 0 ? rest : whole, sun, .card, fold: 0, at: V3(sheetMiddle.x - gone, sheetMiddle.y + gone * 0.08, 0), print: nil); s.through = true
            var props = [s]
            if off > 0 { var n = Prop(right, sun, .card, fold: 0, at: V3(0, 0, 0.5 + lift), print: nil); n.through = true; props.append(n) }
            let away = out(part(u, 2.35, 2.7)); var b = Prop(blade, Art(.black), .card, at: V3(tip.x + away * 60, tip.y - away * 60, 0.6 + away * 300), print: nil); b.through = true
            if away < 1 { props.append(b) }
            let p = photo(props, mat, k, yaw: 0, pitch: 66, look: look, scale: 3.1, at: V2(540, 1090), dist: 1400)
            return (p, off > 0 ? [] : lines(p, done))
        }
        if t < 11 { // it folds, and this lid goes on
            let u = t - 8.5, f = u < 1.3 ? 0.6 * soft(part(u, 0, 1.2)) : 0.6 + 0.4 * part(u, 1.3, 2.1), m = soft(part(u, 0.1, 2.1)), side = soft(part(u, 0.7, 2.0))
            var n = Prop(right, sun, .card, fold: f, print: nil); n.through = true
            return (photo([n], mat, k, yaw: 18 * m, pitch: mix(66, 32, m), look: V3(mix(look.x, 0, side), mix(look.y, 0, side), 18 * m), scale: mix(mix(3.1, 4.3, m), 7.2, side), at: V2(540, mix(1090, 1060, m)), dist: mix(1400, 900, m)), [])
        }
        if t < 13.5 { // and all the others
            let u = min(t - 11, 2.499) / 2.5 * Double(parade.count), i = Int(u), v = u - Double(i), s = parade[i], info = Catalog.info(s.0)
            var p = Photo([Prop(paradeRigs[i].0, s.1, info.start.stock, fold: mix(max(0.3, info.show - 0.16), info.show, out(v)), print: paradeRigs[i].1)], w: Int(w * k), h: Int(h * k), room: Box2(V2(90, 600) * k, V2(990, 1500) * k))
            p.ground = .sheet(s.2); p.camera = Camera(yaw: info.yaw - 10 + 14 * v, pitch: 26); p.margin = 0.02
            return (p, [])
        }
        return (end(t - 13.5, k), [])
    }
    /// The lid of the wrong box, on its walls: as large as the base.
    private static let lidRig: Rig = {
        var p = Drafter.build(BoxSpec(.hex, 76, 0, 20, lid: 20, count: 6))[0]
        p.stand = 180; p.stood = true; return Rig([p])
    }()
}
