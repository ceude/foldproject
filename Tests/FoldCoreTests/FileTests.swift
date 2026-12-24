import XCTest
@testable import FoldCore

final class FileTests: XCTestCase {
    /// Printed colour covers the template exactly, and nothing beside it.
    func testColourCoversTheTemplate() {
        for id in StyleID.allCases {
            let p = Drafter.build(Catalog.info(id).start), art = Art(.sky, .dots, .white)
            for page in Printer.plan(p, PageOptions(sheet: .a1, outside: true, art: art)).pages {
                var cut: [V2] = [], paint: [V2] = []
                for m in page.marks {
                    if case .cut(let c) = m { cut += c }
                    if case .paint(let s, let c, _, _) = m, c == Paper.sky.rgb { paint += s.flatMap { $0 } }
                }
                let a = Box2(cut)!, b = Box2(paint)!
                XCTAssertEqual(a.min.x, b.min.x, accuracy: 0.1, "\(id)"); XCTAssertEqual(a.min.y, b.min.y, accuracy: 0.1, "\(id)")
                XCTAssertEqual(a.max.x, b.max.x, accuracy: 0.1, "\(id)"); XCTAssertEqual(a.max.y, b.max.y, accuracy: 0.1, "\(id)")
            }
        }
    }

    /// The pages together hold every cut, once and at full size.
    func testPagesHoldEverything() {
        for id in StyleID.allCases { for s in specs(id, 6) { for sheet in [Sheet.a4, .letter, .a3] {
            let pieces = Drafter.build(s), plan = Printer.plan(pieces, PageOptions(sheet: sheet))
            func length(_ p: [V2]) -> Double { zip(p, p.dropFirst()).reduce(0) { $0 + ($1.1 - $1.0).length } }
            let all = pieces.reduce(0.0) { $0 + $1.lines().cuts.reduce(0) { $0 + length($1) } }
            var on = 0.0
            for p in plan.pages { for m in p.marks { if case .cut(let c) = m {
                on += length(c)
                for v in c { XCTAssertTrue(v.x > p.frame.min.x - 0.01 && v.x < p.frame.max.x + 0.01 && v.y > p.frame.min.y - 0.01 && v.y < p.frame.max.y + 0.01, "\(id) \(sheet) outside the page") }
            } } }
            if plan.taped { XCTAssertGreaterThan(on, all - 0.5, "\(id) \(s)") } else { XCTAssertEqual(on, all, accuracy: 0.5, "\(id) \(s)") }
            XCTAssertLessThan(plan.pages.count, 80, "\(id) \(s)")
        } } }
    }

    func testMeasuresInFiles() {
        let p = Drafter.build(BoxSpec(.tray, 100, 60, 20)), b = p[0].bounds
        XCTAssertEqual(b.w, 100.3 + 2 * 20.15, accuracy: 0.01)
        XCTAssertTrue(Files.svg(p).contains("width=\"140.6mm\""), String(Files.svg(p).prefix(300)))
        XCTAssertTrue(Files.dxf(p).contains("$INSUNITS\n70\n4"))
        XCTAssertFalse(Files.svg(p, perforate: true).contains("score"))
        XCTAssertEqual(Files.f(-0.00001), "0"); XCTAssertEqual(Files.f(12.5), "12.5"); XCTAssertEqual(Files.f(1234567), "1234567")
    }

    /// A template with the pattern on the outside is the mirror image of the one with the lines inside.
    func testMirror() {
        let p = Drafter.build(BoxSpec(.tuck, 70, 45, 110)), a = Files.together(p, outside: false), b = Files.together(p, outside: true)
        XCTAssertEqual(a.size.x, b.size.x, accuracy: 0.001)
        let xs = a.cuts[0].map { a.size.x - $0.x }.sorted(), ys = b.cuts[0].map(\.x).sorted()
        XCTAssertEqual(xs.count, ys.count)
        for (x, y) in zip(xs, ys) { XCTAssertEqual(x, y, accuracy: 0.01) }
    }

    func testPDFIsWellFormed() {
        let d = Files.pdf(Printer.plan(Drafter.build(BoxSpec(.gift, 120, 90, 45, lid: 28)), PageOptions()))
        let s = String(decoding: d, as: UTF8.self)
        XCTAssertTrue(s.hasPrefix("%PDF-1.4")); XCTAssertTrue(s.hasSuffix("%%EOF\n")); XCTAssertTrue(s.contains("/PrintScaling /None"))
        let start = Int(s.components(separatedBy: "startxref\n")[1].components(separatedBy: "\n")[0])!
        XCTAssertEqual(String(decoding: d[start..<(start + 4)], as: UTF8.self), "xref")
    }

    func testClip() {
        let b = Box2(V2(0, 0), V2(10, 10))
        XCTAssertEqual(Printer.clip([V2(-5, 5), V2(15, 5)], b), [[V2(0, 5), V2(10, 5)]])
        XCTAssertEqual(Printer.clip([V2(5, 5), V2(15, 5), V2(15, 8), V2(5, 8)], b).count, 2)
        XCTAssertEqual(Printer.clip([V2(-5, -5), V2(-1, 5)], b).count, 0)
    }

    /// Drawing never loses or invents numbers, at any moment and from any side.
    /// Every box can be photographed at every moment, from every side, and is in the middle of its picture.
    func testPhotographs() {
        for i in Catalog.all {
            let rig = Rig(Drafter.build(i.start))
            for t in [0, 0.35, 0.8, 1] { for yaw in [0.0, 215] {
                var p = Photo([Prop(rig, Art(.sun), i.start.stock, fold: t, print: nil)], w: 60, h: 60); p.fine = false; p.camera.yaw = yaw
                let r = p.take()
                XCTAssertEqual(r.px.count, 60 * 60 * 4)
                var seen = 0
                for k in stride(from: 0, to: r.px.count, by: 4) {
                    XCTAssertTrue(r.px[k] <= r.px[k + 3] && r.px[k + 1] <= r.px[k + 3] && r.px[k + 2] <= r.px[k + 3]) // multiplied by alpha
                    if r.px[k + 3] > 250 { seen += 1 }
                }
                XCTAssertGreaterThan(seen, 150, "\(i.id) \(t) \(yaw)")
            } }
        }
    }
    /// A disc glued into a lid stays in the lid while that is turned over.
    func testGluedPiecesStayTogether() {
        let rig = Rig(Drafter.build(Catalog.info(.round).start)), end = rig.moves(at: 1), want = (end[3][0].o - end[2][0].o).length
        for t in [0.76, 0.85, 0.93, 1] { let m = rig.moves(at: t); XCTAssertEqual((m[3][0].o - m[2][0].o).length, want, accuracy: 0.01) }
    }
}
