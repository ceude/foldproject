import Foundation

public struct V2: Hashable, Codable, Sendable {
    public var x: Double, y: Double
    public init(_ x: Double, _ y: Double) { self.x = x; self.y = y }
    public static func + (a: V2, b: V2) -> V2 { V2(a.x + b.x, a.y + b.y) }
    public static func - (a: V2, b: V2) -> V2 { V2(a.x - b.x, a.y - b.y) }
    public static func * (a: V2, k: Double) -> V2 { V2(a.x * k, a.y * k) }
    public var length: Double { (x * x + y * y).squareRoot() }
    public var unit: V2 { let l = length; return l < 1e-12 ? V2(0, 0) : V2(x / l, y / l) }
    /// A quarter turn to the left.
    public var left: V2 { V2(-y, x) }
    public func dot(_ b: V2) -> Double { x * b.x + y * b.y }
    public func cross(_ b: V2) -> Double { x * b.y - y * b.x }
    public func turned(_ a: Double) -> V2 { V2(x * cos(a) - y * sin(a), x * sin(a) + y * cos(a)) }
}

public struct V3: Hashable, Sendable {
    public var x: Double, y: Double, z: Double
    public init(_ x: Double, _ y: Double, _ z: Double) { self.x = x; self.y = y; self.z = z }
    public static func + (a: V3, b: V3) -> V3 { V3(a.x + b.x, a.y + b.y, a.z + b.z) }
    public static func - (a: V3, b: V3) -> V3 { V3(a.x - b.x, a.y - b.y, a.z - b.z) }
    public static func * (a: V3, k: Double) -> V3 { V3(a.x * k, a.y * k, a.z * k) }
    public var length: Double { (x * x + y * y + z * z).squareRoot() }
    public var unit: V3 { let l = length; return l < 1e-12 ? V3(0, 0, 0) : V3(x / l, y / l, z / l) }
    public func dot(_ b: V3) -> Double { x * b.x + y * b.y + z * b.z }
    public func cross(_ b: V3) -> V3 { V3(y * b.z - z * b.y, z * b.x - x * b.z, x * b.y - y * b.x) }
}

/// A rotation followed by a move.
public struct Move: Sendable {
    public var ex = V3(1, 0, 0), ey = V3(0, 1, 0), ez = V3(0, 0, 1), o = V3(0, 0, 0)
    public init() {}
    public func turn(_ v: V3) -> V3 { ex * v.x + ey * v.y + ez * v.z }
    public func callAsFunction(_ p: V3) -> V3 { turn(p) + o }
    public func after(_ b: Move) -> Move {
        var r = Move()
        r.ex = turn(b.ex); r.ey = turn(b.ey); r.ez = turn(b.ez); r.o = self(b.o)
        return r
    }
    /// The way back.
    public var back: Move {
        var r = Move()
        r.ex = V3(ex.x, ey.x, ez.x); r.ey = V3(ex.y, ey.y, ez.y); r.ez = V3(ex.z, ey.z, ez.z)
        r.o = r.turn(o) * -1
        return r
    }
    public static func shift(_ v: V3) -> Move { var r = Move(); r.o = v; return r }
    /// Turns by `a` around the line through `p` in the direction `axis`.
    public static func around(_ axis: V3, _ a: Double, at p: V3 = V3(0, 0, 0)) -> Move {
        let k = axis.unit, c = cos(a), s = sin(a)
        func rot(_ v: V3) -> V3 { v * c + k.cross(v) * s + k * (k.dot(v) * (1 - c)) }
        var r = Move()
        r.ex = rot(V3(1, 0, 0)); r.ey = rot(V3(0, 1, 0)); r.ez = rot(V3(0, 0, 1))
        r.o = p - rot(p)
        return r
    }
}

public struct Box2: Equatable, Sendable {
    public var min: V2, max: V2
    public init(_ a: V2, _ b: V2) { min = a; max = b }
    public init?(_ p: [V2]) {
        guard let f = p.first else { return nil }
        min = f; max = f
        for v in p { min = V2(Swift.min(min.x, v.x), Swift.min(min.y, v.y)); max = V2(Swift.max(max.x, v.x), Swift.max(max.y, v.y)) }
    }
    public var w: Double { max.x - min.x }
    public var h: Double { max.y - min.y }
    public var center: V2 { V2((min.x + max.x) / 2, (min.y + max.y) / 2) }
    public func union(_ b: Box2) -> Box2 { Box2(V2(Swift.min(min.x, b.min.x), Swift.min(min.y, b.min.y)), V2(Swift.max(max.x, b.max.x), Swift.max(max.y, b.max.y))) }
}

public enum Poly {
    /// The outline of a heart, about 32 wide, at the angle `a`.
    static func heart(_ a: Double) -> V2 {
        let x: Double = 16 * pow(sin(a), 3)
        var y: Double = 13 * cos(a)
        y -= 5 * cos(2 * a); y -= 2 * cos(3 * a); y -= cos(4 * a)
        return V2(x, y)
    }
    /// Twice positive when the corners run against the clock.
    public static func area(_ p: [V2]) -> Double {
        var s = 0.0
        for i in p.indices { s += p[i].cross(p[(i + 1) % p.count]) }
        return s / 2
    }
    public static func middle(_ p: [V2]) -> V2 {
        let a = area(p)
        guard abs(a) > 1e-9 else { return p.reduce(V2(0, 0), +) * (1 / Double(Swift.max(1, p.count))) }
        var c = V2(0, 0)
        for i in p.indices { let q = p[(i + 1) % p.count], k = p[i].cross(q); c = c + (p[i] + q) * k }
        return c * (1 / (6 * a))
    }
    public static func contains(_ p: [V2], _ v: V2) -> Bool {
        var inside = false, j = p.count - 1
        for i in p.indices {
            if (p[i].y > v.y) != (p[j].y > v.y), v.x < (p[j].x - p[i].x) * (v.y - p[i].y) / (p[j].y - p[i].y) + p[i].x { inside.toggle() }
            j = i
        }
        return inside
    }
    /// Points on an arc, both ends included.
    public static func arc(_ c: V2, _ r: Double, _ a: Double, _ b: Double, steps: Int? = nil) -> [V2] {
        let parts: Double = (abs(b - a) / (Double.pi / 36)).rounded(.up), n: Int = steps ?? Swift.max(3, Int(parts))
        return (0...n).map { (i: Int) -> V2 in let t: Double = a + (b - a) * Double(i) / Double(n); return V2(c.x + r * cos(t), c.y + r * sin(t)) }
    }
    /// A regular polygon with one side flat at the bottom.
    public static func regular(_ n: Int, radius r: Double) -> [V2] {
        (0..<n).map { let a = -Double.pi / 2 + Double.pi / Double(n) * (2 * Double($0) - 1) ; return V2(r * cos(a), r * sin(a)) }
    }
}

@inline(__always) public func mix(_ a: Double, _ b: Double, _ t: Double) -> Double { a + (b - a) * t }
@inline(__always) public func clamp(_ v: Double, _ a: Double, _ b: Double) -> Double { Swift.min(b, Swift.max(a, v)) }
public func rad(_ d: Double) -> Double { d * .pi / 180 }
public func ease(_ t: Double) -> Double { let x = clamp(t, 0, 1); return x * x * (3 - 2 * x) }
