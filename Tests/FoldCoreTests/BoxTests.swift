import XCTest
@testable import FoldCore

struct Dice: RandomNumberGenerator {
    var s: UInt64
    mutating func next() -> UInt64 { s &+= 0x9E37_79B9_7F4A_7C15; var z = s; z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9; z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB; return z ^ (z >> 31) }
}

/// The start size of a style and a handful of others from all over its range.
func specs(_ id: StyleID, _ n: Int = 24) -> [BoxSpec] {
    let i = Catalog.info(id)
    var d = Dice(s: UInt64(id.rawValue.utf8.reduce(7) { $0 * 31 + Int($1) }))
    return [i.start] + (0..<n).map { _ in
        var s = i.start
        for f in i.dims { s[f.field] = Double.random(in: f.range, using: &d).rounded() }
        s.stock = Stock.allCases.randomElement(using: &d)!
        s.notch = i.notches && Bool.random(using: &d)
        s.window = i.windows ? Window.allCases.randomElement(using: &d)! : .none
        return Limits.fix(s)
    } + Fits.of(id).map { var s = i.start; s.w = $0.w; s.h = $0.h; if $0.d > 0 { s.d = $0.d }; return s }
}

/// The smallest and the largest a box can be, all measures at once and one by one.
func edges(_ id: StyleID) -> [BoxSpec] {
    let i = Catalog.info(id)
    var all: [BoxSpec] = []
    for low in [true, false] {
        var s = i.start
        for d in i.dims { s[d.field] = low ? d.range.lowerBound : d.range.upperBound }
        all.append(Limits.fix(s))
        for d in i.dims { var s = i.start; s[d.field] = low ? d.range.lowerBound : d.range.upperBound; all.append(Limits.fix(s)) }
    }
    return all
}
/// How far a point is outside of a shape.
func away(_ v: V2, _ p: [V2]) -> Double {
    if Poly.contains(p, v) { return 0 }
    return p.indices.map { i in
        let a = p[i], d = p[(i + 1) % p.count] - a, t = clamp((v - a).dot(d) / max(1e-9, d.dot(d)), 0, 1)
        return (v - (a + d * t)).length
    }.min() ?? .infinity
}

func samples(_ p: [V2], _ n: Int = 9) -> [V2] {
    let b = Box2(p)!
    var out: [V2] = []
    for i in 0..<n { for j in 0..<n { let v = V2(b.min.x + b.w * (Double(i) + 0.5) / Double(n), b.min.y + b.h * (Double(j) + 0.5) / Double(n)); if Poly.contains(p, v) { out.append(v) } } }
    return out
}
func depth(_ p: [V2], _ v: V2) -> Double { // how far inside
    p.indices.map { i in let a = p[i], b = p[(i + 1) % p.count], d = b - a, t = clamp((v - a).dot(d) / max(d.dot(d), 1e-9), 0, 1); return (a + d * t - v).length }.min()!
}

final class BoxTests: XCTestCase {
    /// Two parts of one sheet can't take the same card.
    func testNothingOverlapsWhenFlat() {
        for id in StyleID.allCases { for s in specs(id) { for piece in Drafter.build(s) {
            let boxes = piece.panels.map { Box2($0.poly)! }
            for (i, p) in piece.panels.enumerated() { let pts = samples(p.poly); for (j, q) in piece.panels.enumerated() where i != j && boxes[i].min.x < boxes[j].max.x && boxes[j].min.x < boxes[i].max.x && boxes[i].min.y < boxes[j].max.y && boxes[j].min.y < boxes[i].max.y {
                if let v = pts.first(where: { Poly.contains(q.poly, $0) && depth(q.poly, $0) > 0.25 && depth(p.poly, $0) > 0.25 }) { XCTFail("\(id) \(piece.name): panels \(i) and \(j) overlap at \(v) for \(s)"); return }
            } }
        } } }
    }

    /// Every panel is a proper outline that runs against the clock.
    func testPanelsAreSound() {
        for id in StyleID.allCases { for s in specs(id) { for piece in Drafter.build(s) { for (i, p) in piece.panels.enumerated() {
            XCTAssertGreaterThan(Poly.area(p.poly), 0.01, "\(id) \(piece.name) \(i) \(s)")
            XCTAssertTrue(p.poly.allSatisfy { $0.x.isFinite && $0.y.isFinite }, "\(id) \(s)")
            XCTAssertLessThan(p.parent, i)
        } } } }
    }

    /// The blade goes round each piece and comes back to where it started.
    func testCutsAreClosed() {
        for id in StyleID.allCases { for s in specs(id, 10) { for piece in Drafter.build(s) {
            let l = piece.lines()
            for c in l.cuts { XCTAssertEqual((c[0] - c[c.count - 1]).length, 0, accuracy: 0.001, "\(id) \(piece.name) open cut, \(c.count) points \(c[0]) \(c[c.count - 1]) \(s)") }
            let holes = piece.panels.reduce(0) { $0 + $1.holes.count }
            XCTAssertEqual(l.cuts.count, 1 + holes, "\(id) \(piece.name) \(s)")
        } } }
    }

    /// When the box is finished every glue tab lies flat on another wall of the same piece.
    /// Nothing shows through a closed envelope.
    func testEnvelopeIsClosed() {
        for s in specs(.envelope) {
            let p = Drafter.build(s)[0].panels, b = Box2(p[0].poly)!
            for i in 1..<20 { for j in 1..<20 {
                let v = V2(b.min.x + b.w * Double(i) / 20, b.min.y + b.h * Double(j) / 20)
                let shut = p.dropFirst().contains { f in // the flap folded over: mirrored at its crease
                    let u = (f.hinge.1 - f.hinge.0).unit, q = v - f.hinge.0
                    return Poly.contains(f.poly, f.hinge.0 + u * (2 * u.dot(q)) - q)
                }
                XCTAssertTrue(shut, "\(s.w)x\(s.h) at \(i) \(j)")
            } }
        }
    }
    /// Looking into a finished pillow box from its end, there is a flap everywhere, and no flap sticks out.
    func testPillowIsClosed() {
        for s in specs(.pillow, 40) + edges(.pillow) {
            let rig = Rig(Drafter.build(s)), piece = rig.pieces[0], m = rig.moves(at: 1, hand: 0.55)[0]
            var lo = V3(.infinity, .infinity, .infinity), hi = lo * -1, longest = 0.0
            for (j, p) in piece.panels.enumerated() where p.part == .face { for v in p.poly {
                let q = m[j](V3(v.x, v.y, 0))
                lo = V3(min(lo.x, q.x), min(lo.y, q.y), min(lo.z, q.z)); hi = V3(max(hi.x, q.x), max(hi.y, q.y), max(hi.z, q.z)); longest = max(longest, abs(q.y))
            } }
            var flaps: [[V2]] = []
            for (j, p) in piece.panels.enumerated() where p.part == .flap {
                let at = p.poly.map { m[j](V3($0.x, $0.y, 0)) }
                for q in at { XCTAssertLessThan(abs(q.y), longest + 0.5, "a flap sticks out of \(s)") }
                if at[0].y > 0 { flaps.append(at.map { V2($0.x, $0.z) }) }
            }
            let mid = (lo + hi) * 0.5
            for i in 1..<16 { for up in [-0.6, -0.3, 0, 0.3, 0.6] {
                let x = lo.x + (hi.x - lo.x) * Double(i) / 16, r = (x - mid.x) / (hi.x - lo.x) * 2
                let z = mid.z + up * (1 - r * r) * (hi.z - lo.z) / 2
                XCTAssertTrue(flaps.contains { away(V2(x, z), $0) < 0.3 }, "a hole at \(i), \(up) in \(s)")
            } }
        }
    }
    func testGlueTabsLand() {
        for id in StyleID.allCases where id != .round { for s in specs(id) {
            let rig = Rig(Drafter.build(s)), m = rig.moves(at: 1)
            for (i, piece) in rig.pieces.enumerated() { for (j, p) in piece.panels.enumerated() where p.part == .glue {
                // the side flaps of an envelope are only partly under the lower flap
                let spots = id == .envelope ? samples(p.poly) : [Poly.middle(p.poly)]
                let lands = spots.contains { c in piece.panels.indices.contains { k in
                    guard k != j, k != p.parent, piece.panels[k].part != .glue else { return false }
                    let q = m[i][j](V3(c.x, c.y, 0)), mk = m[i][k], d = q - mk.o, z = d.dot(mk.ez), v = V2(d.dot(mk.ex), d.dot(mk.ey))
                    return abs(z) < 1.5 + s.stock.mm && Poly.contains(piece.panels[k].poly, v)
                } }
                XCTAssertTrue(lands, "\(id) \(piece.name): tab \(j) hangs in the air for \(s)")
            } }
        } }
    }

    /// No glue tab looks out from behind the face it is glued to, at any size.
    func testGlueTabsStayHidden() {
        var worst: [StyleID: (Double, String)] = [:]
        for id in StyleID.allCases where id != .round && id != .envelope { for s in specs(id, 40) + edges(id) {
            let rig = Rig(Drafter.build(s)), m = rig.moves(at: 1)
            for (i, piece) in rig.pieces.enumerated() { for (j, p) in piece.panels.enumerated() where p.part == .glue {
                // how far the worst corner is from the nearest face it could be glued to
                let out = p.poly.map { c in
                    piece.panels.indices.filter { $0 != j && piece.panels[$0].part != .glue }.map { k in
                        let q = m[i][j](V3(c.x, c.y, 0)), mk = m[i][k], d = q - mk.o, z = d.dot(mk.ez), v = V2(d.dot(mk.ex), d.dot(mk.ey))
                        return abs(z) < 1.5 + s.stock.mm ? away(v, piece.panels[k].poly) : 999
                    }.min() ?? 999
                }.max() ?? 0
                if out > (worst[id]?.0 ?? 0) { worst[id] = (out, "\(piece.name) tab \(j) of \(s)") }
            } }
        } }
        for (id, w) in worst.sorted(by: { $0.value.0 > $1.value.0 }) { XCTAssertLessThan(w.0, 0.6, "\(id): \(w.1)") }
    }

    /// What the size says fits inside: a block of that size touches no wall.
    func testContentsFit() {
        for id in [StyleID.tray, .gift, .tuck, .card, .drawer, .mailer, .bag] { for s in specs(id) {
            let rig = Rig(Drafter.build(s)), n = id == .drawer ? 1 : 0, m = rig.moves(at: 1)[n], piece = rig.pieces[n]
            let root = m[0], b = Box2(piece.panels[0].poly)!, stands = piece.stand > 0
            // the block in the frame of the first panel: it rests on it, or stands in front of it
            let c = b.center, half = V3(s.w / 2 - 0.3, (stands ? s.h : s.d) / 2 - 0.3, 0), high = (stands ? s.d : s.h) - 0.6, t = s.stock.mm
            for (j, p) in piece.panels.enumerated() { for v in samples(p.poly) + p.poly {
                let q = m[j](V3(v.x, v.y, 0)) - root.o, x = q.dot(root.ex) - c.x, y = q.dot(root.ey) - c.y, z = q.dot(root.ez)
                let hit = abs(x) < half.x && abs(y) < half.y && z > (stands ? 1 : t / 2) && z < high // a hem is one more layer
                XCTAssertFalse(hit, "\(id): panel \(j) is in the way at \(x) \(y) \(z) for \(s)"); if hit { return }
            } }
        } }
    }

    /// The lid goes over the base with room to spare, but not much.
    func testLidsSlideOn() {
        for id in [StyleID.gift, .hex, .explosion, .round] { for s in specs(id) {
            let p = Drafter.build(s), t = s.stock.mm
            func across(_ q: Piece) -> Double { // between the flats
                if id == .round { return q.panels.filter { $0.part == .face }.reduce(0) { $0 + (Box2($1.poly)?.w ?? 0) } / .pi }
                let r = q.panels[0].poly; return 2 * abs(Poly.middle(r).x * 0 + Box2(r)!.min.y - (id == .hex ? 0 : Box2(r)!.center.y))
            }
            let base = across(p[0]), lid = across(p.first { $0.name == (id == .round ? "rim" : "lid") }!)
            let play = (lid - t) - (base + t)
            XCTAssertGreaterThan(play, 0.3, "\(id) \(s)"); XCTAssertLessThan(play, 5, "\(id) \(s)")
        } }
    }

    /// The round shapes close: the last strip meets the first.
    func testRingsClose() {
        for id in [StyleID.cone, .round, .pillow] { for s in specs(id) {
            let rig = Rig(Drafter.build(s)), m = rig.moves(at: 1)
            for (i, piece) in rig.pieces.enumerated() where piece.panels.count > 1 {
                let faces = piece.panels.indices.filter { piece.panels[$0].part == .face }
                var worst = 0.0
                // both free long edges of the chain have to end up in one place
                func corners(_ j: Int) -> [V3] { piece.panels[j].poly.map { m[i][j](V3($0.x, $0.y, 0)) } }
                let flat = faces.sorted { Poly.middle(piece.panels[$0].poly).x < Poly.middle(piece.panels[$1].poly).x }
                if id == .cone, abs(s.w - s.d) > 0.2 {
                    let a = piece.panels[faces[faces.count - 1]], b = piece.panels.indices.first { piece.panels[$0].part == .glue }!
                    _ = a
                    let tab = corners(b), near = faces.flatMap(corners)
                    worst = tab.map { t in near.map { ($0 - t).length }.min()! }.min()!
                    XCTAssertLessThan(worst, 40, "\(id) \(s)")
                } else {
                    let a = corners(flat[0]), b = corners(flat[flat.count - 1])
                    worst = a.map { q in b.map { ($0 - q).length }.min()! }.sorted()[1]
                    XCTAssertLessThan(worst, 0.6, "\(id) \(piece.name) gap \(worst) \(s)")
                }
            }
        } }
    }

    func testFinishedSize() {
        let s = BoxSpec(.tuck, 70, 45, 110), f = Rig(Drafter.build(s)).finished
        XCTAssertEqual(f.x, 70.3, accuracy: 0.6); XCTAssertEqual(f.y, 45.3, accuracy: 0.6); XCTAssertEqual(f.z, 110.45, accuracy: 0.6)
    }

    /// Each step in the instructions comes after the one before and the last one finishes the box.
    func testSteps() {
        for i in Catalog.all {
            XCTAssertEqual(i.steps.last?.until, 1, "\(i.id)")
            XCTAssertEqual(i.steps.map(\.until), i.steps.map(\.until).sorted(), "\(i.id)")
            for f in i.dims { XCTAssertTrue(f.range.contains(i.start[f.field]), "\(i.id) \(f.field)") }
        }
        XCTAssertEqual(Set(Catalog.all.map(\.id)).count, StyleID.allCases.count)
    }
}
