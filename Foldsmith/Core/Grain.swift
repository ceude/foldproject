import Foundation

typealias F2 = SIMD2<Float>
typealias F3 = SIMD3<Float>
typealias F4 = SIMD4<Float>

extension V3 { var f: F3 { F3(Float(x), Float(y), Float(z)) } }
extension V2 { var f: F2 { F2(Float(x), Float(y)) } }
extension F3 {
    @inline(__always) func dot(_ b: F3) -> Float { let p = self * b; return p.x + p.y + p.z }
    @inline(__always) var unit: F3 { self * (1 / max(1e-12, dot(self)).squareRoot()) }
}
extension F2 { @inline(__always) func dot(_ b: F2) -> Float { x * b.x + y * b.y } }

/// The surface of paper: how it slopes, how it clouds and where its fibres lie. One tile, repeated without a seam.
final class Grain: @unchecked Sendable {
    static let tile = Grain()
    static let n = 512
    /// Millimetres per point of the tile.
    static let mm: Float = 0.2
    /// Four sizes, for looking from further away. Each point: slope x, slope y, cloud, fibre.
    let maps: [UnsafeMutablePointer<F4>]

    private init() {
        let n = Self.n, m = n - 1
        var seed: UInt64 = 0x51_7CC1_B727_220A
        func rnd() -> Float { seed ^= seed << 13; seed ^= seed >> 7; seed ^= seed << 17; return Float(seed >> 40) / Float(1 << 24) }
        func noise(_ steps: [(Int, Float)]) -> [Float] {
            var out = [Float](repeating: 0, count: n * n)
            for (cell, k) in steps {
                let g = n / cell, v = (0..<(g * g)).map { _ in rnd() * 2 - 1 }
                for y in 0..<n { for x in 0..<n {
                    let fx = Float(x) / Float(cell), fy = Float(y) / Float(cell), ix = Int(fx), iy = Int(fy)
                    var a = fx - Float(ix), b = fy - Float(iy); a = a * a * (3 - 2 * a); b = b * b * (3 - 2 * b)
                    let p = v[(iy % g) * g + ix % g], q = v[(iy % g) * g + (ix + 1) % g], r = v[((iy + 1) % g) * g + ix % g], s = v[((iy + 1) % g) * g + (ix + 1) % g]
                    let t = p + (q - p) * a, u = r + (s - r) * a
                    out[y * n + x] += k * (t + (u - t) * b)
                } }
            }
            return out
        }
        var height = noise([(2, 0.30), (4, 0.45), (8, 0.5), (16, 0.45)])
        let cloud = noise([(8, 0.25), (16, 0.4), (64, 0.6)])
        var fibre = [Float](repeating: 0, count: n * n)
        // short bent hairs, most of them faint
        for i in 0..<7600 {
            var x = rnd() * Float(n), y = rnd() * Float(n), a = rnd() * 2 * .pi
            let len = 3 + Int(rnd() * 13), bend = (rnd() - 0.5) * 0.12, dark = i % 5 < 3, k = (dark ? -0.9 : 0.8) * (0.12 + 0.88 * rnd() * rnd() * rnd())
            for j in 0..<len {
                let fade = min(1, min(Float(j), Float(len - j)) / 4), ix = Int(x) & m, iy = Int(y) & m, tx = x - x.rounded(.down), ty = y - y.rounded(.down)
                for (dx, dy, w) in [(0, 0, (1 - tx) * (1 - ty)), (1, 0, tx * (1 - ty)), (0, 1, (1 - tx) * ty), (1, 1, tx * ty)] {
                    let at = ((iy + dy) & m) * n + ((ix + dx) & m)
                    fibre[at] += k * w * fade; height[at] += abs(k) * w * fade * 0.5
                }
                x += cos(a); y += sin(a); a += bend
                if x < 0 { x += Float(n) }; if y < 0 { y += Float(n) }
            }
        }
        var out: [UnsafeMutablePointer<F4>] = []
        let base = UnsafeMutablePointer<F4>.allocate(capacity: n * n)
        for y in 0..<n { for x in 0..<n {
            let dx = height[y * n + ((x + 1) & m)] - height[y * n + ((x - 1) & m)], dy = height[((y + 1) & m) * n + x] - height[((y - 1) & m) * n + x]
            base[y * n + x] = F4(dx, dy, cloud[y * n + x], max(-1.3, min(1.3, fibre[y * n + x])))
        } }
        out.append(base)
        var size = n
        for _ in 0..<3 {
            let s = size / 2, from = out[out.count - 1], to = UnsafeMutablePointer<F4>.allocate(capacity: s * s)
            for y in 0..<s { for x in 0..<s { to[y * s + x] = (from[2 * y * size + 2 * x] + from[2 * y * size + 2 * x + 1] + from[(2 * y + 1) * size + 2 * x] + from[(2 * y + 1) * size + 2 * x + 1]) * 0.25 } }
            out.append(to); size = s
        }
        maps = out
    }

    /// The surface at a place on the sheet, in millimetres.
    @inline(__always) func at(_ p: F2, _ level: Int) -> F4 {
        let n = Self.n >> level, m = n - 1, k = 1 / (Self.mm * Float(1 << level)), map = maps[level]
        let x = p.x * k, y = p.y * k, fx = x.rounded(.down), fy = y.rounded(.down), a = x - fx, b = y - fy
        let ix = Int(fx) & m, iy = (Int(fy) & m) * n, jx = (ix + 1) & m, jy = (iy + n) & (n * n - 1)
        let t = map[iy + ix] * (1 - a) + map[iy + jx] * a, u = map[jy + ix] * (1 - a) + map[jy + jx] * a
        return t * (1 - b) + u * b
    }
}

/// The pattern as it lies on each panel: how much ink there is, from 0 to 255.
public final class Print: @unchecked Sendable {
    /// Points per millimetre; fewer on very large sheets.
    let dots: Float
    struct Sheet { var o: F2; var w: Int, h: Int, at: Int }
    var sheets: [[Sheet]] = []
    var ink: [UInt8] = []

    public convenience init?(_ rig: Rig, _ art: Art) {
        guard art.motif != .none else { return nil }
        let scale = Photo.motifScale(rig)
        self.init(rig) { _, _, b in art.shapes(over: b, scale: scale) }
    }
    /// Anything drawn on the flat pieces: asked for each panel by piece and number.
    public init(_ rig: Rig, drawing: (Int, Int, Box2) -> (solid: [[V2]], soft: [[V2]])) {
        var area = 1.0
        for piece in rig.pieces { for p in piece.panels { let b = Box2(p.poly)!; area += (b.w + 3) * (b.h + 3) } }
        let k = min(5, (2_600_000 / area).squareRoot())
        dots = Float(k)
        for (n, piece) in rig.pieces.enumerated() {
            var row: [Sheet] = []
            for (m, p) in piece.panels.enumerated() {
                let b = Box2(p.poly)!, o = b.min - V2(1.5, 1.5), w = Int((b.w + 3) * k) + 2, h = Int((b.h + 3) * k) + 2
                let shapes = drawing(n, m, Box2(o, b.max + V2(1.5, 1.5)))
                var sum = [Float](repeating: 0, count: w * h)
                if !shapes.solid.isEmpty { Self.fill(shapes.solid, o, k, w, h) { i, c in sum[i] = min(1, sum[i] + c) } }
                for s in shapes.soft { Self.fill([s], o, k, w, h) { i, c in sum[i] += (1 - sum[i]) * 0.45 * c } }
                row.append(Sheet(o: o.f, w: w, h: h, at: ink.count))
                ink.append(contentsOf: sum.map { UInt8($0 * 255 + 0.5) })
            }
            sheets.append(row)
        }
    }

    private static func fill(_ shapes: [[V2]], _ o: V2, _ k: Double, _ w: Int, _ h: Int, _ put: (Int, Float) -> Void) {
        let sub = 4
        var xs: [Double] = []
        for s in shapes {
            let q = s.map { ($0 - o) * k }
            guard let b = Box2(q) else { continue }
            let y0 = max(0, Int(b.min.y)), y1 = min(h - 1, Int(b.max.y))
            guard y1 >= y0, b.max.x > 0, b.min.x < Double(w) else { continue }
            for y in y0...y1 { for v in 0..<sub {
                let yy = Double(y) + (Double(v) + 0.5) / Double(sub)
                xs.removeAll(keepingCapacity: true)
                for i in q.indices { let a = q[i], b = q[(i + 1) % q.count]; if (a.y <= yy) != (b.y <= yy) { xs.append(a.x + (b.x - a.x) * (yy - a.y) / (b.y - a.y)) } }
                xs.sort()
                for i in stride(from: 0, to: xs.count - 1, by: 2) {
                    let a = max(0, xs[i]), b = min(Double(w), xs[i + 1])
                    guard b > a else { continue }
                    let ia = Int(a), ib = min(w - 1, Int(b))
                    if ia == ib { put(y * w + ia, Float(b - a) / Float(sub)) } else {
                        put(y * w + ia, Float(Double(ia + 1) - a) / Float(sub))
                        if ib > ia + 1 { for x in (ia + 1)..<ib { put(y * w + x, 1 / Float(sub)) } }
                        put(y * w + ib, Float(b - Double(ib)) / Float(sub))
                    }
                }
            } }
        }
    }
}
