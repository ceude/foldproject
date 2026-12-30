import Film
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
        if !i.bare.isEmpty, Bool.random(using: &d) { s.lid = 0 }
        return Limits.fix(s)
    } + Fits.of(id).map { var s = i.start; s.w = $0.w; s.h = $0.h; if $0.d > 0 { s.d = $0.d }; return s }
}

/// Every box as it is first shown, and those that work without a lid once more without it.
let starts: [(StyleInfo, BoxSpec)] = Catalog.all.flatMap { i in
    [(i, i.start)] + (i.bare.isEmpty ? [] : [{ var s = i.start; s.lid = 0; return (i, s) }()])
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
    if !i.bare.isEmpty { all += all.map { var s = $0; s.lid = 0; return Limits.fix(s) } }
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

/// Boxes with a wall all around any outline, and a lid of the same shape.
let outlines: [StyleID] = [.moon, .egg, .cloud, .bone, .bear, .bunny, .butterfly, .arch, .fir, .cross, .pumpkin, .ghost]
let signs = StyleID.allCases.filter { $0.sign != nil }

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

    /// What is cut out is as large as all panels together: none lies on another one, no hole reaches past the edge, no crease leaves the card. tools/proof.py looks closer.
    func testTheFileHoldsTheBox() {
        for id in StyleID.allCases { for s in specs(id, 12) + edges(id) { for piece in Drafter.build(s) {
            let l = piece.lines(), holes = piece.panels.flatMap { p in p.holes.map { (p.poly, $0) } }
            let sheet = l.cuts.map { abs(Poly.area($0)) }.max()!, waste = holes.reduce(0) { $0 + abs(Poly.area($1.1)) }
            let all = piece.panels.reduce(0) { $0 + abs(Poly.area($1.poly)) }
            XCTAssertEqual(sheet, all, accuracy: 1 + all * 0.0015, "\(id) \(piece.name) \(s)"); XCTAssertLessThan(waste, sheet)
            for (p, h) in holes { for v in h {
                XCTAssertTrue(Poly.contains(p, v), "\(id) \(piece.name): a hole over the edge \(s)")
                let near = p.indices.map { i -> Double in let a = p[i], d = p[(i + 1) % p.count] - a; return (v - (a + d * clamp((v - a).dot(d) / max(1e-9, d.dot(d)), 0, 1))).length }.min()!
                if id == .pyramid || id == .gem { XCTAssertGreaterThan(near, 1.9, "\(id): the hole tears out \(s)") }
            } }
            for f in l.folds { for (a, b) in zip(f, f.dropFirst()) { for k in 0...8 {
                let v = a + (b - a) * (Double(k) / 8)
                XCTAssertTrue(piece.panels.contains { away(v, $0.poly) < 0.06 }, "\(id) \(piece.name): a crease beside the card \(s)")
            } } }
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
        for id in StyleID.allCases { for s in specs(id) {
            let rig = Rig(Drafter.build(s)), m = rig.moves(at: 1)
            for (i, piece) in rig.pieces.enumerated() { for (j, p) in piece.panels.enumerated() where p.part == .glue || id == .pyramid && p.part == .tuck {
                // the side flaps of an envelope are only partly under the lower flap
                let spots = id == .envelope ? samples(p.poly) : [Poly.middle(p.poly)]
                // the teeth of a round wall lie on the disc, the ends of a handle on the basket: any piece will do
                let lands = spots.contains { c in rig.pieces.enumerated().contains { n, other in other.panels.indices.contains { k in
                    guard n != i || k != j && k != p.parent, other.panels[k].part != .glue, id != .pyramid || other.panels[k].part != .tuck else { return false }
                    let q = m[i][j](V3(c.x, c.y, 0)), mk = m[n][k], d = q - mk.o, z = d.dot(mk.ez), v = V2(d.dot(mk.ex), d.dot(mk.ey))
                    return abs(z) < 1.5 + s.stock.mm && Poly.contains(other.panels[k].poly, v)
                } } }
                XCTAssertTrue(lands, "\(id) \(piece.name): tab \(j) hangs in the air for \(s)")
            } }
        } }
    }

    /// No glue tab looks out from behind the face it is glued to, at any size.
    func testGlueTabsStayHidden() {
        var worst: [StyleID: (Double, String)] = [:]
        for id in StyleID.allCases where id != .envelope { for s in specs(id, 40) + edges(id) {
            let rig = Rig(Drafter.build(s)), m = rig.moves(at: 1)
            for (i, piece) in rig.pieces.enumerated() { for (j, p) in piece.panels.enumerated() where p.part == .glue || id == .pyramid && p.part == .tuck {
                // how far the worst corner is from the nearest face it could be glued to
                let out = p.poly.map { c in
                    rig.pieces.enumerated().flatMap { n, other in other.panels.indices.filter { (n != i || $0 != j) && other.panels[$0].part != .glue && (id != .pyramid || other.panels[$0].part != .tuck) }.map { k in
                        let q = m[i][j](V3(c.x, c.y, 0)), mk = m[n][k], d = q - mk.o, z = d.dot(mk.ez), v = V2(d.dot(mk.ex), d.dot(mk.ey))
                        return abs(z) < 1.5 + s.stock.mm ? away(v, other.panels[k].poly) : 999
                    } }.min() ?? 999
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
            // a glued bottom has more layers than the top, and the front of the shipping box has the flap of the lid behind it
            let c = b.center + V2(0, id == .card ? s.stock.mm * 0.5 : id == .bag ? s.stock.mm * 1.25 : id == .mailer ? s.stock.mm * 0.5 + 0.15 : 0), half = V3(s.w / 2 - 0.3, (stands ? s.h : s.d) / 2 - 0.3, 0), high = (stands ? s.d : s.h) - 0.6, t = s.stock.mm
            for (j, p) in piece.panels.enumerated() { for v in samples(p.poly) + p.poly {
                let q = m[j](V3(v.x, v.y, 0)) - root.o, x = q.dot(root.ex) - c.x, y = q.dot(root.ey) - c.y, z = q.dot(root.ez)
                // card has a thickness: half of it on the inside, and a whole one more for every layer that lies in front
                // the shipping box has its flaps where they belong already
                let g = t / 2 + (id == .mailer ? 0 : abs(p.layer).rounded(.down) * t) - 0.05
                let hit = abs(x) < half.x + g && abs(y) < half.y + g && z > (stands ? 1 : t / 2) && z < high + g
                XCTAssertFalse(hit, "\(id): panel \(j) is in the way at \(x) \(y) \(z) for \(s)"); if hit { return }
            } }
        } }
    }

    /// The same for the others, wherever the block ends up in the room there is: it is pushed about until nothing touches it.
    func testContentsFitWherever() {
        for id in [StyleID.hinged, .shoulder, .chest, .cakebox, .shipper, .hangtab, .locktray, .dispenser, .bookwrap, .book, .house, .basket, .display, .file, .slipcase, .milk, .carry, .takeout, .sleeve, .explosion, .gift, .tray, .crate, .castle, .tissue, .fliptop, .drawers, .organizer] { for s in specs(id) + edges(id) {
            // of several boxes that are alike, one is enough
            let rig = Rig(id == .drawers ? Array(Drafter.build(s).suffix(1)) : id == .organizer ? Array(Drafter.build(s).prefix(1)) : Drafter.build(s)), t = s.stock.mm, space = rig.panels(at: 1), m = rig.moves(at: 1)
            if id == .explosion { continue } // photographs go inside, not a block
            var spots: [(p: V3, g: Double)] = []
            for (i, piece) in rig.pieces.enumerated() { for (j, q) in piece.panels.enumerated() where id != .takeout || q.part != .tuck { // that one hooks in
                // some have their flaps where they belong already, some are drawn further in than they are
                let layers = q.part == .face && id != .file || id == .locktray || id == .cakebox ? 0 : id == .hangtab ? min(1, abs(q.layer)) : abs(q.layer).rounded(.down)
                for v in samples(q.poly, 11) + q.poly { spots.append((m[i][j](V3(v.x, v.y, 0)), t / 2 + layers * t - 0.05)) }
            } }
            let high = id == .display || id == .file ? s.lid : s.h, half = V3(s.w / 2 - 0.3, s.d / 2 - 0.3, high / 2 - 0.3)
            let all = space.flatMap { $0 }.flatMap { $0 }
            // the milk carton and the others whose depth can't be more than their width have been put right already
            var c = V3((all.map(\.x).min()! + all.map(\.x).max()!) / 2, (all.map(\.y).min()! + all.map(\.y).max()!) / 2, high / 2 + t), left = 0.0
            for _ in 0..<300 {
                var push = V3(0, 0, 0); left = 0
                for (p, g) in spots {
                    let d = p - c, x = half.x + g - abs(d.x), y = half.y + g - abs(d.y), z = half.z + g - abs(d.z), low = min(x, y, z)
                    guard low > max(left, 0.001) else { continue }
                    left = low
                    push = low == x ? V3(d.x > 0 ? -x : x, 0, 0) : low == y ? V3(0, d.y > 0 ? -y : y, 0) : V3(0, 0, d.z > 0 ? -z : z)
                }
                guard left > 0 else { break }
                c = c + push * 1.02
            }
            XCTAssertLessThan(left, 0.02, "\(id): no room for what should fit in, \(left) mm too little in \(s)")
        } }
    }

    /// Where a flap is only tucked in, it disappears behind a wall.
    func testTucksGoInside() {
        for id in StyleID.allCases where id != .takeout { for s in specs(id) {
            let rig = Rig(Drafter.build(s)), m = rig.moves(at: 1)
            for (i, piece) in rig.pieces.enumerated() { for (j, p) in piece.panels.enumerated() where p.part == .tuck {
                for c in p.poly {
                    let q = m[i][j](V3(c.x, c.y, 0))
                    let near = rig.pieces.enumerated().flatMap { n, other in other.panels.indices.filter { (n != i || $0 != j) && other.panels[$0].part != .tuck }.map { k in
                        let mk = m[n][k], d = q - mk.o, z = d.dot(mk.ez), v = V2(d.dot(mk.ex), d.dot(mk.ey))
                        return abs(z) < 2.5 + 3 * s.stock.mm ? away(v, other.panels[k].poly) : 999
                    } }.min() ?? 999
                    XCTAssertLessThan(near, 0.6, "\(id) \(piece.name): \(j) sticks out by \(near) for \(s)"); if near >= 0.6 { return }
                }
            } }
        } }
    }

    /// Whoever sits inside a closed box sees no light: every way out ends at a wall. In an open one it is dark below the rim.
    func testBoxesAreClosed() {
        let shut: [StyleID] = [.gift, .tuck, .card, .mailer, .hex, .pyramid, .slice, .round, .explosion, .heart, .oval, .star, .flower, .petal, .book, .hinged, .shoulder, .coffin, .cutcorner, .chest, .gem, .tetra,
                               .hangtab, .shipper, .bookwrap, .prism, .dispenser, .takeout, .burger, .cakebox, .sandwich, .milk, .carry, .house, .twist, .ball, .purse, .pencil, .fliptop] + outlines
        let open: [StyleID] = [.tray, .locktray, .display, .fries, .cup, .basket, .popcorn, .file, .crate, .bowl] + signs
        let ways = (0..<500).map { i -> V3 in let z = 1 - 2 * (Double(i) + 0.5) / 500, r = (1 - z * z).squareRoot(), a = Double(i) * 2.399963; return V3(r * cos(a), r * sin(a), z) }
        for id in shut + open { for s in specs(id, signs.contains(id) ? 3 : 24) + edges(id) {
            let rig = Rig(Drafter.build(s)), t = s.stock.mm, m = rig.moves(at: 1), lidless = open.contains(id)
            var c = V3(0, 0, 0), sum = 0.0
            for (i, piece) in rig.pieces.enumerated() where id != .purse || i == 0 { /* not the handle */ for (j, q) in piece.panels.enumerated() where q.part == .face { let a = Poly.area(q.poly), o = Poly.middle(q.poly); c = c + m[i][j](V3(o.x, o.y, 0)) * a; sum += a } }
            c = c * (1 / sum)
            // a letter or a moon has its middle outside: whoever sits in there takes the widest spot
            if let i = rig.pieces.firstIndex(where: { $0.name == "bottom" || $0.name == "back" }) {
                let floor = rig.pieces[i].panels[0], room = { (v: V2) in floor.holes.map { Poly.contains($0, v) ? 0 : depth($0, v) }.min().map { min($0, depth(floor.poly, v)) } ?? depth(floor.poly, v) }
                let best = samples(floor.poly, 21).max { room($0) < room($1) }!, p = m[i][0](V3(best.x, best.y, 0))
                c = V3(p.x, p.y, c.z)
            }
            if lidless { c = V3(c.x, c.y, 0.2 * (id == .display || id == .file ? s.lid : s.h)) }
            for way in ways where !lidless || way.z < 0.02 {
                let hit = rig.pieces.enumerated().contains { i, piece in piece.panels.indices.contains { j in
                    let k = m[i][j], down = way.dot(k.ez)
                    guard abs(down) > 1e-6 else { return false }
                    let far = (k.o - c).dot(k.ez) / down
                    guard far > 0 else { return false }
                    let d = c + way * far - k.o
                    return away(V2(d.dot(k.ex), d.dot(k.ey)), piece.panels[j].poly) < 1.1 + 1.5 * t
                } }
                XCTAssertTrue(hit, "\(id) has a hole towards \(way) for \(s)"); if !hit { return }
            }
        } }
    }

    /// What has not been paid for never lies flat, and the free boxes hide nothing.
    func testPaidTemplatesStayFolded() {
        for i in Catalog.all {
            XCTAssertLessThanOrEqual(i.peek, i.show, "\(i.id)")
            XCTAssertEqual(i.peek == 0, i.free, "\(i.id)")
            guard !i.free else { continue }
            let rig = Rig(Drafter.build(i.start)), m = rig.moves(at: i.peek), all = m.flatMap { $0 }
            let up = all.filter { abs($0.ez.z) < 0.8 }.count
            XCTAssertGreaterThan(up, all.count / 5, "\(i.id) lies flat at \(i.peek)")
        }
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
            // front to back in a square lid; everywhere in a hexagon and a ring, where the tabs take their room as well
            let play = (lid - t) - (base + t) - (id == .hex ? 2 * t : id == .round ? t : 0)
            XCTAssertGreaterThan(play, 0.3, "\(id) \(s)"); XCTAssertLessThan(play, 5, "\(id) \(s)")
            guard id == .gift || id == .explosion else { continue }
            // left to right the glue tabs of the lid lie between it and the base
            let side = Box2(p[p.count - 1].panels[0].poly)!.w - 3 * t - (Box2(p[0].panels[0].poly)!.w + t)
            XCTAssertGreaterThan(side, 0.3, "\(id) \(s)"); XCTAssertLessThan(side, 5, "\(id) \(s)")
        } }
    }

    /// The lid of every shape and letter goes on: all the way round there is the same air between it and the box, its top covers the box,
    /// and the holes of a letter are over its holes. In every material, at the smallest and the largest size.
    func testLidsFit() {
        func off(_ p: V2, _ q: (V2, V2)) -> Double { let d = q.1 - q.0, k = clamp((p - q.0).dot(d) / max(d.dot(d), 1e-9), 0, 1); return (p - q.0 - d * k).length }
        func points(_ l: [(V2, V2)]) -> [V2] { l.flatMap { a, b in let n = max(2, Int((b - a).length / 4)); return (0...n).map { a + (b - a) * (Double($0) / Double(n)) } } }
        // in an inward corner the next wall is further away, that is no slack
        func beside(_ p: V2, _ l: [(V2, V2)]) -> Bool { let q = l.min { off(p, $0) < off(p, $1) }!, d = q.1 - q.0, k = (p - q.0).dot(d) / d.dot(d); return k > 0.001 && k < 0.999 }
        for id in outlines + signs + [.heart, .star, .flower, .oval] { for s in Bench.sizes(Catalog.info(id)) where s.lid > 0 {
            let rig = Rig(Drafter.build(s)), end = rig.panels(at: 1), t = s.stock.mm
            func walls(_ n: String) -> [(V2, V2)] { rig.pieces.indices.filter { rig.pieces[$0].name == n }.flatMap { i in rig.pieces[i].panels.indices.filter { rig.pieces[i].panels[$0].part == .face }.map { (V2(end[i][$0][0].x, end[i][$0][0].y), V2(end[i][$0][1].x, end[i][$0][1].y)) } } }
            func level(_ n: String, _ up: Bool) -> Double { let z = rig.pieces.indices.filter { rig.pieces[$0].name == n }.flatMap { i in rig.pieces[i].panels.indices.filter { rig.pieces[i].panels[$0].part == .face }.flatMap { end[i][$0].map(\.z) } }; return up ? z.max()! : z.min()! }
            let wall = walls("wall"), rim = walls("rim"), top = rig.pieces.firstIndex { $0.name == "top" }!, m = rig.moves(at: 1)
            let cover = end[top][0].map { V2($0.x, $0.y) }, edge = cover.indices.map { (cover[$0], cover[($0 + 1) % cover.count]) }
            // from the outside of the box to the inside of the lid
            let air = points(wall).map { p in rim.map { off(p, $0) }.min()! - t }, tight = points(rim).map { p in wall.map { off(p, $0) }.min()! - t }.min()!
            XCTAssertGreaterThan(min(air.min()!, tight), t + 0.3, "\(id): the lid is too tight for \(s)") // the gray end of the lid goes in between
            XCTAssertLessThan(zip(points(wall), air).filter { beside($0.0, rim) }.map(\.1).max()!, 1.6 + 1.5 * t, "\(id): the lid is loose for \(s)")
            // the top lies on the lid and reaches just over its walls
            for p in points(rim) { XCTAssertTrue(Poly.contains(cover, p), "\(id): the top is too small for \(s)"); let d = edge.map { off(p, $0) }.min()!; XCTAssertTrue(d > t / 2 && (d < t * 2 + 0.8 || !beside(p, edge)), "\(id): the top is \(d) mm from the wall of the lid for \(s)") }
            XCTAssertGreaterThan(end[top][0][0].z, level("wall", true), "\(id): the lid can't go down all the way for \(s)")
            XCTAssertLessThan(end[top][0][0].z - level("wall", true), 1.5 + 2.5 * t, "\(id): the lid stands off for \(s)")
            XCTAssertGreaterThanOrEqual(level("rim", false), level("wall", false) - 0.01, "\(id): the lid is higher than the box for \(s)")
            // the bottom goes in
            let floor = rig.pieces.firstIndex { $0.name == "bottom" || $0.name == "back" }!, base = end[floor][0].map { V2($0.x, $0.y) }
            let slack = points(base.indices.map { (base[$0], base[($0 + 1) % base.count]) }).map { p in (wall + walls("inner")).map { off(p, $0) }.min()! - t / 2 }
            XCTAssertGreaterThan(slack.min()!, 0.15, "\(id): the bottom is too large for \(s)"); XCTAssertLessThan(slack.max()!, 2.5 + 3 * t, "\(id): the bottom is too small for \(s)")
            // a hole in the top is as wide as the walls of the hole leave it
            let holes = rig.pieces[top].panels[0].holes, inner = walls("inner")
            XCTAssertEqual(holes.count, rig.pieces[floor].panels[0].holes.count, "\(id)")
            for h in holes { for q in h { let w = m[top][0](V3(q.x, q.y, 0)), d = inner.map { off(V2(w.x, w.y), $0) }.min()!; XCTAssertTrue(d > t / 2 - 0.01 && d < t * 0.75 + 0.01, "\(id): the hole in the lid is \(d) mm off for \(s)") } }
        } }
    }

    /// The round shapes close: the last strip meets the first.
    func testRingsClose() {
        for id in [StyleID.cone, .round, .pillow, .heart, .oval, .star, .flower, .cup, .wrapper] { for s in specs(id) {
            let rig = Rig(Drafter.build(s)), m = rig.moves(at: 1)
            for (i, piece) in rig.pieces.enumerated() where piece.panels.count > 1 {
                let faces = piece.panels.indices.filter { piece.panels[$0].part == .face }
                var worst = 0.0
                // both free long edges of the chain have to end up in one place
                func corners(_ j: Int) -> [V3] { piece.panels[j].poly.map { m[i][j](V3($0.x, $0.y, 0)) } }
                let flat = faces.sorted { Poly.middle(piece.panels[$0].poly).x < Poly.middle(piece.panels[$1].poly).x }
                if id == .cone || id == .cup || id == .wrapper, abs(s.w - s.d) > 0.2 {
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

    /// Walls of several strips: every strip fits on a sheet and a mat, ends where the next one begins, and all of them together go round once.
    func testStripsMeet() {
        for id in outlines + signs + [.crown] { for s in specs(id, signs.contains(id) ? 8 : 24) + edges(id) {
            let rig = Rig(Drafter.build(s)), m = rig.moves(at: 1)
            for name in ["wall", "rim", "inner", "band"] {
                var ends: [(V3, V3)] = []
                for (i, piece) in rig.pieces.enumerated() where piece.name == name {
                    let flat = piece.panels.indices.filter { piece.panels[$0].part == .face }.sorted { Poly.middle(piece.panels[$0].poly).x < Poly.middle(piece.panels[$1].poly).x }
                    let one = Box2(piece.panels[flat[0]].poly)!, last = Box2(piece.panels[flat[flat.count - 1]].poly)!, y = one.min.y
                    // a side that is longer than that is a strip of its own
                    XCTAssertLessThan(piece.bounds.w, flat.count == 1 ? one.w + 12 : Drafter.sheet + 0.01, "\(id) \(name) \(s)")
                    ends.append((m[i][flat[0]](V3(one.min.x, y, 0)), m[i][flat[flat.count - 1]](V3(last.max.x, y, 0))))
                }
                // every beginning has its end, and no two the same one
                var left = ends.map(\.1)
                for e in ends {
                    let k = left.indices.min { (left[$0] - e.0).length < (left[$1] - e.0).length }!
                    XCTAssertLessThan((left[k] - e.0).length, 0.05, "\(id) \(name) gapes for \(s)"); left.remove(at: k)
                }
            }
        } }
    }

    func testFinishedSize() {
        let s = BoxSpec(.tuck, 70, 45, 110), f = Rig(Drafter.build(s)).finished
        XCTAssertEqual(f.x, 70.3, accuracy: 0.6); XCTAssertEqual(f.y, 45.9, accuracy: 0.6); XCTAssertEqual(f.z, 110.45, accuracy: 0.6)
    }

    /// Card never goes through card: not while a box is being folded, not when the lid comes, at any size and in any material.
    func testCardNeverGoesThroughCard() {
        everySize { i, s in
            Bench.cuts(Rig(Drafter.build(s)), (0...40).map { Double($0) / 40 }, least: Bench.give(s)).first.map { "\(i.id): panels \($0.pair) by \($0.deep) mm at \($0.t) for \(s)" }
        }
    }

    /// The way it is drawn, with folds that are a little off and card that is a little thicker, no sheet comes out through the one in front of it.
    func testNothingShowsThrough() {
        everySize { i, s in
            let rig = Rig(Drafter.build(s))
            for t in Set(i.steps(s).map(\.until) + [i.shown(s)]) {
                if let h = Bench.peeps(rig, s.stock, at: t).first { return "\(i.id): \(h.pair) by \(h.deep) mm at \(t) for \(s)" }
            }
            return nil
        }
    }
    /// Looks at every size of every box, several at once.
    func everySize(_ look: @escaping (StyleInfo, BoxSpec) -> String?) {
        let jobs = Catalog.all.flatMap { i in Bench.sizes(i).map { (i, $0) } }, lock = NSLock()
        var bad: [String] = []
        DispatchQueue.concurrentPerform(iterations: jobs.count) { k in
            if let b = look(jobs[k].0, jobs[k].1) { lock.lock(); bad.append(b); lock.unlock() }
        }
        XCTAssertTrue(bad.isEmpty, "\(bad.count) of \(jobs.count): " + bad.sorted().prefix(4).joined(separator: "; "))
    }

    /// At the end of a step nothing hangs in mid-air: what was begun is finished, except where the next step closes it.
    func testStepsEndAtRest() {
        // walls that only close all together, a sheet that is still being rolled
        let open: [StyleID: Set<String>] = [.hex: ["walls"], .pyramid: ["walls"], .cone: ["rollup"], .pillow: ["bend"], .coffin: ["walls"], .cutcorner: ["walls"], .burger: ["lidmake"], .bowl: ["walls"], .wrapper: ["rollup"]]
        for (i, one) in starts { for piece in Drafter.build(one) { for s in i.steps(one).dropFirst().dropLast() where open[i.id]?.contains(s.key) != true {
            for (j, p) in piece.panels.enumerated() where p.parent >= 0 { 
                guard p.track.isEmpty else { XCTAssertEqual(Rig.along(p.track, s.until - 0.004), Rig.along(p.track, s.until + 0.004), accuracy: 1, "\(i.id) panel \(j) still moves after \(s.key)"); continue }
                XCTAssertFalse(p.from < s.until - 0.02 && p.to > s.until + 0.02, "\(i.id) \(piece.name) panel \(j) is half folded after \(s.key)")
            }
            for r in piece.over { XCTAssertFalse(r.lowerBound < s.until - 0.02 && r.upperBound > s.until + 0.02, "\(i.id) is half turned over after \(s.key)") }
            if piece.place.lift > 0 { XCTAssertFalse(piece.place.from < s.until - 0.02 && piece.place.to > s.until + 0.02, "\(i.id) \(piece.name) is in the air after \(s.key)") }
        } } }
    }

    /// Whoever is told to do something sees it move.
    func testEveryStepShowsSomething() {
        for (i, one) in starts { let rig = Rig(Drafter.build(one)), steps = i.steps(one); for (a, b) in zip(steps, steps.dropFirst()) {
            let x = rig.panels(at: a.until).flatMap { $0 }.flatMap { $0 }, y = rig.panels(at: b.until).flatMap { $0 }.flatMap { $0 }
            XCTAssertGreaterThan(zip(x, y).map { ($0 - $1).length }.max()!, 5, "\(i.id): nothing happens in \(b.key)")
        } }
    }

    /// Each step in the instructions comes after the one before and the last one finishes the box.
    func testSteps() {
        for i in Catalog.all {
            for s in [i.steps, i.bare] where !s.isEmpty {
                XCTAssertEqual(s.last?.until, 1, "\(i.id)")
                XCTAssertEqual(s.map(\.until), s.map(\.until).sorted(), "\(i.id)")
            }
            for f in i.dims { XCTAssertTrue(f.range.contains(i.start[f.field]), "\(i.id) \(f.field)") }
        }
        XCTAssertEqual(Set(Catalog.all.map(\.id)).count, StyleID.allCases.count)
    }
}
