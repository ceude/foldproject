import Foundation

public enum Part: String, Sendable { case face, flap, glue, tuck }

/// One flat piece of card between creases. It hangs on its parent along `hinge` and turns towards the inside of the box.
public struct Panel: Sendable {
    public var poly: [V2]
    public var holes: [[V2]] = []
    public var parent: Int = -1
    public var hinge: (V2, V2) = (V2(0, 0), V2(0, 0))
    /// How far it folds, in degrees. Positive goes up, towards the inside.
    public var angle: Double = 0
    public var from: Double = 0, to: Double = 1
    public var part: Part = .face
    /// How far inside it lies where card lies on card.
    public var layer: Double = 0
    /// How far apart two layers are drawn, in thicknesses of the material.
    public static let pile = 1.3
    /// A bend rather than a crease: not scored, not drawn.
    public var soft = false
    /// Held in further than it stays, in degrees, while the panel it hangs on closes between `from` and `to`: fingers do that, or the flap would catch on the wall.
    public var held: (by: Double, from: Double, to: Double) = (0, 0, 1)
    /// Folds that push each other along, such as the top of a milk carton: the angle at every moment, worked out beforehand. Takes the place of `angle`, `from` and `to`.
    public var track: [(t: Double, angle: Double)] = []
}

/// Where a finished piece ends up next to the others.
public struct Place: Sendable {
    public var at = V3(0, 0, 0)
    public var turnX: Double = 0, turnZ: Double = 0
    public var from: Double = 0.6, to: Double = 1
    /// How far it is lifted on the way.
    public var lift: Double = 0
    /// The last part of the way, 0 to 1, goes straight down from `lift` above the place.
    public var drop: Double = 0
    /// Goes up to its height at once and then straight in from the front, as a drawer does.
    public var level = false
    /// The piece it is glued to. From then on it goes where that one goes.
    public var on: Int?
    public init(at: V3 = V3(0, 0, 0), turnX: Double = 0, turnZ: Double = 0, from: Double = 0.6, to: Double = 1, lift: Double = 0, drop: Double = 0, on: Int? = nil) {
        self.at = at; self.turnX = turnX; self.turnZ = turnZ; self.from = from; self.to = to; self.lift = lift; self.drop = drop; self.on = on
    }
    /// How far along it is at `t`, and how high above the line from where it lay to where it goes.
    func way(_ t: Double, rise: Double) -> (along: Double, up: Double) {
        let p = clamp((t - from) / max(0.0001, to - from), 0, 1)
        if level { let e = ease((p - 0.45) / 0.55); return (e, rise * (ease(p / 0.25) - e)) }
        guard drop > 0 else { let e = ease(p); return (e, lift * sin(.pi * e)) }
        // up, across, and down when it is over its place
        let k = p / (1 - drop), e = ease((k - 0.3) / 0.7), high = rise + lift
        return (e, high * ease(k / 0.45) - rise * e - lift * ease((p - 1 + drop) / drop))
    }
}

public struct Piece: Sendable {
    public var name: String
    public var panels: [Panel]
    /// Extra creases that the 3D view leaves flat, such as the side folds of a bag.
    public var creases: [(V2, V2)] = []
    /// Where two panels are one sheet although neither hangs on the other.
    public var joins: [(V2, V2)] = []
    /// Stands the piece up while it folds: degrees around its lower edge.
    public var stand: Double = 0
    /// How far it turns on the table while it stands up, in degrees.
    public var spin: Double = 0
    /// Lies the way it will stand from the beginning.
    public var stood = false
    /// Stands on its head from the first to the second moment, so that the bottom can be closed: turned over within `over[0]`, back within `over[1]`.
    public var over: [ClosedRange<Double>] = []
    /// The least room it needs on the table once it is no longer flat.
    public var room: Double = 0
    public var place = Place()
    public var count = 1
    /// Both sides are seen in the finished box, so both wear the paper and are printed.
    public var both = false
    /// What is printed on a part that ends up under glue: which strip comes next.
    public var note: (text: String, at: V2)?

    public init(_ name: String) { self.name = name; panels = [] }

    public var bounds: Box2 { Box2(panels.flatMap(\.poly)) ?? Box2(V2(0, 0), V2(0, 0)) }

    @discardableResult public mutating func root(_ poly: [V2], _ part: Part = .face) -> Int {
        panels.append(Panel(poly: poly, part: part)); return panels.count - 1
    }

    /// Hangs a new panel on side `side` of `parent`. In `shape`, x runs along the side and y away from it.
    @discardableResult public mutating func add(_ parent: Int, side: Int, _ shape: [V2], fold: Double, _ from: Double, _ to: Double,
                                                _ part: Part = .face, layer: Double = 0, soft: Bool = false, holes: [[V2]] = []) -> Int {
        let p = panels[parent].poly, a = p[side], b = p[(side + 1) % p.count]
        let ex = (a - b).unit, ey = ex.left
        func out(_ v: V2) -> V2 { b + ex * v.x + ey * v.y }
        var n = Panel(poly: shape.map(out))
        n.holes = holes.map { $0.map(out) }
        let on = shape.filter { abs($0.y) < 1e-9 }.map(\.x)
        n.hinge = (out(V2(on.min() ?? 0, 0)), out(V2(on.max() ?? 0, 0)))
        n.parent = parent; n.angle = fold; n.from = from; n.to = to; n.part = part; n.layer = layer; n.soft = soft
        panels.append(n)
        return panels.count - 1
    }

    public func side(_ panel: Int, _ side: Int) -> Double {
        let p = panels[panel].poly
        return (p[(side + 1) % p.count] - p[side]).length
    }
}

extension Place {
    /// How far to the side it has come, 0 to 1.
    func across(_ t: Double, _ along: Double) -> Double { level ? ease((clamp((t - from) / max(0.0001, to - from), 0, 1) - 0.12) / 0.33) : along }
}
extension Piece {
    /// The same folding at other moments: every pair says which moment becomes which.
    mutating func retime(_ m: [(Double, Double)]) {
        func at(_ t: Double) -> Double {
            guard let i = m.firstIndex(where: { $0.0 >= t }) else { return m[m.count - 1].1 }
            guard i > 0 else { return m[0].1 }
            return mix(m[i - 1].1, m[i].1, (t - m[i - 1].0) / max(1e-9, m[i].0 - m[i - 1].0))
        }
        for i in panels.indices {
            panels[i].from = at(panels[i].from); panels[i].to = at(panels[i].to)
            panels[i].held.from = at(panels[i].held.from); panels[i].held.to = at(panels[i].held.to)
            panels[i].track = panels[i].track.map { (at($0.t), $0.angle) }
        }
        over = over.map { at($0.lowerBound)...at($0.upperBound) }
        place.from = at(place.from); place.to = at(place.to)
    }
}

public struct Line2: Sendable { public var a: V2, b: V2; public init(_ a: V2, _ b: V2) { self.a = a; self.b = b } }

/// The lines a piece is made with.
public struct Lines: Sendable {
    public var cuts: [[V2]] = []        // closed when first == last
    public var folds: [[V2]] = []
    public var glue: [[V2]] = []
    public var outline: [[V2]] = []     // every panel, for filling
}

extension Piece {
    /// Works out what to cut and what to score: the edges of all panels, less the parts where another panel hangs on.
    public func lines() -> Lines {
        var out = Lines(), done: [Line2] = []
        func minus(_ s: Line2, _ holes: [Line2]) -> [Line2] {
            let d = s.b - s.a, l = d.length
            guard l > 1e-6 else { return [] }
            let u = d * (1 / l)
            var gaps: [(Double, Double)] = []
            for h in holes {
                let p = h.a - s.a, q = h.b - s.a
                guard abs(u.cross(p)) < 0.02, abs(u.cross(q)) < 0.02 else { continue }
                let x = min(u.dot(p), u.dot(q)), y = max(u.dot(p), u.dot(q))
                if y > 0.02, x < l - 0.02 { gaps.append((max(0, x), min(l, y))) }
            }
            guard !gaps.isEmpty else { return [s] }
            gaps.sort { $0.0 < $1.0 }
            var at = 0.0, r: [Line2] = []
            for g in gaps {
                if g.0 - at > 0.02 { r.append(Line2(s.a + u * at, s.a + u * g.0)) }
                at = max(at, g.1)
            }
            if l - at > 0.02 { r.append(Line2(s.a + u * at, s.b)) }
            return r
        }
        let hinges = panels.filter { $0.parent >= 0 }.map { Line2($0.hinge.0, $0.hinge.1) } + joins.map { Line2($0.0, $0.1) }
        var folds: [Line2] = []
        for p in panels {
            out.outline.append(p.poly)
            if p.part == .glue { out.glue.append(p.poly) }
            for i in p.poly.indices {
                for s in minus(Line2(p.poly[i], p.poly[(i + 1) % p.poly.count]), hinges) { done += minus(s, done) }
            }
            for h in p.holes where h.count > 2 { out.cuts.append(h + [h[0]]) }
            if p.parent >= 0, !p.soft { folds.append(Line2(p.hinge.0, p.hinge.1)) }
        }
        // what is left where two strips meet at a hair's breadth is no cut
        out.cuts += Self.join(done).filter { c in zip(c, c.dropFirst()).reduce(0) { $0 + ($1.1 - $1.0).length } > 0.06 }
        out.folds = Self.join(Self.merge(folds + creases.map { Line2($0.0, $0.1) }), bend: 0.6)
        return out
    }

    /// Strings loose lines together, so a cutting machine goes round without lifting the blade.
    static func join(_ lines: [Line2], bend: Double = .pi) -> [[V2]] {
        // creases are only joined where they go on without a corner
        struct Key: Hashable { var x: Int, y: Int }
        func key(_ v: V2) -> Key { Key(x: Int((v.x * 20).rounded()), y: Int((v.y * 20).rounded())) }
        var at: [Key: [Int]] = [:]
        for (i, l) in lines.enumerated() { at[key(l.a), default: []].append(i); at[key(l.b), default: []].append(i) }
        var used = [Bool](repeating: false, count: lines.count), out: [[V2]] = []
        func next(_ path: [V2]) -> Int? {
            let v = path[path.count - 1], k = key(v), way = (v - path[path.count - 2]).unit
            func straight(_ l: Line2) -> Bool {
                if bend >= .pi { return true }
                let to = ((l.a - v).length < 0.08 ? l.b - v : l.a - v).unit
                return way.dot(to) > cos(bend)
            }
            for dx in [0, -1, 1] { for dy in [0, -1, 1] { if let i = at[Key(x: k.x + dx, y: k.y + dy)]?.first(where: { !used[$0] && ((lines[$0].a - v).length < 0.08 || (lines[$0].b - v).length < 0.08) && straight(lines[$0]) }) { return i } } }
            return nil
        }
        for i in lines.indices where !used[i] {
            used[i] = true
            var path = [lines[i].a, lines[i].b]
            for _ in 0..<2 {
                while let j = next(path) {
                    used[j] = true
                    path.append((lines[j].a - path[path.count - 1]).length < 0.08 ? lines[j].b : lines[j].a)
                }
                if (path[0] - path[path.count - 1]).length < 0.08 { path[path.count - 1] = path[0]; break }
                path.reverse()
            }
            out.append(straighten(path))
        }
        return out
    }

    /// Drops corners that lie on a straight line.
    static func straighten(_ p: [V2]) -> [V2] {
        guard p.count > 2 else { return p }
        var p = p, r = [p[0]]
        for i in stride(from: p.count - 2, to: 0, by: -1) where p.count > 4 && (p[i] - p[i + 1]).length < 0.02 || i == 1 && (p[1] - p[0]).length < 0.02 { p.remove(at: i) }
        for i in 1..<(p.count - 1) {
            let a = r[r.count - 1], u = (p[i] - a).unit, v = (p[i + 1] - p[i]).unit
            if abs(u.cross(v)) > 1e-4 || u.dot(v) < 0 { r.append(p[i]) }
        }
        r.append(p[p.count - 1])
        return r
    }

    /// Creases in one line become one crease.
    static func merge(_ lines: [Line2]) -> [Line2] {
        var out: [Line2] = []
        for l in lines {
            var l = l, grew = true
            while grew {
                grew = false
                for (i, o) in out.enumerated() {
                    let u = (o.b - o.a).unit
                    guard abs(u.cross(l.a - o.a)) < 0.02, abs(u.cross(l.b - o.a)) < 0.02 else { continue }
                    let len = (o.b - o.a).length, x = min(u.dot(l.a - o.a), u.dot(l.b - o.a)), y = max(u.dot(l.a - o.a), u.dot(l.b - o.a))
                    if y >= -0.05, x <= len + 0.05 {
                        l = Line2(o.a + u * min(0, x), o.a + u * max(len, y)); out.remove(at: i); grew = true
                        break
                    }
                }
            }
            out.append(l)
        }
        return out
    }
}
