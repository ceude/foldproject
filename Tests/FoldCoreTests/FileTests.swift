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

    /// Every box shows its paper from where it is first seen. What has no inside wears it on both sides, and is printed on both.
    func testPaperShows() {
        for i in Catalog.all {
            let pieces = Drafter.build(i.start), rig = Rig(pieces)
            for yaw in pieces.contains(where: \.both) ? [i.yaw, i.yaw + 90, i.yaw + 180, i.yaw + 270] : [i.yaw] {
                func red(_ art: Art) -> (Double, [UInt8]) {
                    var p = Photo([Prop(rig, art, i.start.stock, fold: i.show, print: Print(rig, art))], w: 120, h: 120); p.fine = false; p.camera = Camera(yaw: yaw, pitch: 28)
                    let r = p.take(); var on = 0.0, all = 0.0
                    for k in stride(from: 0, to: r.px.count, by: 4) where r.px[k + 3] > 250 { all += 1; if Double(r.px[k]) > Double(r.px[k + 1]) * 1.7 { on += 1 } }
                    return (on / all, r.px)
                }
                let plain = red(Art(.rose)), dots = red(Art(.rose, .dots, .navy))
                XCTAssertGreaterThan(plain.0, pieces.allSatisfy(\.both) ? 0.75 : 0.2, "\(i.id) from \(yaw)")
                XCTAssertNotEqual(plain.1, dots.1, "\(i.id): no pattern from \(yaw)")
            }
            let art = Art(.sky, .dots, .white), once = Printer.plan(pieces, PageOptions(outside: true)).pages.count, dressed = Printer.plan(pieces, PageOptions(outside: true, art: art)).pages.count
            XCTAssertEqual(dressed, pieces.allSatisfy(\.both) ? once * 2 : once, "\(i.id)")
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

    /// Nobody prints an empty page, and nobody misses one: the middle of a large wall has no line, but the wall would have a hole without it.
    func testNoPageTooManyOrMissing() {
        for glue in [false, true] {
            var wall = Piece("wall"); let r = wall.root([V2(0, 0), V2(900, 0), V2(900, 900), V2(0, 900)])
            if glue { wall.add(r, side: 0, [V2(0, 0), V2(900, 0), V2(890, 12), V2(10, 12)], fold: 90, 0, 1, .glue) }
            let p = Printer.plan([wall], PageOptions()), g = p.grid[0]
            XCTAssertGreaterThan(g.cols * g.rows, 15); XCTAssertEqual(p.pages.count, g.cols * g.rows, "a hole in the wall")
            // two strips at a right angle leave the pages between them empty
            var angle = Piece("angle"); let a = angle.root([V2(0, 0), V2(100, 0), V2(100, 100), V2(0, 100)])
            angle.add(a, side: 1, [V2(0, 0), V2(100, 0), V2(100, 800), V2(0, 800)], fold: 90, 0, 1); angle.add(a, side: 2, [V2(0, 0), V2(100, 0), V2(100, 800), V2(0, 800)], fold: 90, 0, 1)
            if glue { angle.add(a, side: 0, [V2(0, 0), V2(100, 0), V2(90, 12), V2(10, 12)], fold: 90, 0, 1, .glue) }
            let q = Printer.plan([angle], PageOptions()), n = q.grid[0]
            XCTAssertLessThan(q.pages.count, n.cols + n.rows + 2, "an empty page")
        }
    }

    func testMeasuresInFiles() {
        let p = Drafter.build(BoxSpec(.tray, 100, 60, 20)), b = p[0].bounds
        XCTAssertEqual(b.w, 100.9 + 2 * 20.15, accuracy: 0.01)
        XCTAssertTrue(Files.svg(p).contains("width=\"141.2mm\""), String(Files.svg(p).prefix(300)))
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
                var p = Photo([Prop(rig, Art(.sun), i.start.stock, fold: t, print: nil)], w: 90, h: 90); p.fine = false; p.camera.yaw = yaw
                let r = p.take()
                XCTAssertEqual(r.px.count, 90 * 90 * 4)
                var seen = 0
                for k in stride(from: 0, to: r.px.count, by: 4) {
                    XCTAssertTrue(r.px[k] <= r.px[k + 3] && r.px[k + 1] <= r.px[k + 3] && r.px[k + 2] <= r.px[k + 3]) // multiplied by alpha
                    if r.px[k + 3] > 250 { seen += 1 }
                }
                XCTAssertGreaterThan(seen, 60, "\(i.id) \(t) \(yaw)")
            } }
        }
    }
    /// While a page opens, the picture can be given hardly any room, or less than none.
    func testPhotographsWithoutRoom() {
        let i = Catalog.info(.gift), prop = Prop(Rig(Drafter.build(i.start)), Art(.sun), i.start.stock, fold: 1, print: nil)
        for (w, h) in [(8, 8), (60, 12), (12, 60), (60, 60)] {
            for room in [Box2(V2(4, 99), V2(56, -38)), Box2(V2(70, 0), V2(-10, 60)), Box2(V2(30, 30), V2(30, 30)), Box2(V2(0, 0), V2(60, 60))] {
                for ground in [Ground.mat(cell: 10), .clear, .sheet(RGB(0x1B5A50))] { for zoom in [0.7, 5] {
                    var p = Photo([prop], w: w, h: h, room: room); p.fine = false; p.ground = ground; p.camera.zoom = zoom
                    XCTAssertEqual(p.take().px.count, w * h * 4)
                } }
            }
        }
    }
    /// The smallest and the largest boxes, half folded and closed.
    func testPhotographsOfEverySize() {
        for i in Catalog.all { for s in specs(i.id) {
            let rig = Rig(Drafter.build(s))
            for t in [0.45, 1] {
                var p = Photo([Prop(rig, Art(.sun), s.stock, fold: t, print: nil)], w: 40, h: 40); p.fine = false; p.ground = .mat(cell: 25.4)
                XCTAssertEqual(p.take().px.count, 6400)
            }
        } }
    }
    /// A disc glued into a lid stays in the lid while that is turned over.
    func testGluedPiecesStayTogether() {
        let rig = Rig(Drafter.build(Catalog.info(.round).start)), end = rig.moves(at: 1), want = (end[3][0].o - end[2][0].o).length
        for t in [0.76, 0.85, 0.93, 1] { let m = rig.moves(at: t); XCTAssertEqual((m[3][0].o - m[2][0].o).length, want, accuracy: 0.01) }
    }
}
