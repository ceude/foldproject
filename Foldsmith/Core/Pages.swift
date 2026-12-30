import Foundation

public enum Sheet: String, CaseIterable, Codable, Sendable {
    case a4, a3, letter, legal, tabloid, a2, a1
    /// Width and height in millimetres, upright.
    public var size: V2 {
        switch self {
        case .a4: V2(210, 297); case .a3: V2(297, 420); case .a2: V2(420, 594); case .a1: V2(594, 841)
        case .letter: V2(215.9, 279.4); case .legal: V2(215.9, 355.6); case .tabloid: V2(279.4, 431.8)
        }
    }
    public var name: String { switch self { case .a4: "A4"; case .a3: "A3"; case .a2: "A2"; case .a1: "A1"; case .letter: "Letter"; case .legal: "Legal"; case .tabloid: "Tabloid" } }
}

/// The mats of the common cutting machines: the area the blade can reach.
public enum Mat: String, CaseIterable, Sendable {
    case half, square, long
    public var area: V2 { switch self { case .half: V2(292, 152); case .square: V2(292, 292); case .long: V2(292, 596) } }
}

public struct PageOptions: Hashable, Sendable {
    public var sheet: Sheet = .a4
    /// The outside of the box faces up. Otherwise the lines end up inside, where nobody sees them.
    public var outside = false
    /// Prints the pattern as well. Only makes sense on the outside.
    public var art: Art? = nil
    public init(sheet: Sheet = .a4, outside: Bool = false, art: Art? = nil) { self.sheet = sheet; self.outside = outside; self.art = art }
}

/// What a page is made of, in millimetres from the top left corner.
public enum Mark: Sendable {
    case cut([V2]), fold([V2]), glue([V2]), guide([V2]), cross(V2)
    case paint([[V2]], RGB, Double, inside: [[V2]])
    case text(String, V2, Double)
}

public struct Page: Sendable {
    public var size: V2
    public var name: String
    public var marks: [Mark] = []
    /// The part of the page that belongs to the template; nothing is drawn beyond it.
    public var frame: Box2
}

extension Page {
    /// What lies behind this page when the sheet is turned over like the page of a book.
    var back: Page {
        func to(_ v: V2) -> V2 { V2(size.x - v.x, v.y) }
        var p = self
        p.marks = marks.map { m in
            switch m {
            case .cut(let l): .cut(l.map(to))
            case .fold(let l): .fold(l.map(to))
            case .glue(let l): .glue(l.map(to))
            case .guide(let l): .guide(l.map(to))
            case .cross(let v): .cross(to(v))
            case .paint(let s, let c, let o, let shape): .paint(s.map { $0.map(to) }, c, o, inside: shape.map { $0.map(to) })
            case .text: m
            }
        }
        return p
    }
}

public struct Plan: Sendable {
    public var pages: [Page] = []
    /// How the pages of one large piece go together: across and down.
    public var grid: [(piece: Int, cols: Int, rows: Int)] = []
    public var taped: Bool { grid.contains { $0.cols * $0.rows > 1 } }
}

/// One piece turned the way it is printed, with its corner at zero and y going down.
struct Laid {
    var lines: Lines, size: V2, art: (paper: RGB?, ink: RGB, solid: [[V2]], soft: [[V2]])?, note: (text: String, at: V2, size: Double)?
    init(_ piece: Piece, _ o: PageOptions, turned: Bool, scale: Double) {
        let b = piece.bounds, l = piece.lines()
        func to(_ v: V2) -> V2 {
            let x = o.outside ? b.max.x - v.x : v.x - b.min.x, y = b.max.y - v.y
            return turned ? V2(y, b.w - x) : V2(x, y)
        }
        lines = Lines(cuts: l.cuts.map { $0.map(to) }, folds: l.folds.map { $0.map(to) }, glue: l.glue.map { $0.map(to) }, outline: l.outline.map { $0.map(to) })
        size = turned ? V2(b.h, b.w) : V2(b.w, b.h)
        if let n = piece.note, let end = Box2(piece.panels.filter { $0.part == .glue && $0.layer > 0 }.flatMap(\.poly)) { note = (n.text, to(n.at), clamp(min(end.w, end.h) * 0.36, 2, 3.2)) }
        if o.outside, let a = o.art {
            let s = a.shapes(over: b, scale: scale)
            // whoever wants kraft or white has that paper in the printer
            art = (a.paper == .kraft || a.paper == .white ? nil : a.paper.rgb, a.ink.rgb, s.solid.map { $0.map(to) }, s.soft.map { $0.map(to) })
        }
    }
}

public enum Printer {
    static let edge = 8.0, lap = 10.0, foot = 9.0

    /// Puts the pieces on pages at full size. What is larger than a page runs over several, to be taped together.
    public static func plan(_ pieces: [Piece], _ o: PageOptions) -> Plan {
        var plan = Plan()
        let up = o.sheet.size, scale = Photo.motifScale(Rig(pieces))
        var open: [(page: Int, x: Double, y: Double, row: Double)] = []
        for (n, piece) in pieces.enumerated() {
            // whichever way up needs the fewest pages
            var best: (page: V2, turned: Bool, cols: Int, rows: Int, waste: Double)?
            for wide in [false, true] { for turned in [false, true] {
                let page = wide ? V2(up.y, up.x) : up, area = V2(page.x - 2 * edge, page.y - 2 * edge - foot)
                let b = piece.bounds, s = turned ? V2(b.h, b.w) : V2(b.w, b.h)
                func count(_ l: Double, _ a: Double) -> Int { l <= a ? 1 : Int(((l - lap) / (a - lap)).rounded(.up)) }
                let c = count(s.x, area.x), r = count(s.y, area.y), waste = Double(c * r) * 1000 + (turned ? 1 : 0) + (wide ? 2 : 0)
                if waste < (best?.waste ?? .infinity) { best = (page, turned, c, r, waste) }
            } }
            guard let f = best else { continue }
            let laid = Laid(piece, o, turned: f.turned, scale: scale), area = V2(f.page.x - 2 * edge, f.page.y - 2 * edge - foot)
            if f.cols * f.rows == 1 {
                // small pieces share a page
                var spot: (Int, V2)?
                for i in open.indices {
                    let p = plan.pages[open[i].page]
                    guard p.size == f.page else { continue }
                    if open[i].x + laid.size.x <= area.x, open[i].y + laid.size.y <= area.y {
                        spot = (open[i].page, V2(open[i].x, open[i].y)); open[i].x += laid.size.x + 6; open[i].row = max(open[i].row, laid.size.y); break
                    } else if laid.size.x <= area.x, open[i].y + open[i].row + 6 + laid.size.y <= area.y {
                        let y = open[i].y + open[i].row + 6
                        spot = (open[i].page, V2(0, y)); open[i] = (open[i].page, laid.size.x + 6, y, laid.size.y); break
                    }
                }
                if spot == nil {
                    plan.pages.append(blank(f.page, "\(plan.pages.count + 1)"))
                    spot = (plan.pages.count - 1, V2(0, 0))
                    open.append((plan.pages.count - 1, laid.size.x + 6, 0, laid.size.y))
                }
                plan.pages[spot!.0].marks += marks(laid, at: spot!.1 + V2(edge, edge), clip: nil)
                plan.grid.append((n, 1, 1))
                continue
            }
            plan.grid.append((n, f.cols, f.rows))
            let used = V2(Double(f.cols) * (area.x - lap) + lap, Double(f.rows) * (area.y - lap) + lap), start = (used - laid.size) * 0.5
            for r in 0..<f.rows { for c in 0..<f.cols {
                let name = String(UnicodeScalar(65 + UInt8(r % 26))) + "\(c + 1)"
                var page = blank(f.page, pieces.count > 1 ? "\(n + 1)\(name)" : name)
                let from = V2(Double(c) * (area.x - lap), Double(r) * (area.y - lap)), frame = Box2(V2(edge, edge), V2(edge + area.x, edge + area.y))
                let m = marks(laid, at: V2(edge, edge) + start - from, clip: frame)
                // a page without a line is either beside the piece, and not needed, or in the middle of a large wall, and the wall would have a hole without it
                let lined = m.contains { switch $0 { case .cut, .fold: true; default: false } }
                let middle = frame.center - (V2(edge, edge) + start - from)
                guard lined || laid.lines.outline.reduce(false, { $0 != Poly.contains($1, middle) }) else { continue }
                page.marks += m
                // where the next page goes on top
                if c > 0 { page.marks.append(.guide([V2(edge + lap, edge), V2(edge + lap, edge + area.y)])) }
                if r > 0 { page.marks.append(.guide([V2(edge, edge + lap), V2(edge + area.x, edge + lap)])) }
                if c < f.cols - 1 { page.marks.append(.guide([V2(edge + area.x, edge), V2(edge + area.x, edge + area.y)])) }
                if r < f.rows - 1 { page.marks.append(.guide([V2(edge, edge + area.y), V2(edge + area.x, edge + area.y)])) }
                for x in [c > 0 ? lap / 2 : -1, c < f.cols - 1 ? area.x - lap / 2 : -1] where x > 0 { for y in [0.2, 0.8] { page.marks.append(.cross(V2(edge + x, edge + area.y * y))) } }
                for y in [r > 0 ? lap / 2 : -1, r < f.rows - 1 ? area.y - lap / 2 : -1] where y > 0 { for x in [0.2, 0.8] { page.marks.append(.cross(V2(edge + area.x * x, edge + y))) } }
                plan.pages.append(page)
            } }
        }
        // what is seen from both sides is printed on both: behind every page the same one, the other way round
        if o.art != nil, pieces.allSatisfy(\.both) { plan.pages = plan.pages.flatMap { [$0, $0.back] } }
        for i in plan.pages.indices { finish(&plan.pages[i], i + 1, plan.pages.count) }
        return plan
    }

    private static func blank(_ size: V2, _ name: String) -> Page {
        Page(size: size, name: name, frame: Box2(V2(edge, edge), V2(size.x - edge, size.y - edge - foot)))
    }

    /// The ruler to check the size, and the name of the page.
    private static func finish(_ p: inout Page, _ n: Int, _ all: Int) {
        let y = p.size.y - edge
        p.marks.append(.guide([V2(edge, y - 3), V2(edge, y), V2(edge + 50, y), V2(edge + 50, y - 3)]))
        for i in 1..<5 { p.marks.append(.guide([V2(edge + Double(i) * 10, y - 1.6), V2(edge + Double(i) * 10, y)])) }
        p.marks.append(.text("50 mm", V2(edge + 52, y - 0.4), 3))
        p.marks.append(.guide([V2(edge + 72, y - 3), V2(edge + 72, y), V2(edge + 122.8, y), V2(edge + 122.8, y - 3)]))
        p.marks.append(.text("2 in", V2(edge + 125, y - 0.4), 3))
        p.marks.append(.text("Foldsmith  \(p.name)  \(n)/\(all)", V2(p.size.x - edge - 34, y - 0.4), 3))
    }

    static func marks(_ l: Laid, at o: V2, clip: Box2?) -> [Mark] {
        var out: [Mark] = []
        func cut(_ p: [V2]) -> [[V2]] { clip.map { Printer.clip(p, $0) } ?? [p] }
        if let a = l.art {
            let shape = l.lines.outline.map { $0.map { $0 + o } }
            func near(_ s: [[V2]]) -> [[V2]] { s.map { $0.map { $0 + o } }.filter { q in guard let c = clip, let b = Box2(q) else { return true }; return b.max.x > c.min.x && b.min.x < c.max.x && b.max.y > c.min.y && b.min.y < c.max.y } }
            if let c = a.paper { out.append(.paint(near(l.lines.outline), c, 1, inside: shape)) }
            if !a.solid.isEmpty { out.append(.paint(near(a.solid), a.ink, 1, inside: shape)) }
            for s in near(a.soft) { out.append(.paint([s], a.ink, 0.45, inside: shape)) }
        }
        for g in l.lines.glue { out.append(.glue(g.map { $0 + o })) }
        for f in l.lines.folds { for s in cut(f.map { $0 + o }) { out.append(.fold(s)) } }
        for c in l.lines.cuts { for s in cut(c.map { $0 + o }) { out.append(.cut(s)) } }
        if let n = l.note, clip.map({ $0.min.x < n.at.x + o.x && n.at.x + o.x < $0.max.x && $0.min.y < n.at.y + o.y && n.at.y + o.y < $0.max.y }) ?? true {
            // Helvetica: a digit is 0.56 of the size wide, a space 0.28
            let wide = n.text.reduce(0.0) { $0 + ($1 == " " ? 0.28 : 0.57) } * n.size
            out.append(.text(n.text, n.at + o + V2(-wide / 2, n.size * 0.36), n.size))
        }
        return out
    }

    /// The parts of a line inside a frame.
    static func clip(_ p: [V2], _ b: Box2) -> [[V2]] {
        var out: [[V2]] = [], now: [V2] = []
        for i in 0..<max(0, p.count - 1) {
            let a = p[i], d = p[i + 1] - a
            var t0 = 0.0, t1 = 1.0, ok = true
            for (q, r) in [(-d.x, a.x - b.min.x), (d.x, b.max.x - a.x), (-d.y, a.y - b.min.y), (d.y, b.max.y - a.y)] {
                if abs(q) < 1e-12 { if r < 0 { ok = false } }
                else if q < 0 { t0 = max(t0, r / q) } else { t1 = min(t1, r / q) }
            }
            if !ok || t0 >= t1 { if now.count > 1 { out.append(now) }; now = []; continue }
            if now.isEmpty || t0 > 0 { if now.count > 1 { out.append(now) }; now = [a + d * t0] }
            now.append(a + d * t1)
            if t1 < 1 { out.append(now); now = [] }
        }
        if now.count > 1 { out.append(now) }
        return out
    }
}
