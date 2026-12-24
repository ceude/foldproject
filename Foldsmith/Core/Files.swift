import Foundation

/// Writes templates for printers, cutting machines and lasers.
public enum Files {
    static func f(_ v: Double, _ n: Int = 3) -> String {
        // String(format:) would use the decimal comma of some languages with a locale; this never does
        let k = pow(10.0, Double(n)), r = (v * k).rounded() / k
        if r == 0 { return "0" }
        if r == r.rounded(), abs(r) < 1e15 { return String(Int(r)) }
        var s = String(r)
        if s.contains("e") { s = "0" }
        return s
    }

    // MARK: PDF

    public static func pdf(_ plan: Plan, title: String = "Foldsmith") -> Data {
        var objects: [String] = [], kids: [Int] = []
        let mm = 72 / 25.4
        objects.append("<< /Type /Catalog /Pages 2 0 R /ViewerPreferences << /PrintScaling /None >> >>")
        objects.append("")
        objects.append("<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica /Encoding /WinAnsiEncoding >>")
        // see-through ink for glue areas and for checks
        objects.append("<< /ExtGState << /G1 << /ca 1 >> /G2 << /ca 0.45 >> /G3 << /ca 0.1 >> >> /Font << /F1 3 0 R >> >>")
        for p in plan.pages {
            let c = content(p)
            objects.append("<< /Length \(c.utf8.count) >>\nstream\n\(c)\nendstream")
            let w = f(p.size.x * mm), h = f(p.size.y * mm)
            objects.append("<< /Type /Page /Parent 2 0 R /MediaBox [0 0 \(w) \(h)] /Resources 4 0 R /Contents \(objects.count) 0 R >>")
            kids.append(objects.count)
        }
        objects[1] = "<< /Type /Pages /Count \(kids.count) /Kids [\(kids.map { "\($0) 0 R" }.joined(separator: " "))] >>"
        let safe = title.unicodeScalars.filter { $0.isASCII && $0 != "(" && $0 != ")" && $0 != "\\" }.map(String.init).joined()
        objects.append("<< /Title (\(safe)) /Creator (Foldsmith) >>")
        var out = Data("%PDF-1.4\n".utf8), at: [Int] = []
        for (i, o) in objects.enumerated() { at.append(out.count); out.append(Data("\(i + 1) 0 obj\n\(o)\nendobj\n".utf8)) }
        let start = out.count
        var x = "xref\n0 \(objects.count + 1)\n0000000000 65535 f \n"
        for a in at { let s = String(a); x += String(repeating: "0", count: 10 - s.count) + s + " 00000 n \n" }
        x += "trailer\n<< /Size \(objects.count + 1) /Root 1 0 R /Info \(objects.count) 0 R >>\nstartxref\n\(start)\n%%EOF\n"
        out.append(Data(x.utf8))
        return out
    }

    static func content(_ p: Page) -> String {
        let mm = 72 / 25.4
        var s = "1 J 1 j\n"
        func pt(_ v: V2) -> String { "\(f(v.x * mm)) \(f((p.size.y - v.y) * mm))" }
        func path(_ q: [V2], close: Bool = false) -> String { guard let a = q.first else { return "" }; return pt(a) + " m " + q.dropFirst().map { pt($0) + " l " }.joined() + (close ? "h " : "") }
        let clip = "\(f(p.frame.min.x * mm)) \(f((p.size.y - p.frame.max.y) * mm)) \(f(p.frame.w * mm)) \(f(p.frame.h * mm)) re W n "
        for m in p.marks {
            switch m {
            case .paint(let shapes, let c, let o, let inside):
                let edge: String = inside.map { path($0, close: true) }.joined(), fill: String = shapes.map { path($0, close: true) }.joined()
                let state = o < 1 ? "G2" : "G1", ink = "\(f(c.r)) \(f(c.g)) \(f(c.b))"
                s += "q \(clip)\(edge)W n /\(state) gs \(ink) rg \(fill)f Q\n"
            case .glue(let q): s += "q \(clip)/G3 gs 0 0 0 rg " + path(q, close: true) + "f Q\n"
            case .fold(let q): s += "q 0.45 w 0.35 G [4 3] 0 d " + path(q) + "S Q\n"
            case .cut(let q): let c = q.count > 2 && q.first == q.last; s += "0.7 w 0 G [] 0 d " + path(c ? Array(q.dropLast()) : q, close: c) + "S\n"
            case .guide(let q): s += "q 0.3 w 0.6 G " + path(q) + "S Q\n"
            case .cross(let c): s += "q 0.3 w 0.4 G " + path([c - V2(3, 0), c + V2(3, 0)]) + path([c - V2(0, 3), c + V2(0, 3)]) + "S Q\n"
            case .text(let t, let v, let size): s += "BT /F1 \(f(size * mm)) Tf 0.35 g \(pt(v)) Td (\(t)) Tj ET\n"
            }
        }
        return s
    }

    // MARK: Cutting files

    /// All pieces next to each other, y going down.
    public static func together(_ pieces: [Piece], outside: Bool, gap: Double = 8) -> (cuts: [[V2]], folds: [[V2]], size: V2) {
        let laid = pieces.map { Laid($0, PageOptions(outside: outside), turned: false, scale: 1) }
        let at = Rig.arrange(laid.map { Box2(V2(0, 0), $0.size) }, gap: gap)
        var lo = V2(.infinity, .infinity), hi = V2(-.infinity, -.infinity)
        let corner = zip(laid, at).map { l, c in V2(c.x - l.size.x / 2, -c.y - l.size.y / 2) }
        for (l, c) in zip(laid, corner) { lo = V2(min(lo.x, c.x), min(lo.y, c.y)); hi = V2(max(hi.x, c.x + l.size.x), max(hi.y, c.y + l.size.y)) }
        var cuts: [[V2]] = [], folds: [[V2]] = []
        for (l, c) in zip(laid, corner) {
            let o = c - lo
            cuts += l.lines.cuts.map { $0.map { $0 + o } }
            folds += l.lines.folds.map { $0.map { $0 + o } }
        }
        return (cuts, folds, hi - lo)
    }

    /// Turns a crease into short cuts, for machines without a scoring tool. Starts and ends on card.
    static func dashes(_ p: [V2], cut: Double = 3, gap: Double = 3) -> [[V2]] {
        var far = [0.0]
        for (a, b) in zip(p, p.dropFirst()) { far.append(far[far.count - 1] + (b - a).length) }
        let len = far[far.count - 1], n = Int(((len - gap) / (cut + gap)).rounded(.down))
        guard n > 0 else { return [] }
        func at(_ d: Double) -> V2 {
            let i = max(1, far.firstIndex { $0 >= d } ?? far.count - 1), k = (d - far[i - 1]) / max(far[i] - far[i - 1], 1e-9)
            return p[i - 1] + (p[i] - p[i - 1]) * k
        }
        let start = (len - Double(n) * (cut + gap) + gap) / 2
        return (0..<n).map { let x = start + Double($0) * (cut + gap)
            return [at(x)] + zip(p, far).filter { $0.1 > x + 0.01 && $0.1 < x + cut - 0.01 }.map(\.0) + [at(x + cut)] }
    }

    /// Cuts and scores in two groups, in millimetres.
    public static func svg(_ pieces: [Piece], outside: Bool = false, perforate: Bool = false) -> String {
        let t = together(pieces, outside: outside), w = f(t.size.x), h = f(t.size.y)
        func d(_ p: [V2]) -> String {
            let closed = p.count > 2 && p.first == p.last, q = closed ? Array(p.dropLast()) : p
            return "M" + q.map { "\(f($0.x)) \(f($0.y))" }.joined(separator: "L") + (closed ? "Z" : "")
        }
        var s = "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"\(w)mm\" height=\"\(h)mm\" viewBox=\"0 0 \(w) \(h)\">\n"
        s += "<g id=\"cut\" fill=\"none\" stroke=\"#E6007E\" stroke-width=\"0.25\">\n" + t.cuts.map { "<path d=\"\(d($0))\"/>\n" }.joined()
        if perforate { s += t.folds.flatMap { dashes($0) }.map { "<path d=\"\(d($0))\"/>\n" }.joined() + "</g>\n" }
        else { s += "</g>\n<g id=\"score\" fill=\"none\" stroke=\"#009FE3\" stroke-width=\"0.25\">\n" + t.folds.map { "<path d=\"\(d($0))\"/>\n" }.joined() + "</g>\n" }
        return s + "</svg>\n"
    }

    /// The plain DXF that every program reads, in millimetres, with the layers CUT and SCORE.
    public static func dxf(_ pieces: [Piece], outside: Bool = false, perforate: Bool = false) -> String {
        let t = together(pieces, outside: outside)
        var s = "0\nSECTION\n2\nHEADER\n9\n$ACADVER\n1\nAC1009\n9\n$INSUNITS\n70\n4\n9\n$MEASUREMENT\n70\n1\n0\nENDSEC\n"
        s += "0\nSECTION\n2\nTABLES\n0\nTABLE\n2\nLAYER\n70\n2\n0\nLAYER\n2\nCUT\n70\n0\n62\n1\n6\nCONTINUOUS\n0\nLAYER\n2\nSCORE\n70\n0\n62\n5\n6\nCONTINUOUS\n0\nENDTAB\n0\nENDSEC\n0\nSECTION\n2\nENTITIES\n"
        func poly(_ p: [V2], _ layer: String) {
            let closed = p.count > 2 && p.first == p.last, q = closed ? Array(p.dropLast()) : p
            s += "0\nPOLYLINE\n8\n\(layer)\n66\n1\n10\n0\n20\n0\n70\n\(closed ? 1 : 0)\n"
            for v in q { s += "0\nVERTEX\n8\n\(layer)\n10\n\(f(v.x))\n20\n\(f(t.size.y - v.y))\n" }
            s += "0\nSEQEND\n8\n\(layer)\n"
        }
        for c in t.cuts { poly(c, "CUT") }
        for l in t.folds { if perforate { dashes(l).forEach { poly($0, "CUT") } } else { poly(l, "SCORE") } }
        return s + "0\nENDSEC\n0\nEOF\n"
    }

    /// The mats that take the whole template at once.
    public static func mats(_ pieces: [Piece]) -> [Mat] {
        Mat.allCases.filter { m in pieces.allSatisfy { let b = $0.bounds; return (b.w <= m.area.x && b.h <= m.area.y) || (b.h <= m.area.x && b.w <= m.area.y) } }
    }
}
