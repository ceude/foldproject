// Layout and drawing.
typealias P = ProposedViewSize

@MainActor public final class Out {
    var s: [String] = []; var ids = 0
    var full = CGRect.zero, safe = CGRect.zero
    public var taps: [(name: String, rect: CGRect, act: () -> Void)] = []
    public var texts: [String] = []
    /// Texts that were cut off or shrunk, for finding what does not fit.
    public var tight: [String] = []
    func id(_ p: String) -> String { ids += 1; return "\(p)\(Out.seed)_\(ids)" }
    static var seed = 0
    func put(_ x: String) { s.append(x) }
    func fill(_ p: Path, _ style: Paint, _ r: CGRect, _ e: EnvironmentValues, eo: Bool = false, extra: String = "") {
        let (c, o) = paint(style, r, e); if o <= 0 { return }
        put("<path d='\(p.d)' fill='\(c)'\(o < 1 ? " fill-opacity='\(num3(o))'" : "")\(eo ? " fill-rule='evenodd'" : "")\(extra)/>")
    }
    func stroke(_ p: Path, _ style: Paint, _ st: StrokeStyle, _ r: CGRect, _ e: EnvironmentValues) {
        let (c, o) = paint(style, r, e); if o <= 0 { return }
        put("<path d='\(p.d)' fill='none' stroke='\(c)' stroke-width='\(num(st.lineWidth))' stroke-linecap='\(st.lineCap)' stroke-linejoin='\(st.lineJoin)'\(o < 1 ? " stroke-opacity='\(num3(o))'" : "")\(st.dash.isEmpty ? "" : " stroke-dasharray='\(st.dash.map { num($0) }.joined(separator: " "))' stroke-dashoffset='\(num(st.dashPhase))'")/>")
    }
    func paint(_ p: Paint, _ r: CGRect, _ e: EnvironmentValues) -> (String, Double) {
        func stops(_ s: [Gradient.Stop]) -> String { s.map { "<stop offset='\(num3($0.location))' stop-color='\($0.color.css)' stop-opacity='\(num3($0.color.a))'/>" }.joined() }
        switch p {
        case .color(let c): return (c.css, c.a)
        case .current(let k): let q = paint(e.fg, r, e); return (q.0, q.1 * k)
        case .tint: return (e.tintColor.css, e.tintColor.a)
        case .linear(let s, let a, let b):
            let i = id("g"); put("<linearGradient id='\(i)' gradientUnits='userSpaceOnUse' x1='\(num(r.minX + a.x * r.width))' y1='\(num(r.minY + a.y * r.height))' x2='\(num(r.minX + b.x * r.width))' y2='\(num(r.minY + b.y * r.height))'>\(stops(s))</linearGradient>"); return ("url(#\(i))", 1)
        case .radial(let s, let c, let rad):
            let i = id("g"); put("<radialGradient id='\(i)' gradientUnits='userSpaceOnUse' cx='\(num(r.minX + c.x * r.width))' cy='\(num(r.minY + c.y * r.height))' r='\(num(rad))'>\(stops(s))</radialGradient>"); return ("url(#\(i))", 1)
        }
    }
    func text(_ t: String, _ f: Font, _ c: Paint, _ e: EnvironmentValues, x: CGFloat, base: CGFloat, kern: CGFloat = 0) {
        let (col, o) = paint(c, .zero, e); _ = Type.face(Type.file(f))
        let esc = t.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;")
        put("<text x='\(num(x))' y='\(num(base))' font-family='\(Type.file(f)),NotoJP,NotoKR' font-size='\(num(f.size))' fill='\(col)'\(o < 1 ? " fill-opacity='\(num3(o))'" : "")\(kern == 0 ? "" : " letter-spacing='\(num(kern))'")\(f.mono ? " style='font-variant-numeric:tabular-nums'" : "") xml:space='preserve'>\(esc)</text>")
    }
}
func num3(_ v: Double) -> String { "\((v * 1000).rounded() / 1000)" }

@MainActor open class Node {
    var priority = 0.0, spacer = false
    var e: EnvironmentValues; init(_ e: EnvironmentValues) { self.e = e }
    func size(_ p: P) -> CGSize { CGSize(width: p.width ?? 10, height: p.height ?? 10) }
    func draw(_ r: CGRect, _ o: Out) {}
    func base(_ s: CGSize, last: Bool = false) -> CGFloat? { nil }
    /// For tags and grid cells.
    var tag: AnyHashable?
}
/// Passes everything on to one child.
@MainActor class Wrap: Node {
    let n: Node; init(_ n: Node, _ e: EnvironmentValues) { self.n = n; super.init(e); priority = n.priority; spacer = n.spacer; tag = n.tag }
    override func size(_ p: P) -> CGSize { n.size(p) }
    override func draw(_ r: CGRect, _ o: Out) { n.draw(r, o) }
    override func base(_ s: CGSize, last: Bool = false) -> CGFloat? { n.base(s, last: last) }
}
@MainActor final class Around: Wrap { // a wrapper made of closures
    var before: ((CGRect, Out) -> Void)?, after: ((CGRect, Out) -> Void)?, map: ((CGRect, Out) -> CGRect)?
    override func draw(_ r: CGRect, _ o: Out) { let q = map?(r, o) ?? r; before?(q, o); n.draw(q, o); after?(q, o) }
}
@MainActor final class Block: Node { // draws one thing, takes what it is offered
    let f: (CGRect, Out) -> Void; var fixed: CGSize?
    init(_ e: EnvironmentValues, _ fixed: CGSize? = nil, _ f: @escaping (CGRect, Out) -> Void) { self.f = f; self.fixed = fixed; super.init(e) }
    override func size(_ p: P) -> CGSize { fixed ?? super.size(p) }
    override func draw(_ r: CGRect, _ o: Out) { f(r, o) }
}
@MainActor final class SpaceNode: Node {
    let least: CGFloat; let axis: Axis?; init(_ l: CGFloat, _ e: EnvironmentValues) { least = l; axis = e.axis; super.init(e); spacer = true; priority = -1e9 }
    override func size(_ p: P) -> CGSize {
        let w = axis == .vertical ? 0 : max(least, p.width ?? least), h = axis == .horizontal ? 0 : max(least, p.height ?? least); return CGSize(width: w, height: h) }
}
@MainActor final class TextNode: Node {
    let t: String, f: Font, kern: CGFloat
    init(_ t: String, _ e: EnvironmentValues) { let u = e.upper ? t.uppercased() : t; self.t = u; f = e.theFont; kern = e.kern; super.init(e) }
    var high: CGFloat { let h = Type.high(f); return h.up + h.down }
    func lay(_ w: CGFloat?) -> (Font, [String], CGFloat) {
        guard let w else { return (f, t.components(separatedBy: "\n"), high) }
        var g = f, l = Type.lines(t, g, kern, w, e.lineLimitN)
        if e.shrink < 1 { while (l.last?.hasSuffix("…") ?? false) && !t.hasSuffix("…"), g.size > f.size * e.shrink { g.size -= 0.5; l = Type.lines(t, g, kern, w, e.lineLimitN) } }
        let h = Type.high(g); return (g, l, h.up + h.down)
    }
    override func size(_ p: P) -> CGSize {
        let (g, l, h) = lay(p.width), w = l.map { Type.width($0, g, kern) }.max() ?? 0
        return CGSize(width: ceil(w * 3) / 3, height: ceil((h * CGFloat(l.count) + e.leading * CGFloat(l.count - 1)) * 3) / 3) }
    override func base(_ s: CGSize, last: Bool = false) -> CGFloat? { let (g, l, h) = lay(s.width), n = last ? l.count - 1 : 0; return Type.high(g).up + CGFloat(n) * (h + e.leading) }
    override func draw(_ r: CGRect, _ o: Out) {
        let (g, l, h) = lay(r.width + 0.4); var y = r.minY + Type.high(g).up
        if (l.last?.hasSuffix("…") ?? false) && !t.hasSuffix("…") { o.tight.append("cut: \(t)") } else if g.size < f.size { o.tight.append("shrunk to \(Int(g.size / f.size * 100))%: \(t)") }
        for x in l { let w = Type.width(x, g, kern), left = e.align == .leading ? r.minX : e.align == .center ? r.midX - w / 2 : r.maxX - w
            o.text(x, g, e.fg, e, x: left, base: y, kern: kern); y += h + e.leading }
        o.texts.append(t)
    }
}
@MainActor final class StackNode: Node {
    let k: [Node], axis: Axis, gap: CGFloat, ha: HorizontalAlignment, va: VerticalAlignment
    init(_ k: [Node], _ axis: Axis, _ gap: CGFloat, _ ha: HorizontalAlignment, _ va: VerticalAlignment, _ e: EnvironmentValues) { self.k = k; self.axis = axis; self.gap = gap; self.ha = ha; self.va = va; super.init(e) }
    func main(_ s: CGSize) -> CGFloat { axis == .horizontal ? s.width : s.height }
    func ask(_ n: Node, _ m: CGFloat?, _ p: P) -> CGSize { n.size(axis == .horizontal ? P(width: m, height: p.height) : P(width: p.width, height: m)) }
    func sizes(_ p: P) -> [CGSize] {
        let all = axis == .horizontal ? p.width : p.height
        guard let all, all.isFinite else { return k.map { ask($0, all, p) } }
        var left = all - gap * CGFloat(max(0, k.count - 1)), out = [CGSize](repeating: .zero, count: k.count)
        let least = k.map { main(ask($0, 0, p)) }
        for pr in Set(k.map(\.priority)).sorted(by: >) {
            let mine = k.indices.filter { k[$0].priority == pr }, later = k.indices.filter { k[$0].priority < pr }
            var room = left - later.map { least[$0] }.reduce(0, +)
            let flex = Dictionary(uniqueKeysWithValues: mine.map { ($0, main(ask(k[$0], 1e5, p)) - least[$0]) })
            var n = mine.count
            for i in mine.sorted(by: { (flex[$0]!, k[$0].spacer ? 1 : 0, $0) < (flex[$1]!, k[$1].spacer ? 1 : 0, $1) }) {
                let s = ask(k[i], max(0, room / CGFloat(n)), p); out[i] = s; room -= main(s); left -= main(s); n -= 1 }
        }
        return out
    }
    func bases(_ s: [CGSize]) -> [CGFloat] { zip(k, s).map { $0.base($1, last: va == .lastTextBaseline) ?? $1.height } }
    var byText: Bool { va == .firstTextBaseline || va == .lastTextBaseline }
    private var asked: P?, gave = CGSize.zero
    /// Places the children by the offer they were measured with, as SwiftUI does.
    func offer(_ s: CGSize) -> P { if let asked, abs(gave.width - s.width) < 0.5, abs(gave.height - s.height) < 0.5 { return asked }; return P(s) }
    override func size(_ p: P) -> CGSize { let s = measure(p); asked = p; gave = s; return s }
    func measure(_ p: P) -> CGSize {
        let s = sizes(p), sum = s.map(main).reduce(0, +) + gap * CGFloat(max(0, k.count - 1))
        if axis == .horizontal {
            if byText { let b = bases(s), up = b.max() ?? 0, down = zip(s, b).map { $0.height - $1 }.max() ?? 0; return CGSize(width: sum, height: up + down) }
            return CGSize(width: sum, height: s.map(\.height).max() ?? 0) }
        return CGSize(width: s.map(\.width).max() ?? 0, height: sum)
    }
    override func base(_ s: CGSize, last: Bool = false) -> CGFloat? {
        let z = sizes(P(s)); var y: CGFloat = 0, found: CGFloat?
        if axis == .horizontal { return byText ? bases(z).max() : zip(k, z).compactMap { n, q in n.base(q, last: last).map { $0 + (s.height - q.height) * va.k } }.max() }
        for (n, q) in zip(k, z) { if let b = n.base(q, last: last) { found = y + b; if !last { return found } }; y += q.height + gap }
        return found
    }
    override func draw(_ r: CGRect, _ o: Out) {
        let s = sizes(offer(r.size)); var at = axis == .horizontal ? r.minX : r.minY
        let b = byText ? bases(s) : [], up = b.max() ?? 0
        for (i, n) in k.enumerated() {
            let z = s[i]
            if axis == .horizontal { n.draw(CGRect(x: at, y: byText ? r.minY + up - b[i] : r.minY + (r.height - z.height) * va.k, width: z.width, height: z.height), o); at += z.width + gap }
            else { n.draw(CGRect(x: r.minX + (r.width - z.width) * ha.k, y: at, width: z.width, height: z.height), o); at += z.height + gap }
        }
    }
}
@MainActor final class Pile: Node { // ZStack
    let k: [Node], a: Alignment
    init(_ k: [Node], _ a: Alignment, _ e: EnvironmentValues) { self.k = k; self.a = a; super.init(e) }
    override func size(_ p: P) -> CGSize { let s = k.map { $0.size(p) }; return CGSize(width: s.map(\.width).max() ?? 0, height: s.map(\.height).max() ?? 0) }
    override func draw(_ r: CGRect, _ o: Out) { for n in k { n.draw(fit(n, r, a), o) } }
    override func base(_ s: CGSize, last: Bool = false) -> CGFloat? { for n in k { let z = n.size(P(s)); if let b = n.base(z, last: last) { return b + (s.height - z.height) * a.vertical.k } }; return nil }
}
@MainActor func fit(_ n: Node, _ r: CGRect, _ a: Alignment) -> CGRect { let z = n.size(P(r.size)); return CGRect(x: r.minX + (r.width - z.width) * a.horizontal.k, y: r.minY + (r.height - z.height) * a.vertical.k, width: z.width, height: z.height) }
@MainActor final class PadNode: Wrap {
    let i: EdgeInsets; init(_ n: Node, _ i: EdgeInsets, _ e: EnvironmentValues) { self.i = i; super.init(n, e); spacer = false }
    override func size(_ p: P) -> CGSize { let s = n.size(P(width: p.width.map { max(0, $0 - i.leading - i.trailing) }, height: p.height.map { max(0, $0 - i.top - i.bottom) })); return CGSize(width: s.width + i.leading + i.trailing, height: s.height + i.top + i.bottom) }
    override func draw(_ r: CGRect, _ o: Out) { n.draw(CGRect(x: r.minX + i.leading, y: r.minY + i.top, width: max(0, r.width - i.leading - i.trailing), height: max(0, r.height - i.top - i.bottom)), o) }
    override func base(_ s: CGSize, last: Bool = false) -> CGFloat? { n.base(CGSize(width: s.width - i.leading - i.trailing, height: s.height - i.top - i.bottom), last: last).map { $0 + i.top } }
}
@MainActor final class FrameNode: Wrap {
    var w: CGFloat?, h: CGFloat?, minW: CGFloat?, maxW: CGFloat?, minH: CGFloat?, maxH: CGFloat?, a: Alignment
    init(_ n: Node, _ e: EnvironmentValues, w: CGFloat? = nil, h: CGFloat? = nil, minW: CGFloat? = nil, maxW: CGFloat? = nil, minH: CGFloat? = nil, maxH: CGFloat? = nil, a: Alignment) { self.w = w; self.h = h; self.minW = minW; self.maxW = maxW; self.minH = minH; self.maxH = maxH; self.a = a; super.init(n, e); spacer = false }
    override func size(_ p: P) -> CGSize {
        func offer(_ p: CGFloat?, _ f: CGFloat?, _ lo: CGFloat?, _ hi: CGFloat?) -> CGFloat? { f ?? p.map { min(hi ?? .infinity, max(lo ?? 0, $0)) } }
        let c = n.size(P(width: offer(p.width, w, minW, maxW), height: offer(p.height, h, minH, maxH)))
        func take(_ p: CGFloat?, _ c: CGFloat, _ f: CGFloat?, _ lo: CGFloat?, _ hi: CGFloat?) -> CGFloat {
            if let f { return f }
            switch (lo, hi) { case (nil, nil): return c; case (let l?, nil): return max(l, min(c, max(p ?? c, l))); case (nil, let m?): return min(m, max(p ?? c, c)); case (let l?, let m?): return min(m, max(l, p ?? c)) }
        }
        return CGSize(width: take(p.width, c.width, w, minW, maxW), height: take(p.height, c.height, h, minH, maxH))
    }
    override func draw(_ r: CGRect, _ o: Out) { n.draw(fit(n, r, a), o) }
    override func base(_ s: CGSize, last: Bool = false) -> CGFloat? { let z = n.size(P(s)); return n.base(z, last: last).map { $0 + (s.height - z.height) * a.vertical.k } }
}
@MainActor final class ScrollNode: Wrap {
    let ax: Axis.Set; let key: String
    init(_ n: Node, _ ax: Axis.Set, _ key: String, _ e: EnvironmentValues) { self.ax = ax; self.key = key; super.init(n, e) }
    func inner(_ p: P) -> P { P(width: ax.contains(.horizontal) ? nil : p.width, height: ax.contains(.vertical) ? nil : p.height) }
    override func size(_ p: P) -> CGSize { let c = n.size(inner(p)); return CGSize(width: ax.contains(.horizontal) ? (p.width ?? c.width) : max(c.width, p.width ?? 0), height: ax.contains(.vertical) ? (p.height ?? c.height) : c.height) }
    override func draw(_ r: CGRect, _ o: Out) {
        let c = n.size(inner(P(r.size))), seen = o.grow(r), i = o.id("c"), up = ax.contains(.vertical) ? min(e.scrolled, max(0, c.height - r.height + (seen.maxY > r.maxY ? 0 : 0))) : 0
        // sideways lists may be drawn a little over their edge, as with .scrollClipDisabled
        o.put("<clipPath id='\(i)'><rect x='\(num(seen.minX))' y='\(num(seen.minY))' width='\(num(seen.width))' height='\(num(seen.height))'/></clipPath><g\(e.clips ? " clip-path='url(#\(i))'" : "")>")
        n.draw(CGRect(x: r.minX + (ax.contains(.horizontal) ? 0 : (r.width - c.width) / 2), y: r.minY - up, width: c.width, height: c.height), o); o.put("</g>")
    }
}
extension Out { /// Reaches the edge of the screen where it touches the safe area.
    func grow(_ r: CGRect) -> CGRect {
        var q = r
        if abs(r.minY - safe.minY) < 1 { q.size.height += r.minY - full.minY; q.origin.y = full.minY }
        if abs(r.maxY - safe.maxY) < 1 { q.size.height += full.maxY - r.maxY }
        if abs(r.minX - safe.minX) < 1 { q.size.width += r.minX - full.minX; q.origin.x = full.minX }
        if abs(r.maxX - safe.maxX) < 1 { q.size.width += full.maxX - r.maxX }
        return q
    }
}
@MainActor final class GridNode: Node {
    let k: [Node], cols: [GridItem], gap: CGFloat, ha: HorizontalAlignment
    init(_ k: [Node], _ c: [GridItem], _ gap: CGFloat, _ ha: HorizontalAlignment, _ e: EnvironmentValues) { self.k = k; cols = c; self.gap = gap; self.ha = ha; super.init(e) }
    func plan(_ w: CGFloat) -> (n: Int, col: CGFloat, space: CGFloat) {
        let s = cols[0].spacing ?? 8
        if case .adaptive(let lo, _) = cols[0].size { let n = max(1, Int((w + s) / (lo + s))); return (n, (w - s * CGFloat(n - 1)) / CGFloat(n), s) }
        return (cols.count, (w - s * CGFloat(cols.count - 1)) / CGFloat(cols.count), s)
    }
    func rows(_ w: CGFloat) -> [(CGFloat, [Node])] { let p = plan(w); return stride(from: 0, to: k.count, by: p.n).map { i in let r = Array(k[i..<min(k.count, i + p.n)]); return (r.map { $0.size(P(width: p.col, height: nil)).height }.max() ?? 0, r) } }
    override func size(_ p: P) -> CGSize { let w = p.width ?? 320, r = rows(w); return CGSize(width: w, height: r.map(\.0).reduce(0, +) + gap * CGFloat(max(0, r.count - 1))) }
    override func draw(_ r: CGRect, _ o: Out) {
        let p = plan(r.width); var y = r.minY
        for (h, row) in rows(r.width) { for (i, n) in row.enumerated() {
            let z = n.size(P(width: p.col, height: nil)), al = cols[min(i, cols.count - 1)].alignment ?? .center
            n.draw(CGRect(x: r.minX + CGFloat(i) * (p.col + p.space) + (p.col - z.width) * al.horizontal.k, y: y + (h - z.height) * al.vertical.k, width: z.width, height: z.height), o) }
            y += h + gap }
    }
}
@MainActor final class Reader: Node { let f: (GeometryProxy) -> Node; init(_ e: EnvironmentValues, _ f: @escaping (GeometryProxy) -> Node) { self.f = f; super.init(e) }
    override func draw(_ r: CGRect, _ o: Out) {
        let i = EdgeInsets(top: max(0, abs(r.minY - o.safe.minY) < 1 ? o.safe.minY - o.full.minY : 0), leading: 0, bottom: abs(r.maxY - o.safe.maxY) < 1 ? o.full.maxY - o.safe.maxY : 0, trailing: 0)
        let n = f(GeometryProxy(size: r.size, safeAreaInsets: i, box: r)); n.draw(fit(n, r, .topLeading), o) } }
