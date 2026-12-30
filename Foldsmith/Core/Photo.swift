import Dispatch
import Foundation

public struct Camera: Equatable, Hashable, Sendable {
    public var yaw: Double, pitch: Double, zoom: Double
    public init(yaw: Double = 32, pitch: Double = 28, zoom: Double = 1) { self.yaw = yaw; self.pitch = pitch; self.zoom = zoom }
}

/// A camera led by hand, for films: what it looks at, how large (points per millimetre), where that lies in the picture and how far away it stands.
public struct Led: Sendable {
    public var c: V3, scale: Double, at: V2, dist: Double
    public init(c: V3, scale: Double, at: V2, dist: Double) { self.c = c; self.scale = scale; self.at = at; self.dist = dist }
}

/// A finished picture: red, green, blue, alpha for every point, already multiplied by alpha.
public struct Raster: Sendable { public var w: Int, h: Int, px: [UInt8]; public init(w: Int, h: Int, px: [UInt8]) { self.w = w; self.h = h; self.px = px } }

extension Raster {
    /// Lets the picture end softly on the right and below.
    mutating func runOut(_ right: Int, _ below: Int) {
        func left(_ d: Int, _ n: Int) -> Int { d >= n ? 256 : Int(256 * ease(Double(d) / Double(n))) }
        for y in 0..<h {
            let v = left(h - 1 - y, below)
            for x in (v < 256 ? 0 : max(0, w - right))..<w {
                let k = v * left(w - 1 - x, right) / 256, i = (y * w + x) * 4
                for c in i..<(i + 4) { px[c] = UInt8(Int(px[c]) * k / 256) }
            }
        }
    }
}

/// What the boxes stand on.
public enum Ground: Hashable, Sendable {
    /// Nothing but their shadow.
    case clear
    /// The cutting mat, with a line every centimetre (or inch).
    case mat(cell: Double)
    /// A sheet of coloured paper.
    case sheet(RGB)
}

/// One box in the picture.
public struct Prop: Sendable {
    public var rig: Rig, art: Art, stock: Stock, fold: Double, at: V3, turn: Double, print: Print?
    /// Another colour for what is printed than the ones in the app.
    public var ink: RGB?
    /// Card that has its colour all through, not white inside.
    public var through = false
    /// Only this piece of the box is there.
    public var only: Int?
    /// Shows where the glue goes: those tabs are gray, as on the printed template.
    public var guide = false
    /// Held in the air, or stuck to something: takes the place of `at` and `turn`.
    public var pose: Move?
    public init(_ rig: Rig, _ art: Art, _ stock: Stock, fold: Double = 1, at: V3 = V3(0, 0, 0), turn: Double = 0, print: Print?) {
        self.rig = rig; self.art = art; self.stock = stock; self.fold = fold; self.at = at; self.turn = turn; self.print = print
    }
}

/// Takes pictures of boxes: paper with a thickness, folds with a radius, one large soft lamp from the left and light from all around.
public struct Photo: Sendable {
    public var props: [Prop]
    public var camera = Camera()
    public var ground = Ground.clear
    /// In points of the picture.
    public var w: Int, h: Int
    /// The part of the picture the boxes should fill.
    public var room: Box2
    public var margin = 0.08
    /// More rays and smoother edges, for a picture that stays.
    public var fine = true
    /// So many points on the right, and fewer below, in which a long shadow runs out instead of being cut off.
    public var fade = 0
    /// Without it the camera finds its place by itself.
    public var led: Led?

    public init(_ props: [Prop], w: Int, h: Int, room: Box2? = nil) { self.props = props; self.w = w; self.h = h; self.room = room ?? Box2(V2(0, 0), V2(Double(w), Double(h))) }

    /// Patterns grow with the box, within reason.
    public static func motifScale(_ rig: Rig) -> Double {
        let b = rig.pieces[0].bounds
        return clamp(max(b.w, b.h) / 260, 0.6, 1.8)
    }

    // MARK: the scene

    /// A crease or a bend next to a panel.
    struct Bend { var a: F2, u: F2, len: Float, reach: Float, half: F3, soft: Bool, wear: Float }
    /// One panel, for everything both of its sides share.
    struct Sheet {
        var o: F3, ex: F3, ey: F3, n: F3, z: Float
        var b0: Int, b1: Int
        var lo: F2, step: F2, gw: Int, gh: Int, light: Int
        var prop: Int, print: (o: F2, w: Int, h: Int, at: Int, dots: Float)?
        var flat: [V2], front: Bool, gray = false, both = false
    }
    enum Kind { case out, inn, edge, wave, arc }
    struct Face {
        var kind: Kind, o: F3, ex: F3, ey: F3, n: F3, k: F3
        var sheet: Int, uv = F2(0, 0), ux = F2(1, 0), uy = F2(0, 1)
        var na = F3(0, 0, 0), nb = F3(0, 0, 0), span: Float = 1
        var e0: Int, e1: Int, top: Float, bottom: Float
    }
    struct Look { var out: F3, ink: F3, inn: F3, core: F3, kraft: Float, thick: Float, wave: Float, wear: Float, sheen: Float }

    static func linear(_ c: RGB) -> F3 { F3(Float(pow(c.r, 2.2)), Float(pow(c.g, 2.2)), Float(pow(c.b, 2.2))) }
    static let codes: [UInt8] = (0...4095).map { let s = Double($0) / 4095; return UInt8(clamp(pow(s * s, 1 / 2.2) * 255 + 0.5, 0, 255)) }

    public func take() -> Raster {
        let s = Scene(self)
        var r = s.develop()
        if fade > 0 { r.runOut(fade, fade * 2 / 5) }
        return r
    }
}

/// Everything worked out for one picture.
private final class Scene: @unchecked Sendable {
    let shot: Photo
    var sheets: [Photo.Sheet] = [], faces: [Photo.Face] = [], bends: [Photo.Bend] = [], edges: [F4] = [], looks: [Photo.Look] = []
    var walls: [(p: [F3], n: F3, off: Float)] = []
    var eye = F3(0, 0, 0), d0 = F3(0, 0, 0), dx = F3(0, 0, 0), dy = F3(0, 0, 0)
    var mid = F3(0, 0, 0), reach: Float = 1, scale: Float = 1
    // the lamp
    var lamp = F3(0, 0, 1), ls = F3(1, 0, 0), lt = F3(0, 1, 0), size = 512, key: [Float] = [], shade0 = F2(0, 0), shade1 = F2(0, 0)
    // the light from everywhere else, sheet by sheet: how much sky, how much from paper nearby, how much from the ground
    var glow: [F3] = []
    var gw = 0, gh = 0, glo = F2(0, 0), gstep: Float = 1, floor: [Float] = []
    var level = 0, taps: [F2] = [], nt = 28

    init(_ shot: Photo) {
        self.shot = shot
        // where everything is
        var placed: [(Prop, [[Move]])] = []
        var lo = V3(.infinity, .infinity, .infinity), hi = lo * -1
        for p in shot.props {
            let to = p.pose ?? Move.shift(p.at).after(Move.around(V3(0, 0, 1), rad(p.turn)))
            let m = p.rig.moves(at: p.fold, hand: p.stock.hand).map { $0.map { to.after($0) } }
            for (i, piece) in p.rig.pieces.enumerated() where p.only == nil || p.only == i { for (j, panel) in piece.panels.enumerated() { for v in panel.poly {
                let q = m[i][j](V3(v.x, v.y, 0))
                lo = V3(min(lo.x, q.x), min(lo.y, q.y), min(lo.z, q.z)); hi = V3(max(hi.x, q.x), max(hi.y, q.y), max(hi.z, q.z))
            } } }
            placed.append((p, m))
        }
        let c: V3 = shot.led?.c ?? (lo + hi) * 0.5
        var pts: [V3] = []
        for (p, m) in placed { for (i, piece) in p.rig.pieces.enumerated() { for (j, panel) in piece.panels.enumerated() { for v in panel.poly { pts.append(m[i][j](V3(v.x, v.y, 0))) } } } }
        let far = max(1, pts.map { ($0 - c).length }.max() ?? 1)
        let yaw = rad(shot.camera.yaw), pitch = rad(shot.camera.pitch), dist: Double = shot.led?.dist ?? far * 5
        let right = V3(cos(yaw), sin(yaw), 0), away = V3(-sin(yaw) * cos(pitch), cos(yaw) * cos(pitch), -sin(pitch)), up = right.cross(away)
        func seen(_ v: V3) -> V2 { let q = v - c, k = dist / (dist + q.dot(away)); return V2(q.dot(right) * k, -q.dot(up) * k) }
        // as large as the room allows, steady while it turns
        var box = Box2(V2(0, 0), V2(0, 0)), wide = 0.0
        for q in pts { let s = seen(q); box = box.union(Box2(s, s)); let r = q - c; wide = max(wide, (r.x * r.x + r.y * r.y).squareRoot()) }
        let tall = wide * sin(pitch) + (hi.z - lo.z) / 2 * cos(pitch), k = 1 - 2 * shot.margin
        // a page that is just opening can leave no room at all for a moment
        let least = V2(max(1, Double(shot.w) * 0.1), max(1, Double(shot.h) * 0.1)), room = V2(max(least.x, shot.room.w), max(least.y, shot.room.h))
        let steady = min(room.x * k / max(2 * wide, 1), room.y * k / max(2 * tall, 1)), tight = min(room.x * k / max(box.w, 1), room.y * k / max(box.h, 1))
        let still = min(tight, steady * 1.32), sc: Double = shot.led?.scale ?? still * shot.camera.zoom, low = (box.min.y + box.max.y) / 2 * sc
        // a wedge does not turn about its middle: it moves over as far as it would leave the picture
        let half: Double = room.x * k / 2, onLeft: Double = -box.min.x * still - half, onRight: Double = box.max.x * still - half
        let over: Double = max(0, onLeft) - max(0, onRight)
        let own = V2(shot.room.center.x + over * shot.camera.zoom, shot.room.center.y - low), at: V2 = shot.led?.at ?? own
        scale = Float(sc); mid = c.f; reach = Float(far) + 2
        eye = (c - away * dist).f
        dx = (right * (1 / sc)).f; dy = (up * (-1 / sc)).f
        d0 = (away * dist).f - dx * Float(at.x) - dy * Float(at.y)
        level = min(3, max(0, Int((log2(0.9 / (Double(Grain.mm) * sc))).rounded())))

        lamp = (right * -0.74 - V3(away.x, away.y, 0).unit * 0.30 + V3(0, 0, 0.80)).unit.f
        for (p, m) in placed { add(p, m) }
        rays()
    }

    private func project(_ v: F3) -> F2 {
        // the ray d0 + dx·x + dy·y through v
        let q = v - eye, a = (dx.y * dy.z - dx.z * dy.y, dx.z * dy.x - dx.x * dy.z, dx.x * dy.y - dx.y * dy.x), n = F3(a.0, a.1, a.2)
        let t = n.dot(q) / n.dot(d0), r = q * (1 / t) - d0
        return F2(r.dot(dx) / dx.dot(dx), r.dot(dy) / dy.dot(dy))
    }

    private func face(_ kind: Photo.Kind, _ o: F3, _ ex: F3, _ ey: F3, _ n: F3, _ loops: [[F3]], _ sheet: Int, _ change: (inout Photo.Face) -> Void = { _ in }) {
        let h = n.dot(o - eye)
        guard h < -1e-4 else { return } // looks away
        var f = Photo.Face(kind: kind, o: o, ex: ex, ey: ey, n: n, k: n * (1 / h), sheet: sheet, e0: edges.count, e1: 0, top: .infinity, bottom: -.infinity)
        for l in loops {
            let s = l.map(project)
            for i in s.indices {
                let a = s[i], b = s[i + 1 == s.count ? 0 : i + 1]
                f.top = min(f.top, a.y); f.bottom = max(f.bottom, a.y)
                if a.y != b.y { edges.append(a.y < b.y ? F4(a.x, a.y, b.x, b.y) : F4(b.x, b.y, a.x, a.y)) }
            }
        }
        f.e1 = edges.count
        guard f.e1 > f.e0, f.bottom >= 0, f.top <= Float(shot.h) else { edges.removeLast(edges.count - f.e0); return }
        change(&f)
        faces.append(f)
    }

    private func add(_ prop: Prop, _ moves: [[Move]]) {
        let who = looks.count, a = prop.art, mm = Float(prop.stock.mm)
        let t = Float(prop.stock.drawn), gap = t * Float(Panel.pile)
        let wavy = prop.stock == .eflute || prop.stock == .bflute, brown = a.paper == .kraft
        let plain = wavy || brown ? RGB(0xC39A68) : prop.stock == .board ? RGB(0xA7A9A4) : RGB(0xF3F0E8), lining = prop.stock == .board ? RGB(0xB4B6B0) : a.paper.inside
        let core = prop.through ? a.paper.rgb : plain, inside = prop.through ? a.paper.rgb : lining
        looks.append(Photo.Look(out: Photo.linear(a.paper.rgb), ink: Photo.linear(prop.ink ?? a.ink.rgb), inn: Photo.linear(inside), core: Photo.linear(core),
                                kraft: brown ? 1 : prop.stock == .board ? 0.55 : 0.10, thick: t, wave: wavy ? (prop.stock == .eflute ? 3.3 : 6.4) : 0,
                                wear: brown ? 0.34 : a.paper == .white ? 0.12 : 0.62, sheen: brown || prop.stock == .board ? 0.35 : 1))
        for (i, piece) in prop.rig.pieces.enumerated() where prop.only == nil || prop.only == i {
            let m = moves[i], first = sheets.count
            var kids: [[Int]] = piece.panels.map { _ in [] }
            for (j, p) in piece.panels.enumerated() where p.parent >= 0 { kids[p.parent].append(j) }
            let middles = piece.panels.map { Poly.middle($0.poly) }
            func away(_ j: Int, _ h: (V2, V2)) -> Double { abs((h.1 - h.0).unit.cross(middles[j] - h.0)) }
            for (j, p) in piece.panels.enumerated() {
                let mv = m[j], n = mv.ez.f, b = Box2(p.poly)!
                var s = Photo.Sheet(o: mv.o.f, ex: mv.ex.f, ey: mv.ey.f, n: n, z: Float(p.layer) * gap, b0: bends.count, b1: 0, lo: b.min.f, step: F2(1, 1), gw: 2, gh: 2, light: 0, prop: who, print: nil, flat: p.poly, front: false)
                func bend(_ o: Int, _ h: (V2, V2), _ q: Panel) {
                    let on = m[o].ez.f, sum = n + on, l = sum.dot(sum).squareRoot()
                    let mine = away(j, h), other = away(o, h)
                    let turned = 1 - max(-1, min(1, n.dot(on)))
                    bends.append(Photo.Bend(a: h.0.f, u: (h.1 - h.0).unit.f, len: Float((h.1 - h.0).length), reach: q.soft ? Float(min(mine, other * 1.5)) : 0.9 + t * 0.9,
                                            half: l > 0.5 ? sum * (1 / l) : n, soft: q.soft, wear: min(1, turned * 2.2)))
                }
                if p.parent >= 0 { bend(p.parent, p.hinge, p) }
                for k in kids[j] { bend(k, piece.panels[k].hinge, piece.panels[k]) }
                for (x, y) in piece.creases where Poly.contains(p.poly, (x + y) * 0.5) {
                    bends.append(Photo.Bend(a: x.f, u: (y - x).unit.f, len: Float((y - x).length), reach: 0.8, half: (n + mv.turn(V3((y - x).unit.left.x, (y - x).unit.left.y, 0)).f * 0.35).unit, soft: false, wear: 0.8))
                }
                s.b1 = bends.count; s.gray = prop.guide && p.part == .glue; s.both = piece.both
                let mid3 = mv(V3(middles[j].x, middles[j].y, 0)).f + n * (s.z - t / 2)
                s.front = n.dot(eye - mid3) > 0
                let cell = shot.fine ? 2.2 : 3.6
                s.gw = max(2, min(40, Int(b.w / cell) + 2)); s.gh = max(2, min(40, Int(b.h / cell) + 2))
                s.step = F2(Float(b.w) / Float(s.gw - 1), Float(b.h) / Float(s.gh - 1))
                if let pr = prop.print { let q = pr.sheets[i][j]; s.print = (q.o, q.w, q.h, q.at, pr.dots) }
                sheets.append(s)

                let id = sheets.count - 1, ring = prop.rig.rings[i][j]
                func at(_ v: V2, _ z: Float) -> F3 { s.o + s.ex * Float(v.x) + s.ey * Float(v.y) + n * z }
                let loops = [p.poly] + p.holes
                let zi = s.z, zo = s.z - t
                face(.inn, s.o + n * zi, s.ex, s.ey, n, loops.map { $0.map { at($0, zi) } }, id)
                face(.out, s.o + n * zo, s.ex, s.ey, n * -1, loops.map { $0.map { at($0, zo) } }, id)
                walls.append((p.poly.map { at($0, (zi + zo) / 2) }, n, n.dot(s.o) + (zi + zo) / 2))
                // the cut edges, where the inside of the material shows
                for e in ring.p.indices where ring.e[e] == .cut {
                    let x = ring.p[e], y = ring.p[(e + 1) % ring.p.count], u = (y - x).unit
                    guard (y - x).length > 0.05 else { continue }
                    let u3 = mv.turn(V3(u.x, u.y, 0)).f, side = mv.turn(V3(u.y, -u.x, 0)).f
                    face(wavy && abs(u.x) > 0.5 ? .wave : .edge, at(x, zo), u3, n, side, [[at(x, zo), at(y, zo), at(y, zi), at(x, zi)]], id) { f in f.uv = x.f; f.ux = u.f; f.uy = F2(0, 0); f.span = t }
                }
                // the outside of a fold is round
                if p.parent >= 0, p.angle > 0 {
                    let pn = m[p.parent].ez.f, cosine = max(-1, min(1, pn.dot(n))), turn = acos(cosine)
                    if turn > 0.05 {
                        let steps = max(1, Int((turn / 0.4).rounded(.up))), ps = sheets[first + p.parent], hu = (p.hinge.1 - p.hinge.0).unit
                        let u0: F2 = p.hinge.0.f, u1: F2 = p.hinge.1.f
                        let h0: F3 = ps.o + ps.ex * u0.x + ps.ey * u0.y, h1: F3 = ps.o + ps.ex * u1.x + ps.ey * u1.y, hd: F3 = (h1 - h0).unit
                        func dir(_ x: Float) -> F3 {
                            let q: Float = sin(turn), y: Float = 1 - x
                            if q < 0.02 { let m: F3 = pn * y + n * x; return m.unit * -1 }
                            let a: Float = sin(y * turn) / q, b: Float = sin(x * turn) / q
                            let m: F3 = pn * a + n * b
                            return m * -1
                        }
                        // a flap that lies further in is still one sheet with the rest
                        if zi > 0.01, !p.soft {
                            let in0 = n * -t, in1 = n * (zi - t)
                            for q in [Float(1), -1] { face(.arc, h0 + in0, hd, n, pn * q, [[h0 + in0, h1 + in0, h1 + in1, h0 + in1]], id) { f in f.uv = p.hinge.0.f; f.ux = hu.f; f.uy = F2(0.6, 0); f.na = n * -1; f.nb = n * -1; f.span = zi } }
                        }
                        if zi < -0.01, !p.soft {
                            for q in [Float(1), -1] {
                                face(.edge, h0 + n * zi, hd, n, pn * q, [[h0 + n * zi, h1 + n * zi, h1, h0]], id) { f in f.uv = p.hinge.0.f; f.ux = hu.f; f.uy = F2(0, 0) }
                                face(.arc, h0 + n * (zi - t), hd, n, pn * q, [[h0 + n * (zi - t), h1 + n * (zi - t), h1 - n * t, h0 - n * t]], id) { f in f.uv = p.hinge.0.f; f.ux = hu.f; f.uy = F2(0.6, 0); f.na = n * -1; f.nb = n * -1; f.span = -zi }
                            }
                        }
                        for k in 0..<steps {
                            let na = dir(Float(k) / Float(steps)), nb = dir(Float(k + 1) / Float(steps)), chord = nb * t - na * t, len = chord.dot(chord).squareRoot()
                            guard len > 1e-4 else { continue }
                            face(.arc, h0 + na * t, hd, chord * (1 / len), (na + nb).unit, [[h0 + na * t, h1 + na * t, h1 + nb * t, h0 + nb * t]], id) { f in f.uv = p.hinge.0.f; f.ux = hu.f; f.uy = F2(p.soft ? 0 : 1, 0); f.na = na; f.nb = nb; f.span = len }
                        }
                    }
                }
            }
        }
    }

    // MARK: light

    /// Which way the paper faces at a place, with its bends, and how close the next crease is.
    @inline(__always) func bent(_ s: UnsafePointer<Photo.Sheet>, _ b: UnsafePointer<Photo.Bend>, _ uv: F2, _ sign: Float) -> (n: F3, wear: Float) {
        var n = s.pointee.n, wear: Float = 0
        var i = s.pointee.b0
        let end = s.pointee.b1
        while i < end {
            let c = b[i], q = uv - c.a, d = abs(c.u.x * q.y - c.u.y * q.x)
            if d < c.reach {
                let x = c.u.dot(q)
                if x > -c.reach, x < c.len + c.reach {
                    let f = 1 - d / c.reach
                    if c.soft { n += (c.half - s.pointee.n) * f } else { n += (c.half - s.pointee.n) * (f * f * 0.62); wear = max(wear, f * c.wear) }
                }
            }
            i += 1
        }
        return (n.unit * sign, wear)
    }

    /// Notes for every place on a board of `n`×`n` how close the nearest paper comes to a light in direction `d`.
    private func map(_ d: F3, _ n: Int, _ into: UnsafeMutablePointer<Float>) -> (F3, F3) {
        let s = (abs(d.z) > 0.95 ? F3(1, 0, 0) : F3(-d.y, d.x, 0).unit), t = F3(d.y * s.z - d.z * s.y, d.z * s.x - d.x * s.z, d.x * s.y - d.y * s.x)
        into.update(repeating: -.infinity, count: n * n)
        let k = Float(n) / (2 * reach), half = Float(n) / 2
        withUnsafeTemporaryAllocation(of: Float.self, capacity: 512) { xs in
            withUnsafeTemporaryAllocation(of: F2.self, capacity: 512) { q in
                for w in walls {
                    let nd = w.n.dot(d), c = min(512, w.p.count)
                    guard abs(nd) > 0.03, c > 2 else { continue }
                    var lo = Float.infinity, hi = -Float.infinity
                    for i in 0..<c { let r = w.p[i] - mid; q[i] = F2(r.dot(s) * k + half, r.dot(t) * k + half); lo = min(lo, q[i].y); hi = max(hi, q[i].y) }
                    // height over the board: a plane in board coordinates
                    let a = (w.off - w.n.dot(mid)) / nd, bx = -w.n.dot(s) / nd / k, by = -w.n.dot(t) / nd / k
                    let y0 = max(0, Int((lo - 0.5).rounded(.up))), y1 = min(n - 1, Int((hi - 0.5).rounded(.down)))
                    guard y0 <= y1 else { continue }
                    for y in y0...y1 {
                        let yy = Float(y) + 0.5
                        var m = 0, j = c - 1
                        for i in 0..<c {
                            let u = q[i], v = q[j]
                            if (u.y <= yy) != (v.y <= yy) { var x = u.x + (v.x - u.x) * (yy - u.y) / (v.y - u.y), l = m; while l > 0, xs[l - 1] > x { xs[l] = xs[l - 1]; l -= 1 }; xs[l] = x; x = 0; m += 1 }
                            j = i
                        }
                        var i = 0
                        while i + 1 < m {
                            let x0 = max(0, Int((xs[i] - 0.5).rounded(.up))), x1 = min(n - 1, Int((xs[i + 1] - 0.5).rounded(.down)))
                            if x0 <= x1 {
                                var z = a + bx * (Float(x0) + 0.5 - half) + by * (yy - half)
                                for x in x0...x1 { let at = y * n + x; if z > into[at] { into[at] = z }; z += bx }
                            }
                            i += 2
                        }
                    }
                }
            }
        }
        return (s, t)
    }

    private func rays() {
        size = shot.fine ? 1024 : 512
        key = [Float](repeating: 0, count: size * size)
        let many = shot.fine ? 160 : 32, n = shot.fine ? 160 : 96
        var total = 0
        for i in sheets.indices { sheets[i].light = total; total += sheets[i].gw * sheets[i].gh }
        glow = [F3](repeating: F3(0, 0, 0), count: total)
        // evenly over half a ball
        let dirs = (0..<many).map { i -> F3 in let z = (Float(i) + 0.5) / Float(many), r = (1 - z * z).squareRoot(), a = Float(i) * 2.399963; return F3(r * cos(a), r * sin(a), z) }
        let boards = UnsafeMutablePointer<Float>.allocate(capacity: many * n * n), axes = UnsafeMutablePointer<(F3, F3)>.allocate(capacity: many + 1)
        axes.initialize(repeating: (F3(0, 0, 0), F3(0, 0, 0)), count: many + 1)
        defer { boards.deallocate(); axes.deallocate() }
        key.withUnsafeMutableBufferPointer { kb in
            nonisolated(unsafe) let kp = kb.baseAddress!, ax = axes, bo = boards
            DispatchQueue.concurrentPerform(iterations: many + 1) { i in
                if i == 0 { ax[many] = self.map(self.lamp, self.size, kp) } else { ax[i - 1] = self.map(dirs[i - 1], n, bo + (i - 1) * n * n) }
            }
        }
        (ls, lt) = axes[many]
        shade0 = F2(.infinity, .infinity); shade1 = F2(-.infinity, -.infinity)
        for w in walls { for p in w.p { let q = F2((p - mid).dot(ls), (p - mid).dot(lt)); shade0 = F2(min(shade0.x, q.x), min(shade0.y, q.y)); shade1 = F2(max(shade1.x, q.x), max(shade1.y, q.y)) } }
        let k = Float(n) / (2 * reach), half = Float(n) / 2, cell = 1 / k
        @Sendable func open(_ p: F3, _ i: Int, _ ax: UnsafeMutablePointer<(F3, F3)>, _ bo: UnsafeMutablePointer<Float>) -> Bool {
            let q = p - mid, x = Int(q.dot(ax[i].0) * k + half), y = Int(q.dot(ax[i].1) * k + half)
            guard x >= 0, y >= 0, x < n, y < n else { return true }
            return bo[i * n * n + y * n + x] <= q.dot(dirs[i]) + cell * 0.9
        }
        let norm = 1 / dirs.reduce(Float(0)) { $0 + $1.z }
        // the ground first: how much of the sky it sees
        let low = walls.flatMap(\.p).reduce(F2(.infinity, .infinity)) { F2(min($0.x, $1.x), min($0.y, $1.y)) }, high = walls.flatMap(\.p).reduce(F2(-.infinity, -.infinity)) { F2(max($0.x, $1.x), max($0.y, $1.y)) }
        let tall = walls.flatMap(\.p).reduce(Float(0)) { max($0, $1.z) }, pad = tall * 1.3 + 12
        glo = low - F2(pad, pad); let span = high - low + F2(2 * pad, 2 * pad)
        gstep = max(span.x, span.y) / (shot.fine ? 110 : 56); gw = Int(span.x / gstep) + 2; gh = Int(span.y / gstep) + 2
        floor = [Float](repeating: 1, count: gw * gh)
        floor.withUnsafeMutableBufferPointer { fb in
            nonisolated(unsafe) let fp = fb.baseAddress!, ax = axes, bo = boards
            DispatchQueue.concurrentPerform(iterations: gh) { y in
                for x in 0..<self.gw {
                    let p = F3(self.glo.x + Float(x) * self.gstep, self.glo.y + Float(y) * self.gstep, 0.4)
                    var e: Float = 0
                    for i in 0..<many where open(p, i, ax, bo) { e += dirs[i].z }
                    fp[y * self.gw + x] = e * norm
                }
            }
        }
        glow.withUnsafeMutableBufferPointer { gb in
            nonisolated(unsafe) let gp = gb.baseAddress!, ax = axes, bo = boards
            let count = sheets.count
            sheets.withUnsafeBufferPointer { sb in bends.withUnsafeBufferPointer { bb in
                nonisolated(unsafe) let sp = sb.baseAddress!, bp = bb.baseAddress ?? UnsafePointer(bitPattern: 64)!
                DispatchQueue.concurrentPerform(iterations: count) { i in
                    let s = sp + i, sign: Float = s.pointee.front ? 1 : -1, t = self.looks[s.pointee.prop].thick
                    let c = Poly.middle(s.pointee.flat)
                    for y in 0..<s.pointee.gh { for x in 0..<s.pointee.gw {
                        var uv = s.pointee.lo + s.pointee.step * F2(Float(x), Float(y))
                        // places beside the panel borrow the light of the nearest place on it
                        var v = V2(Double(uv.x), Double(uv.y)), tries = 0
                        while tries < 5, !Poly.contains(s.pointee.flat, v) { v = v + (c - v) * (tries == 0 ? 0.04 : 0.2); tries += 1 }
                        uv = v.f
                        let nn = self.bent(s, bp, uv, sign).n
                        let z = sign > 0 ? s.pointee.z : s.pointee.z - t
                        let away: Float = sign * cell * 1.15
                        var p: F3 = s.pointee.o + s.pointee.ex * uv.x
                        p += s.pointee.ey * uv.y; p += s.pointee.n * z; p += s.pointee.n * away
                        var sky: Float = 0, near: Float = 0
                        for d in 0..<many { let w = nn.dot(dirs[d]); if w > 0 { if open(p, d, ax, bo) { sky += w } else { near += w } } }
                        // from below: the ground outside, paper inside
                        let below = 0.5 * (1 - nn.z), low = max(0, min(1, p.z / 26))
                        var land = below * (0.45 + 0.55 * low)
                        if sign > 0 { land = 0; near += below / norm }
                        gp[s.pointee.light + y * s.pointee.gw + x] = F3(sky * norm, near * norm, land)
                    } }
                    // evens out the steps between the rays
                    let w = s.pointee.gw, h = s.pointee.gh, row = gp + s.pointee.light
                    withUnsafeTemporaryAllocation(of: F3.self, capacity: max(w, h)) { b in
                        for y in 0..<h { for x in 0..<w { b[x] = (row[y * w + max(0, x - 1)] + row[y * w + x] * 2 + row[y * w + min(w - 1, x + 1)]) * 0.25 }; for x in 0..<w { row[y * w + x] = b[x] } }
                        for x in 0..<w { for y in 0..<h { b[y] = (row[max(0, y - 1) * w + x] + row[y * w + x] * 2 + row[min(h - 1, y + 1) * w + x]) * 0.25 }; for y in 0..<h { row[y * w + x] = b[y] } }
                    }
                }
            } }
        }
        // the lamp is large, so its shadows are soft: places to look at on its face
        nt = shot.fine ? 28 : 12
        let nt = nt
        taps = (0..<64).flatMap { r -> [F2] in (0..<nt).map { i in let a = Float(i) * 2.399963 + Float(r) / 64 * 2 * .pi, q = ((Float(i) + 0.5) / Float(nt)).squareRoot(); return F2(cos(a), sin(a)) * q } }
    }

    // MARK: the picture

    /// Every list at a fixed place in memory, for all threads at once.
    private final class Desk: @unchecked Sendable {
        let sp: UnsafeMutablePointer<Photo.Sheet>, bp: UnsafeMutablePointer<Photo.Bend>, fp: UnsafeMutablePointer<Photo.Face>, ep: UnsafeMutablePointer<F4>, look: UnsafeMutablePointer<Photo.Look>
        let kp: UnsafeMutablePointer<Float>, gp: UnsafeMutablePointer<F3>, lp: UnsafeMutablePointer<Float>, tp: UnsafeMutablePointer<F2>, cp: UnsafeMutablePointer<UInt8>
        private static func lay<T>(_ a: [T]) -> UnsafeMutablePointer<T> {
            let p = UnsafeMutablePointer<T>.allocate(capacity: max(1, a.count))
            p.initialize(from: a, count: a.count)
            return p
        }
        // the lists hold nothing but numbers, so there is nothing to take apart afterwards
        init(_ s: Scene) {
            sp = Desk.lay(s.sheets); bp = Desk.lay(s.bends); fp = Desk.lay(s.faces); ep = Desk.lay(s.edges); look = Desk.lay(s.looks)
            kp = Desk.lay(s.key); gp = Desk.lay(s.glow); lp = Desk.lay(s.floor); tp = Desk.lay(s.taps); cp = Desk.lay(Photo.codes)
        }
        deinit {
            sp.deallocate(); bp.deallocate(); fp.deallocate(); ep.deallocate(); look.deallocate()
            kp.deallocate(); gp.deallocate(); lp.deallocate(); tp.deallocate(); cp.deallocate()
        }
    }
    func develop() -> Raster {
        let size = shot.w * shot.h * 4, desk = Desk(self)
        let px = [UInt8](unsafeUninitializedCapacity: size) { b, n in
            if let out = b.baseAddress { out.initialize(repeating: 0, count: size); paint(desk, out) }
            n = size
        }
        return Raster(w: shot.w, h: shot.h, px: px)
    }
    // Plain functions instead of closures: Xcode's compiler gives up on one closure of this length.
    private func paint(_ desk: Desk, _ out: UnsafeMutablePointer<UInt8>) {
        let w = shot.w, h = shot.h, ss = shot.fine ? 3 : 2, band = 16
        let grain = Grain.tile, level = level
        let ambient: Float = 0.45, power: Float = 0.93, warm = F3(1.03, 1, 0.95), cool = F3(0.95, 0.99, 1.05)
        let soft: Float = 0.105 // how wide the lamp looks from the box
        let size = size, texel = 2 * reach / Float(size), toMap = 1 / texel, half = Float(size) / 2
        let under: F3, sheetColor: F3, cell: Float
        switch shot.ground {
        case .clear: sheetColor = Photo.linear(RGB(0x1E5F56)); cell = 0
        case .mat(let c): sheetColor = Photo.linear(RGB(0x1D5B52)); cell = Float(c)
        case .sheet(let c): sheetColor = Photo.linear(c); cell = 0
        }
        under = sheetColor * 0.8
        let line = Photo.linear(RGB(0x4A9486)), flatLight = power * lamp.z + ambient
        let px = scale, waveFade = max(0, min(1, (px - 0.9) / 1.6)), bump = 0.050 * max(0.25, min(1, px / 5))
        let clearSky = shot.ground == .clear, isMat = cell > 0
        let mid = mid, ls = ls, lt = lt, lamp = lamp, eye = eye, d0 = d0, dx = dx, dy = dy, glo = glo, gstep = gstep, gw = gw, gh = gh, nt = nt, step = shot.fine ? 3 : 2
        let prints = shot.props.map { $0.print?.ink ?? [] }, inks = UnsafeMutablePointer<UnsafePointer<UInt8>?>.allocate(capacity: max(1, prints.count)), sharp = shot.props.map { $0.art.motif != .gingham }
        let copies = prints.map { p -> UnsafeMutablePointer<UInt8>? in guard !p.isEmpty else { return nil }; let m = UnsafeMutablePointer<UInt8>.allocate(capacity: p.count); m.initialize(from: p, count: p.count); return m }
        for (i, c) in copies.enumerated() { inks[i] = c.map { UnsafePointer($0) } }
        defer { copies.forEach { $0?.deallocate() }; inks.deallocate() }
        nonisolated(unsafe) let ink = inks

        nonisolated(unsafe) let op = out, sp = desk.sp, bp = desk.bp, fp = desk.fp, ep = desk.ep, kp = desk.kp, gp = desk.gp, lp = desk.lp, tp = desk.tp, look = desk.look, cp = desk.cp
        let count = faces.count

        let edge0 = (self.shade0 - F2(5, 5)) * toMap + F2(half, half), edge1 = (self.shade1 + F2(5, 5)) * toMap + F2(half, half)
        /// How much of the lamp a place sees.
        @Sendable func lit(_ p: F3, _ seed: Int) -> Float {
            let q = p - mid, x = q.dot(ls) * toMap + half, y = q.dot(lt) * toMap + half, z = q.dot(lamp) + texel * 1.2 + 0.25
            guard x > max(1, edge0.x), y > max(1, edge0.y), x < min(Float(size) - 1, edge1.x), y < min(Float(size) - 1, edge1.y) else { return 1 }
            let ring = tp + (seed & 63) * nt
            var found: Float = 0, far: Float = 0
            let look = min(26, 4.6 * toMap)
            var i = 1
            while i < nt {
                let a = Int(x + ring[i].x * look), b = Int(y + ring[i].y * look)
                if a >= 0, b >= 0, a < size, b < size { let v = kp[b * size + a]; if v > z { found += 1; far += v - z } }
                i += step
            }
            if found == 0 { return 1 }
            let r = max(1.1, min(34, (far / found) * soft * toMap))
            var open: Float = 0
            i = 0
            while i < nt {
                let a = Int(x + ring[i].x * r), b = Int(y + ring[i].y * r)
                if a < 0 || b < 0 || a >= size || b >= size || kp[b * size + a] <= z { open += 1 }
                i += 1
            }
            return open / Float(nt)
        }

        @Sendable func shadeGround(_ x: Float, _ y: Float, _ seed: Int) -> F4 {
            let d = d0 + dx * x + dy * y
            guard d.z < -1e-5 else { return clearSky ? F4(0, 0, 0, 0) : F4(sheetColor.x, sheetColor.y, sheetColor.z, 1) }
            let p = eye + d * (-eye.z / d.z)
            var sky: Float = 1
            let gx = (p.x - glo.x) / gstep, gy = (p.y - glo.y) / gstep
            if gx >= 0, gy >= 0, gx < Float(gw - 1), gy < Float(gh - 1) {
                let ix = Int(gx), iy = Int(gy), a = gx - Float(ix), b = gy - Float(iy), r = lp + iy * gw + ix
                sky = (r[0] * (1 - a) + r[1] * a) * (1 - b) + (r[gw] * (1 - a) + r[gw + 1] * a) * b
            }
            let sun = lit(F3(p.x, p.y, 0.1), seed)
            var e = (power * lamp.z * sun + ambient * sky) / flatLight
            // between walls of paper it never gets quite dark, they pass the light on
            let deep = max(0, 1 - e / 0.35); e += 0.13 * deep * deep
            // the faint shade that reaches far would show where the picture ends
            if clearSky { let dark = 1 - pow(e, 0.6); return F4(0, 0, 0, dark * dark / (dark + 0.05)) }
            var c = sheetColor
            let g = grain.at(F2(p.x, p.y) * (isMat ? 0.8 : 1), level)
            if isMat {
                c = c * (1 + g.z * 0.05 + (g.x + g.y) * 0.035)
                let f = 1.25 / px
                func rule(_ v: Float, _ wide: Float) -> Float { let q = v / cell, r = abs(q - q.rounded()) * cell; return max(0, min(1, (wide / 2 + f / 2 - r) / f)) * min(1, wide / f) }
                func major(_ v: Float) -> Float { let c5 = cell * 5, q = v / c5, r = abs(q - q.rounded()) * c5; return max(0, min(1, (0.55 / 2 + f / 2 - r) / f)) * min(1, 0.55 / f) }
                let thin = max(rule(p.x, 0.26), rule(p.y, 0.26)) * 0.42, thick = max(major(p.x), major(p.y)) * 0.85
                let t = max(thin, thick) * (0.86 + g.z * 0.2)
                c = c * (1 - t) + line * t
            } else { c = c * (1 + g.z * 0.012 + (g.x + g.y) * 0.02) }
            // brighter towards the lamp, as on a real table
            let u = x / Float(w) - 0.5, v = y / Float(h) - 0.5, fall = 1.05 - 0.20 * u + (isMat ? 0.10 : 0.16) * v - 0.22 * (u * u + v * v)
            let r = c * (e * fall)
            return F4(r.x, r.y, r.z, 1)
        }

        @Sendable func shade(_ id: Int, _ x: Float, _ y: Float, _ seed: Int) -> F4 {
            let f = fp + id, d = d0 + dx * x + dy * y
            let p = eye + d * (1 / f.pointee.k.dot(d)), q = p - f.pointee.o
            var a = q.dot(f.pointee.ex), b = q.dot(f.pointee.ey)
            let s = sp + f.pointee.sheet, l = look + s.pointee.prop, kind = f.pointee.kind
            let uv: F2, sign: Float
            var n: F3, wear: Float = 0, albedo: F3
            switch kind {
            case .out, .inn:
                uv = F2(a, b); sign = kind == .inn ? 1 : -1
                (n, wear) = self.bent(s, bp, uv, sign)
            case .arc:
                b = max(0, min(1, b / f.pointee.span)); uv = f.pointee.uv + f.pointee.ux * a; sign = -1; wear = f.pointee.uy.x
                n = (f.pointee.na * (1 - b) + f.pointee.nb * b).unit
            default:
                a = max(0, a); uv = f.pointee.uv + f.pointee.ux * a; sign = s.pointee.front ? 1 : -1; n = f.pointee.n
            }
            let g = grain.at(uv, level)
            // no sheet of card is perfectly flat
            let lie = grain.at(uv * 0.043 + F2(Float(f.pointee.sheet) * 7.3, 3), 1)
            n = n + s.pointee.ex * (g.x * bump + lie.x * 0.035) + s.pointee.ey * (g.y * bump + lie.y * 0.035)
            if l.pointee.wave > 0, kind == .out || kind == .inn { n = n + s.pointee.ex * (sin(uv.x / l.pointee.wave * 2 * .pi) * 0.045 * waveFade) }
            n = n.unit

            switch kind {
            case .out, .arc, .inn where kind != .inn || s.pointee.both:
                albedo = l.pointee.out
                if let pr = s.pointee.print, let q = ink[s.pointee.prop] {
                    let r = (uv - pr.o) * pr.dots - F2(0.5, 0.5), ix = max(0, min(pr.w - 2, Int(r.x))), iy = max(0, min(pr.h - 2, Int(r.y)))
                    let fa = max(0, min(1, r.x - Float(ix))), fb = max(0, min(1, r.y - Float(iy)))
                    let i = pr.at + iy * pr.w + ix
                    let t = Float(q[i]) * (1 - fa) + Float(q[i + 1]) * fa, u = Float(q[i + pr.w]) * (1 - fa) + Float(q[i + pr.w + 1]) * fa
                    let c = (t * (1 - fb) + u * fb) / 255
                    // sharp when close; a little ink is missing where the paper is rough
                    let k = max(1, px / pr.dots * 0.9)
                    let full = !sharp[s.pointee.prop] ? c : max(0, min(1, (c - 0.5) * k + 0.5))
                    albedo = albedo * (1 - full) + l.pointee.ink * (full * (0.97 + 0.03 * g.z))
                }
            case .out, .arc, .inn: albedo = l.pointee.inn
            case .edge: albedo = l.pointee.core * (0.94 + 0.10 * g.z)
            case .wave:
                let t = f.pointee.span, m = t / 2 + sin(a / l.pointee.wave * 2 * .pi) * (t / 2 - 0.22)
                let on = b < 0.24 || b > t - 0.24 || abs(b - m) < 0.17
                albedo = l.pointee.core * (on ? 1 : 0.30)
            }
            if s.pointee.gray, kind == .out || kind == .inn || kind == .arc && f.pointee.uy.x == 0 { albedo = albedo * 0.22 + F3(0.27, 0.27, 0.27) }
            if kind != .wave {
                let k = l.pointee.kraft
                albedo = albedo * (1 + g.z * (0.022 + 0.05 * k) + g.w * (0.015 + 0.17 * k))
            }
            if wear > 0 {
                // the surface cracks along a crease and the fibres show
                let rough = 0.5 + 0.5 * g.z + 0.6 * abs(g.w) + 0.25 * lie.z, t = max(0, min(1, (wear - 0.62) * 2.2 + rough * 0.75 - 0.42)) * l.pointee.wear * (kind == .inn ? 0.25 : 1)
                albedo = albedo * (1 - t) + (l.pointee.core * 1.02) * t
                if kind == .inn { albedo = albedo * (1 - 0.13 * wear) }
            }

            // the light that reaches this place
            let gx = max(0, min(Float(s.pointee.gw) - 1.001, (uv.x - s.pointee.lo.x) / s.pointee.step.x)), gy = max(0, min(Float(s.pointee.gh) - 1.001, (uv.y - s.pointee.lo.y) / s.pointee.step.y))
            let ix = Int(gx), iy = Int(gy), fa = gx - Float(ix), fb = gy - Float(iy), row = gp + s.pointee.light + iy * s.pointee.gw + ix
            let ga: Float = 1 - fa, gb: Float = 1 - fb, next = row + s.pointee.gw
            let here: F3 = row[0] * ga + row[1] * fa, below: F3 = next[0] * ga + next[1] * fa
            let air: F3 = here * gb + below * fb
            let face = n.dot(lamp)
            let lift: Float = texel * 1.1 + 0.2, sun: Float = face > 0 ? face * lit(p + f.pointee.n * lift, seed) : 0
            let paper: F3 = l.pointee.inn * 0.62
            var e = warm * (power * sun)
            e += cool * (ambient * air.x)
            let open: Float = min(1, air.x * 1.9), bounce: Float = air.y * (0.34 + 0.62 * open)
            e += paper * F3(1.06, 1, 0.93) * bounce
            e += under * (0.95 * air.z)
            var c = albedo * e
            // a trace of shine
            let eyeward: F3 = (d * -1).unit, hv: F3 = (eyeward + lamp).unit, spec: Float = max(0, n.dot(hv))
            let away: Float = 1 - max(0, min(1, n.dot(eyeward))), rim: Float = away * away
            let s2: Float = spec * spec, s4: Float = s2 * s2, s8: Float = s4 * s4, s16: Float = s8 * s8
            let bright: Float = sun > 0 ? min(1, sun * 3) : 0, gloss: Float = s16 * 0.055 * bright, edge: Float = rim * rim * 0.05 * air.x
            let shine: Float = (gloss + edge) * l.pointee.sheen
            c += F3(shine, shine, shine)
            return F4(c.x, c.y, c.z, 1)
        }

        @Sendable func strip(_ bi: Int) {
            let y0 = bi * band, y1 = min(h, y0 + band), sw = w * ss, sh = (y1 - y0) * ss, k = 1 / Float(ss)
            let near = UnsafeMutablePointer<Float>.allocate(capacity: sw * sh), who = UnsafeMutablePointer<Int32>.allocate(capacity: sw * sh), xs = UnsafeMutablePointer<Float>.allocate(capacity: 256)
            let seen = UnsafeMutablePointer<Int32>.allocate(capacity: 16), times = UnsafeMutablePointer<Int32>.allocate(capacity: 16)
            defer { near.deallocate(); who.deallocate(); xs.deallocate(); seen.deallocate(); times.deallocate() }
            near.initialize(repeating: 0, count: sw * sh); who.initialize(repeating: -1, count: sw * sh)
            for id in 0..<count {
                let f = fp + id
                if f.pointee.bottom < Float(y0) || f.pointee.top > Float(y1) { continue }
                let r0 = max(0, Int((f.pointee.top - Float(y0)) * Float(ss) - 0.5)), r1 = min(sh - 1, Int((f.pointee.bottom - Float(y0)) * Float(ss)))
                if r0 > r1 { continue }
                let bx = f.pointee.k.dot(self.dx) * k
                for r in r0...r1 {
                    let yy = Float(y0) + (Float(r) + 0.5) * k
                    var m = 0, e = f.pointee.e0
                    while e < f.pointee.e1 {
                        let g = ep[e]
                        if g.y <= yy, g.w > yy, m < 255 { let x = g.x + (g.z - g.x) * (yy - g.y) / (g.w - g.y); var j = m; while j > 0, xs[j - 1] > x { xs[j] = xs[j - 1]; j -= 1 }; xs[j] = x; m += 1 }
                        e += 1
                    }
                    if m < 2 { continue }
                    let a0 = f.pointee.k.dot(self.d0 + self.dy * yy)
                    var i = 0
                    while i + 1 < m {
                        let left: Float = (xs[i] * Float(ss) - 0.5).rounded(.up), right: Float = (xs[i + 1] * Float(ss) - 0.5).rounded(.up)
                        let x0 = max(0, Int(left)), x1 = min(sw - 1, Int(right) - 1)
                        if x0 <= x1 {
                            var z = a0 + bx * (Float(x0) + 0.5), at = r * sw + x0
                            for _ in x0...x1 { if z > near[at] { near[at] = z; who[at] = Int32(truncatingIfNeeded: id) }; z += bx; at += 1 }
                        }
                        i += 2
                    }
                }
            }
            let all = ss * ss, part = 1 / Float(all)
            for y in y0..<y1 { for x in 0..<w {
                var m = 0
                for v in 0..<ss { let row = who + ((y - y0) * ss + v) * sw + x * ss; for u in 0..<ss {
                    let id = row[u]; var j = 0
                    while j < m, seen[j] != id { j += 1 }
                    if j == m { seen[m] = id; times[m] = 1; m += 1 } else { times[j] += 1 }
                } }
                let fx = Float(x) + 0.5, fy = Float(y) + 0.5
                // neighbouring places look at different points of the lamp
                let spot: Float = 0.06711056 * Float(x) + 0.00583715 * Float(y), mix: Float = 52.9829189 * spot.truncatingRemainder(dividingBy: 1)
                    let noise: Float = mix - mix.rounded(.down), seed = Int(noise * 64)
                var c = F4(0, 0, 0, 0)
                for j in 0..<m {
                    let id = Int(seen[j])
                    let seenHere: F4 = id < 0 ? shadeGround(fx, fy, seed) : shade(id, fx, fy, seed), share: Float = Float(times[j]) * part
                        c += seenHere * share
                }
                let o = op + (y * w + x) * 4, al = c.w
                guard al > 0.002 else { continue }
                // bright places roll off gently instead of clipping
                @inline(__always) func put(_ v: Float) -> UInt8 {
                    var q = max(0, v / al)
                    if q > 0.72 { q = 0.72 + 0.28 * (1 - exp(-(q - 0.72) / 0.28)) }
                    let s: Float = q.squareRoot() * 4095 + (noise - 0.5) * 12
                    let at: Int = max(0, min(4095, Int(s))), v: Float = Float(cp[at]) * al + 0.5
                        return UInt8(max(0, min(255, v)))
                }
                o[0] = put(c.x); o[1] = put(c.y); o[2] = put(c.z); o[3] = UInt8(max(0, min(255, al * 255 + 0.5)))
            } }
        }
        DispatchQueue.concurrentPerform(iterations: (h + band - 1) / band, execute: strip)
        withExtendedLifetime(desk) {}
    }
}
