import Foundation

public struct RGB: Hashable, Codable, Sendable {
    public var r: Double, g: Double, b: Double
    public init(_ r: Double, _ g: Double, _ b: Double) { self.r = r; self.g = g; self.b = b }
    public init(_ hex: UInt32) { self.init(Double(hex >> 16 & 255) / 255, Double(hex >> 8 & 255) / 255, Double(hex & 255) / 255) }
    public func lit(_ k: Double) -> RGB { RGB(clamp(r * k, 0, 1), clamp(g * k, 0, 1), clamp(b * k, 0, 1)) }
    public func mixed(_ o: RGB, _ t: Double) -> RGB { RGB(mix(r, o.r, t), mix(g, o.g, t), mix(b, o.b, t)) }
    public var luma: Double { 0.299 * r + 0.587 * g + 0.114 * b }
}

public enum Paper: String, CaseIterable, Codable, Sendable {
    case kraft, white, cream, blush, rose, sun, mint, sky, lilac, sage, navy, black
    public var rgb: RGB {
        switch self {
        case .kraft: RGB(0xCB9B66); case .white: RGB(0xFAFAF8); case .cream: RGB(0xF6E7C8); case .blush: RGB(0xF6C5C0); case .rose: RGB(0xE4577A); case .sun: RGB(0xF7C948)
        case .mint: RGB(0xA9DCC3); case .sky: RGB(0x93C5EA); case .lilac: RGB(0xC3B1E8); case .sage: RGB(0x8FA886); case .navy: RGB(0x2C3E73); case .black: RGB(0x34343A)
        }
    }
    /// The other side of the sheet.
    public var inside: RGB {
        switch self { case .kraft: RGB(0xD9B283); case .white: RGB(0xF2F1EC); default: RGB(0xF7F5F0).mixed(rgb, 0.08) }
    }
}

public enum Motif: String, CaseIterable, Codable, Sendable { case none, dots, stripes, gingham, hearts, stars, waves, terrazzo }

public struct Art: Hashable, Codable, Sendable {
    public var paper: Paper = .kraft
    public var motif: Motif = .none
    public var ink: Paper = .white
    public init(_ paper: Paper = .kraft, _ motif: Motif = .none, _ ink: Paper = .white) { self.paper = paper; self.motif = motif; self.ink = ink }

    /// The pattern over an area of the flat sheet, as shapes to fill. It runs on across creases, as printed paper does.
    public func shapes(over b: Box2, scale: Double) -> (solid: [[V2]], soft: [[V2]]) {
        let s = scale
        func grid(_ step: Double, _ odd: Double, _ f: (V2, Int, Int) -> Void) {
            let y0 = Int((b.min.y / step).rounded(.down)) - 1, y1 = Int((b.max.y / step).rounded(.up)) + 1
            let x0 = Int((b.min.x / step).rounded(.down)) - 1, x1 = Int((b.max.x / step).rounded(.up)) + 1
            guard (y1 - y0) * (x1 - x0) < 6000 else { return }
            for y in y0...y1 { for x in x0...x1 { f(V2((Double(x) + (y & 1 == 0 ? 0 : odd)) * step, Double(y) * step), x, y) } }
        }
        func bars(_ step: Double, _ wide: Double, down: Bool) -> [[V2]] {
            let lo = down ? b.min.x : b.min.y, hi = down ? b.max.x : b.max.y
            return stride(from: (lo / step).rounded(.down) * step, through: hi, by: step).map { q in
                down ? [V2(q, b.min.y), V2(q + wide, b.min.y), V2(q + wide, b.max.y), V2(q, b.max.y)] : [V2(b.min.x, q), V2(b.max.x, q), V2(b.max.x, q + wide), V2(b.min.x, q + wide)]
            }
        }
        var out: [[V2]] = []
        switch motif {
        case .none: return ([], [])
        case .dots: grid(9 * s, 0.5) { c, _, _ in out.append(Poly.arc(c, 1.9 * s, 0, 2 * .pi, steps: 14).dropLast()) }
        case .stripes: out = bars(9 * s, 4.5 * s, down: true)
        case .gingham: return ([], bars(10 * s, 5 * s, down: true) + bars(10 * s, 5 * s, down: false))
        case .hearts: grid(13 * s, 0.5) { c, _, _ in
            out.append((0..<20).map { let a = 2 * Double.pi * Double($0) / 20, k = 0.17 * s
                let h = Poly.heart(a); return V2(c.x + h.x * k, c.y + h.y * k) }) }
        case .stars: grid(14 * s, 0.5) { c, x, y in
            let r = ((x &* 7 &+ y &* 13) & 3 == 0 ? 3.6 : 2.4) * s, q = Double((x &* 5 &+ y &* 3) & 7) * 0.2
            out.append((0..<10).map { (i: Int) -> V2 in
                let a: Double = Double.pi / 5 * Double(i) + Double.pi / 2 + q, l: Double = i & 1 == 0 ? r : r * 0.45
                return V2(c.x + l * cos(a), c.y + l * sin(a))
            }) }
        case .waves:
            let step = 8 * s, len = 16 * s
            for q in stride(from: (b.min.y / step).rounded(.down) * step - step, through: b.max.y + step, by: step) {
                var up: [V2] = [], down: [V2] = []
                for x in stride(from: (b.min.x / len).rounded(.down) * len, through: b.max.x + len, by: len / 10) {
                    let y = q + sin(x / len * 2 * .pi) * 2.1 * s
                    up.append(V2(x, y + 0.9 * s)); down.append(V2(x, y - 0.9 * s))
                }
                out.append(down + up.reversed())
            }
        case .terrazzo: grid(8 * s, 0) { c, x, y in
            var h = UInt64(bitPattern: Int64(x &* 73_856_093 ^ y &* 19_349_663)) &* 0x9E37_79B9_7F4A_7C15
            func next() -> Double { h ^= h >> 29; h = h &* 0xBF58_476D_1CE4_E5B9; h ^= h >> 32; return Double(h % 1000) / 1000 }
            let m = V2(c.x + next() * 6 * s, c.y + next() * 6 * s), r = (1.1 + next() * 1.9) * s, q = next() * 6, n = 4 + Int(next() * 3)
            out.append((0..<n).map { let a = q + 2 * Double.pi * Double($0) / Double(n), l = r * (0.65 + 0.35 * next()); return V2(m.x + l * cos(a), m.y + l * sin(a)) }) }
        }
        return (out, [])
    }
}

extension Catalog {
    /// The paper each box wears in the shop window.
    public static func art(_ s: StyleID) -> Art {
        switch s {
        case .gift: Art(.blush, .dots, .white)
        case .drawer: Art(.navy, .stars, .cream)
        case .pillow: Art(.white, .stripes, .rose)
        case .bag: Art(.mint, .hearts, .white)
        case .hex: Art(.lilac, .terrazzo, .cream)
        case .round: Art(.sun, .waves, .white)
        case .tuck: Art(.cream, .terrazzo, .sage)
        case .mailer: Art(.kraft)
        case .tray: Art(.sage, .dots, .cream)
        case .divider: Art(.kraft)
        case .card: Art(.sky, .gingham, .white)
        case .pyramid: Art(.rose, .stars, .white)
        case .slice: Art(.white, .gingham, .rose)
        case .explosion: Art(.black, .hearts, .rose)
        case .popcorn: Art(.white, .stripes, .rose)
        case .cone: Art(.sun, .dots, .rose)
        case .envelope: Art(.kraft)
        case .heart: Art(.rose, .dots, .white)
        case .oval: Art(.sky, .waves, .white)
        case .star: Art(.sun, .stars, .white)
        case .flower: Art(.lilac, .dots, .white)
        case .petal: Art(.mint, .dots, .white)
        case .book: Art(.sage, .terrazzo, .cream)
        case .hinged: Art(.cream, .dots, .rose)
        case .shoulder: Art(.black, .dots, .cream)
        case .coffin: Art(.black, .stars, .lilac)
        case .cutcorner: Art(.white, .hearts, .rose)
        case .chest: Art(.kraft, .stripes, .cream)
        case .gem: Art(.sky)
        case .tetra: Art(.mint, .gingham, .white)
        case .sleeve: Art(.rose, .stripes, .white)
        case .hangtab: Art(.navy, .waves, .sky)
        case .shipper: Art(.kraft)
        case .bookwrap: Art(.kraft)
        case .display: Art(.sun, .dots, .white)
        case .prism: Art(.lilac, .stripes, .white)
        case .locktray: Art(.white, .terrazzo, .navy)
        case .dispenser: Art(.blush, .waves, .white)
        case .slipcase: Art(.navy, .terrazzo, .cream)
        case .takeout: Art(.white, .dots, .navy)
        case .burger: Art(.kraft)
        case .fries: Art(.rose, .stripes, .white)
        case .cakebox: Art(.blush, .gingham, .white)
        case .sandwich: Art(.kraft)
        case .cup: Art(.sun, .stripes, .white)
        case .milk: Art(.sky, .dots, .white)
        case .carry: Art(.mint, .stripes, .white)
        case .cracker: Art(.sky, .stars, .white)
        case .house: Art(.white, .hearts, .rose)
        case .lantern: Art(.navy)
        case .basket: Art(.mint, .gingham, .white)
        case .pointed: Art(.blush, .dots, .white)
        case .pocket: Art(.sage, .terrazzo, .cream)
        case .matchbook: Art(.sun, .stripes, .white)
        case .folder: Art(.navy, .dots, .sky)
        case .insert: Art(.white)
        case .file: Art(.sun, .gingham, .white)
        case .frame: Art(.white)
        case .moon: Art(.navy, .stars, .sun)
        case .egg: Art(.mint, .dots, .white)
        case .cloud: Art(.sky, .dots, .white)
        case .bone: Art(.cream, .dots, .rose)
        case .bear: Art(.kraft, .dots, .cream)
        case .bunny: Art(.white, .hearts, .blush)
        case .butterfly: Art(.lilac, .stars, .white)
        case .arch: Art(.sage, .terrazzo, .cream)
        case .fir: Art(.sage, .stars, .cream)
        case .cross: Art(.white, .stripes, .sky)
        case .pumpkin: Art(.sun, .stripes, .rose)
        case .ghost: Art(.white, .stars, .lilac)
        case .drawers: Art(.mint, .stripes, .white)
        case .tissue: Art(.sky, .waves, .white)
        case .crate: Art(.kraft)
        case .organizer: Art(.sage, .terrazzo, .cream)
        case .castle: Art(.lilac, .stripes, .white)
        case .crown: Art(.sun, .stars, .white)
        case .wrapper: Art(.mint, .dots, .white)
        case .valet: Art(.navy)
        case .pine: Art(.sage, .stars, .cream)
        case .purse: Art(.rose, .dots, .white)
        case .bowl: Art(.sky, .terrazzo, .white)
        case .twist: Art(.lilac, .waves, .white)
        case .ball: Art(.sun, .stars, .white)
        case .riser: Art(.white)
        case .tent: Art(.cream)
        case .pencil: Art(.sun, .stripes, .white)
        case .fliptop: Art(.sky, .stripes, .white)
        default: sign(s)
        }
    }
    /// Letters and digits take turns, so that a whole shelf of them is as bright as sweets.
    private static func sign(_ s: StyleID) -> Art {
        let all: [Art] = [Art(.rose, .dots, .white), Art(.sun, .stripes, .white), Art(.mint, .dots, .white), Art(.sky, .stars, .white), Art(.blush, .gingham, .white), Art(.lilac, .stripes, .white), Art(.navy, .stars, .sun)]
        return all[(StyleID.allCases.filter { $0.sign != nil }.firstIndex(of: s) ?? 0) % all.count]
    }
}
