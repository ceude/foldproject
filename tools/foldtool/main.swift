import Foundation
import FoldCore
import Film

// Looks at the engine without a phone: swift run -c release foldtool <what> <folder> ...
//   sheet  <folder> [style...]                                  every box in six stages of folding
//   photo  <folder> style width zoom yaw pitch fold ground [paper motif ink]   one box; ground is mat, clear or a colour
//   film   - tall|wide scale from step [to]                     the opening as raw pictures on standard output
//   reel   - etsy|cricut scale from step [to]                   the two short films, as raw pictures; marks <file> etsy|cricut is what is drawn over them
//   plates <folder> [name...]                                   every box alone on nothing but its shadow, the group of the offer and the first picture of the opening
//   store  <folder> [scale] [header|search]                     the pictures for the App Store page and the search results
//   touch                                                       how close the boxes in the opening come to each other
//   steps  <folder> [style...]                                  what the instructions show at the end of every step, and halfway to it
//   bench  - [n] [style...]                                     folds every box in n moments and says where card goes through card
//   dump   <folder> [n]                                         every box as numbers, flat and at n moments of the folding, for the bench test
//   mesh   <folder> [parcel|diy]                                the boxes of the New Year film, of the parcel films or of the DIY film as numbers, for tools/yule
//   proof  <folder>                                            the SVG and DXF files of every box in every size, with what should come out, for tools/proof.py
//   fits   <folder> [style...]                                  every ready-made and every extreme size, finished
//   icon   <folder> [size]                                      the icon of the app
//   files  <folder> style...                                    the PDF, SVG and DXF files
//   speed                                                       how long everything takes
let a = Array(CommandLine.arguments.dropFirst()), what = a.first ?? "", dir = a.count > 1 ? a[1] : "."
let shop = Dictionary(uniqueKeysWithValues: StyleID.allCases.map { ($0, Catalog.art($0)) })
func arg(_ i: Int, _ d: Double) -> Double { a.count > i ? Double(a[i]) ?? d : d }
func save(_ r: Raster, _ name: String) { // a plain bitmap
    var d = Data("BM".utf8)
    func u32(_ v: Int) { withUnsafeBytes(of: UInt32(truncatingIfNeeded: v).littleEndian) { d.append(contentsOf: $0) } }
    for v in [54 + r.px.count, 0, 54, 40, r.w, -r.h, 1 | 32 << 16, 0, r.px.count, 2835, 2835, 0, 0] { u32(v) }
    var px = r.px; for i in stride(from: 0, to: px.count, by: 4) { px.swapAt(i, i + 2) }
    try! (d + px).write(to: URL(fileURLWithPath: "\(dir)/\(name).bmp"))
}
func ground(_ s: String) -> Ground { s == "clear" ? .clear : UInt32(s, radix: 16).map { .sheet(RGB($0)) } ?? .mat(cell: 10) }
func prop(_ id: StyleID, _ fold: Double, _ wear: Art? = nil) -> Prop { let i = Catalog.info(id), r = Rig(Drafter.build(i.start)), art = wear ?? shop[id] ?? Art(.kraft); return Prop(r, art, i.start.stock, fold: fold, print: Print(r, art)) }

final class Locked<T>: @unchecked Sendable {
    private let lock = NSLock(); private(set) var value: T
    init(_ v: T) { value = v }
    func set<K, V>(_ k: K, _ v: V) where T == [K: V] { lock.lock(); value[k] = v; lock.unlock() }
}

switch what {
case "sheet":
    let n = 300
    for i in Catalog.all where a.count < 3 || a.contains(i.id.rawValue) {
        var row = Raster(w: n * 6, h: n, px: [UInt8](repeating: 255, count: n * n * 24))
        for (k, t) in [0, 0.3, 0.5, 0.7, i.show, 1].enumerated() {
            var p = Photo([prop(i.id, t)], w: n, h: n); p.camera.yaw = i.yaw; p.ground = .mat(cell: 10)
            let r = p.take()
            for y in 0..<n { row.px.replaceSubrange((y * n * 6 + k * n) * 4..<(y * n * 6 + k * n + n) * 4, with: r.px[y * n * 4..<(y + 1) * n * 4]) }
        }
        save(row, i.id.rawValue)
    }
case "steps":
    let n = 420
    for i in Catalog.all where a.count < 3 || a.contains(i.id.rawValue) {
        var at: [Double] = [0]
        for s in i.steps.dropFirst() { at += [(at.last! + s.until) / 2, s.until] }
        var row = Raster(w: n * at.count, h: n, px: [UInt8](repeating: 255, count: n * n * at.count * 4))
        for (k, t) in at.enumerated() {
            var q = prop(i.id, t); q.guide = true
            var p = Photo([q], w: n, h: n); p.camera = Camera(yaw: i.yaw, pitch: max(38, 28 + i.tilt)); p.ground = .mat(cell: 10)
            let r = p.take()
            for y in 0..<n { row.px.replaceSubrange((y * n * at.count + k * n) * 4..<(y * n * at.count + k * n + n) * 4, with: r.px[y * n * 4..<(y + 1) * n * 4]) }
        }
        save(row, "steps-\(i.id.rawValue)")
    }
case "bench":
    let n = Int(arg(2, 100)), pick = Catalog.all.filter { a.count < 4 || a.contains($0.id.rawValue) || a.contains("all") }, every = a.contains("all") || a.contains("wide")
    let jobs: [(StyleInfo, BoxSpec)] = pick.flatMap { i in (every ? Bench.sizes(i) : [i.start]).map { (i, $0) } }
    let found = Locked<[Int: String]>([:])
    DispatchQueue.concurrentPerform(iterations: jobs.count) { k in
        let (i, s) = jobs[k], hits = Bench.cuts(Rig(Drafter.build(s)), (0...n).map { Double($0) / Double(n) }, least: Bench.give(s))
        guard !hits.isEmpty || !every else { return }
        let text = hits.prefix(every ? 2 : 14).map { String(format: "   %@  %.1f mm at %.2f", $0.pair, $0.deep, $0.t) }.joined(separator: every ? "" : "\n")
        found.set(k, "\(i.id): \(hits.count) " + (every ? "\(s.w)x\(s.d)x\(s.h) lid \(s.lid) n \(s.count),\(s.count2) \(s.stock)" : "\n") + text)
    }
    print(jobs.count, "boxes"); for k in jobs.indices { if let t = found.value[k] { print(t) } }
case "peeps":
    // sheets that come out through others the way they are drawn: peeps - all
    let every = a.contains("all") || a.contains("wide")
    let jobs: [(StyleInfo, BoxSpec)] = Catalog.all.filter { a.contains("all") || a.count < 3 || a.last == "always" || a.contains($0.id.rawValue) }.flatMap { i in (every ? Bench.sizes(i) : [i.start]).map { (i, $0) } }
    let found = Locked<[Int: String]>([:])
    DispatchQueue.concurrentPerform(iterations: jobs.count) { k in
        let (i, s) = jobs[k], rig = Rig(Drafter.build(s))
        var moments: [Double] = i.steps(s).map(\.until) + [i.shown(s)]
        if a.contains("always") { moments += (0...50).map { Double($0) / 50 } }
        var hits = Set(moments).sorted().flatMap { Bench.peeps(rig, s.stock, at: $0) }
        hits.sort { $0.deep > $1.deep }
        guard !hits.isEmpty else { return }
        let text = hits.prefix(every ? 3 : 14).map { h in
            let p = [h.a, h.b].map { "\(rig.pieces[$0.piece].name).\($0.panel)\(rig.pieces[$0.piece].panels[$0.panel].part)" }.joined(separator: "/")
            return String(format: "   %@ %.2f at %.2f (%.2f…%.2f)", p, h.deep, h.t, h.low, h.high) }.joined(separator: every ? "" : "\n")
        found.set(k, "\(i.id): \(hits.count) " + (every ? "\(s.w)x\(s.d)x\(s.h) lid \(s.lid) n \(s.count),\(s.count2) \(s.stock)" : "\n") + text)
    }
    print(jobs.count, "boxes,", found.value.count, "with a sheet that shows through"); for k in jobs.indices { if let t = found.value[k] { print(t) } }
case "dump":
    let n = Int(arg(2, 40))
    func pt(_ v: V2) -> [Double] { [v.x, v.y] }
    func pt(_ v: V3) -> [Double] { [v.x, v.y, v.z] }
    for i in Catalog.all {
        let boxes: [[String: Any]] = Bench.sizes(i).map { s in
            let rig = Rig(Drafter.build(s))
            let pieces: [[String: Any]] = rig.pieces.map { p in
                let l = p.lines()
                let panels: [[String: Any]] = p.panels.map { q in ["poly": q.poly.map(pt), "holes": q.holes.map { $0.map(pt) }, "parent": q.parent, "hinge": [pt(q.hinge.0), pt(q.hinge.1)], "angle": q.angle, "from": q.from, "to": q.to, "part": q.part.rawValue, "layer": q.layer, "soft": q.soft] }
                return ["name": p.name, "panels": panels, "cuts": l.cuts.map { $0.map(pt) }, "folds": l.folds.map { $0.map(pt) }, "from": p.place.from, "to": p.place.to, "joins": p.joins.map { [pt($0.0), pt($0.1)] }]
            }
            let frames: [Any] = (0...n).map { k in rig.panels(at: Double(k) / Double(n)).map { $0.map { $0.map(pt) } } }
            return ["style": i.id.rawValue, "spec": ["w": s.w, "d": s.d, "h": s.h, "lid": s.lid, "count": s.count, "count2": s.count2, "stock": s.stock.rawValue, "t": s.stock.mm], "steps": i.steps(s).map { [$0.key, $0.until] as [Any] }, "pieces": pieces, "frames": frames]
        }
        try! JSONSerialization.data(withJSONObject: boxes).write(to: URL(fileURLWithPath: "\(dir)/\(i.id.rawValue).json"))
    }
case "mesh": // foldtool mesh <folder> [parcel|diy]
    for b in (a.contains("parcel") ? Mesh.parcel : a.contains("diy") ? Mesh.diy : Mesh.yule) { try! JSONSerialization.data(withJSONObject: Mesh.json(b.spec, b.art, moments: b.moments)).write(to: URL(fileURLWithPath: "\(dir)/\(b.name).json")) }
case "proof":
    // for tools/proof.py: the files as somebody gets them, and next to each what should come out when it is folded
    let all = Catalog.all.flatMap { i in Bench.sizes(i).enumerated().map { (i.id, $0.offset, $0.element) } }
    func pt(_ v: V2) -> [Double] { [v.x, v.y] }
    func pt(_ v: V3) -> [Double] { [v.x, v.y, v.z] }
    DispatchQueue.concurrentPerform(iterations: all.count) { n in
        let (id, k, s) = all[n], rig = Rig(Drafter.build(s)), end = rig.panels(at: 1), name = "\(dir)/\(id.rawValue)-\(k)"
        let pieces: [[String: Any]] = rig.pieces.enumerated().map { i, p in
            let panels: [[String: Any]] = p.panels.enumerated().map { j, q in ["poly": q.poly.map(pt), "holes": q.holes.map { $0.map(pt) }, "parent": q.parent, "hinge": [pt(q.hinge.0), pt(q.hinge.1)], "angle": q.track.last?.angle ?? q.angle, "part": q.part.rawValue, "soft": q.soft, "end": end[i][j].map(pt)] }
            return ["name": p.name, "panels": panels, "joins": p.joins.map { [pt($0.0), pt($0.1)] }, "creases": p.creases.map { [pt($0.0), pt($0.1)] }]
        }
        let j: [String: Any] = ["style": id.rawValue, "spec": "w \(s.w) d \(s.d) h \(s.h) lid \(s.lid) n \(s.count) \(s.count2) \(s.stock.rawValue) \(s.window.rawValue)", "t": s.stock.mm, "pieces": pieces]
        try! JSONSerialization.data(withJSONObject: j).write(to: URL(fileURLWithPath: name + ".json"))
        try! Files.svg(rig.pieces).write(toFile: name + ".svg", atomically: false, encoding: .utf8)
        try! Files.dxf(rig.pieces).write(toFile: name + ".dxf", atomically: false, encoding: .utf8)
    }
case "photo":
    let id = StyleID(rawValue: a[2])!, info = Catalog.info(id), n = Int(arg(3, 900))
    let wear = a.count > 11 ? Art(Paper(rawValue: a[9])!, Motif(rawValue: a[10])!, Paper(rawValue: a[11])!) : nil
    var p = Photo([prop(id, arg(7, info.show), wear)], w: n, h: n * 9 / 10)
    p.camera = Camera(yaw: arg(5, info.yaw), pitch: arg(6, 28 + info.tilt), zoom: arg(4, 1)); p.ground = ground(a.count > 8 ? a[8] : "mat")
    save(p.take(), id.rawValue)
case "fits":
    // every ready-made size and the limits of every box, finished, as one contact sheet per box
    let n = 360
    for i in Catalog.all where a.count < 3 || a.contains(i.id.rawValue) {
        var all: [BoxSpec] = [i.start] + Fits.of(i.id).map { var s = i.start; s.w = $0.w; s.h = $0.h; if $0.d > 0 { s.d = $0.d }; return Limits.fix(s) }
        for low in [true, false] { var s = i.start; for d in i.dims { s[d.field] = low ? d.range.lowerBound : d.range.upperBound }; all.append(Limits.fix(s)) }
        for d in i.dims { for low in [true, false] { var s = i.start; s[d.field] = low ? d.range.lowerBound : d.range.upperBound; all.append(Limits.fix(s)) } }
        let wide = 6, rows = (all.count + wide - 1) / wide
        var sheet = Raster(w: n * wide, h: n * rows, px: [UInt8](repeating: 255, count: n * n * wide * rows * 4))
        for (k, s) in all.enumerated() {
            let r = Rig(Drafter.build(s)), art = shop[i.id] ?? Art(.kraft)
            var p = Photo([Prop(r, art, s.stock, fold: arg(3, 1), print: Print(r, art))], w: n, h: n); p.camera = Camera(yaw: i.yaw, pitch: 28); p.ground = .mat(cell: 10); p.fine = false
            let q = p.take(), x0 = k % wide * n, y0 = k / wide * n
            for y in 0..<n { let at = ((y0 + y) * n * wide + x0) * 4; sheet.px.replaceSubrange(at..<at + n * 4, with: q.px[y * n * 4..<(y + 1) * n * 4]) }
        }
        save(sheet, "fits-\(i.id.rawValue)")
    }
case "icon":
    // the icon of the app: a template on its way to being a box, folded along the dashed lines
    let n = Int(arg(2, 2048)), size = 100.0, high = 60.0, h = size / 2
    var box = Piece("box")
    let base = box.root([V2(-h, -h), V2(h, -h), V2(h, h), V2(-h, h)])
    for k in 0..<4 { box.add(base, side: k, [V2(0, 0), V2(size, 0), V2(size, high), V2(0, high)], fold: -90, 0, 1) }
    box.stand = 180 // the printed side up
    let rig = Rig([box])
    let lines = Print(rig) { _, _, _ in
        var all: [[V2]] = []
        for q in box.panels.dropFirst() {
            let a = q.hinge.0, d = q.hinge.1 - a, u = d.unit, side = u.left * 3, one = d.length / 10.2
            for i in 0..<5 { let s = a + u * (one * (0.6 + Double(i) * 2)), e = s + u * one; all.append([s - side, e - side, e + side, s + side]) }
        }
        return (all, [])
    }
    var q = Prop(rig, Art(.sun), .card, fold: 0.43, print: lines); q.ink = RGB(0x1B5A50)
    var p = Photo([q], w: n, h: n); p.camera = Camera(yaw: 45, pitch: 71); p.ground = .sheet(RGB(0x1F6A5D)); p.margin = 0.085
    var r = p.take()
    for i in stride(from: 0, to: r.px.count, by: 4) { // yellow in the shade turns green to the eye, so it gets warmer
        let x = Double(r.px[i]), y = Double(r.px[i + 1]), z = Double(r.px[i + 2])
        guard x > y, z < y * 0.75 else { continue }
        let k = max(0, 1 - x / 246) * min(1, (y * 0.75 - z) / 30)
        r.px[i] = UInt8(min(255, x * (1 + 0.28 * k))); r.px[i + 1] = UInt8(y * (1 - 0.18 * k))
    }
    save(r, "icon")
case "film":
    let cut = a[2] == "wide" ? Opening.wide : Opening.tall, last = Int(Opening.seconds * 60) - 1
    for i in stride(from: Int(arg(4, 0)), through: Int(arg(6, Double(last))), by: Int(arg(5, 1))) { FileHandle.standardOutput.write(Data(Opening.shot(Double(i) / 60, cut, arg(3, 2)).take().px)) }
case "reel":
    // reel - etsy|cricut scale from step [to]: raw pictures on standard output
    for i in stride(from: Int(arg(4, 0)), through: Int(arg(6, Reel.seconds(a[2]) * Reel.fps - 1)), by: Int(arg(5, 1))) { FileHandle.standardOutput.write(Data(Reel.shot(a[2], Double(i) / Reel.fps, arg(3, 1)).photo.take().px)) }
case "touch":
    // touch - gift|order: what goes through something else in a film, ten times a second
    var worst = 99.0
    for i in 0..<Int(a[2] == "gift" ? 205 : 177) { let t = Double(i) / 10; for p in Touch.pairs(Story.scene(a[2], t), within: 1) { worst = min(worst, p.gap); if p.gap < 0 { print(t, p.pair) } } }
    print(a[2], "closest", worst)
case "batch":
    // when each box of the batch lands, and how far to the side
    print("[" + Reel.batch.map { String(format: "[%.3f, %.2f]", 7.5 + 4.05 + $0.from, $0.at.x / 260) }.joined(separator: ", ") + "]")
case "marks":
    let all = (0..<Int(Reel.seconds(a[2]) * Reel.fps)).map { Reel.shot(a[2], Double($0) / Reel.fps, 1).marks }
    try! JSONEncoder().encode(all).write(to: URL(fileURLWithPath: dir))
case "plates":
    // `n` is the longer side of what is shown, in pixels; the shadow falls into the room around it
    func plate(_ name: String, _ props: [Prop], _ c: Camera, _ n: Double) {
        if a.count > 2, !a.contains(name) { return }
        let l = n * 0.2, r = n * 0.3, t = n * 0.12, b = n * 0.26
        var p = Photo(props, w: Int(n + l + r), h: Int(n + t + b), room: Box2(V2(l, t), V2(l + n, t + n)))
        p.camera = c; p.margin = 0; save(p.take(), name)
    }
    for i in Catalog.all {
        let first = Catalog.all.first { $0.shelf == i.shelf }!.id == i.id // stands large on its sheet
        plate(i.id.rawValue, [prop(i.id, i.show)], Camera(yaw: i.yaw, pitch: 24 + i.tilt), first ? 720 : 420)
    }
    plate("offer", Still.paid.map { let r = Rig(Drafter.build($0.spec)); return Prop(r, $0.art, $0.spec.stock, fold: $0.fold, at: V3($0.x, $0.y, $0.z), turn: $0.turn, print: Print(r, $0.art)) }, Camera(yaw: 24, pitch: 21), 1100)
    for (name, cut) in [("start-tall", Opening.tall), ("start-wide", Opening.wide)] where a.count < 3 || a.contains(name) {
        // around the template only
        let k = 3.0, n = 330.0 * cut.near / Opening.tall.near
        var p = Opening.shot(0, cut, k)
        p.w = Int(n * k); p.h = Int(n * k); p.ground = .clear; p.led!.at = V2(n * k / 2, n * k / 2)
        save(p.take(), name)
    }
case "store":
    for c in [Store.header, Store.search] where a.count < 4 || a.contains(c.name) { save(Store.shot(c, arg(2, 1)).take(), c.name) }
case "touch":
    var least: [String: (gap: Double, t: Double)] = [:], floor = 0.0
    for f in 0..<Int(Opening.seconds * 60) {
        let t = Double(f) / 60, s = Touch.opening(t); floor = min(floor, s.floor)
        for q in s.pairs where q.gap < least[q.pair]?.gap ?? .infinity { least[q.pair] = (q.gap, t) }
    }
    print(String(format: "lowest point %.2f mm", floor))
    for (k, v) in least.sorted(by: { $0.value.gap < $1.value.gap }) { print(k, v.gap < 0 ? "CUTS" : String(format: "%.1f mm", v.gap), String(format: "at %.2f s", v.t)) }
    for c in [Store.header, Store.search] { for q in Store.gaps(c) where q.gap < 60 { print(c.name + ":", q.pair, q.gap < 0 ? "CUTS" : String(format: "%.1f mm", q.gap)) } }
    for q in Touch.pairs(Still.paid) { print("offer:", q.pair, q.gap < 0 ? "CUTS" : String(format: "%.1f mm", q.gap)) }
case "files":
    for i in Catalog.all where a.contains(i.id.rawValue) {
        let p = Drafter.build(i.start), art = Art(.sky, .hearts, .white)
        let url = { (n: String) in URL(fileURLWithPath: "\(dir)/\(i.id)-\(n)") }
        try! Files.pdf(Printer.plan(p, PageOptions()), title: "\(i.id)").write(to: url("inside.pdf"))
        try! Files.pdf(Printer.plan(p, PageOptions(outside: true, art: art)), title: "\(i.id)").write(to: url("art.pdf"))
        try! Files.svg(p).write(to: url("cut.svg"), atomically: true, encoding: .utf8)
        try! Files.dxf(p).write(to: url("cut.dxf"), atomically: true, encoding: .utf8)
    }
case "pages":
    // for tools/pages.py: every box as it is printed, on small sheets and on one large sheet, and the cutting file to compare
    DispatchQueue.concurrentPerform(iterations: Catalog.all.count) { n in
        let i = Catalog.all[n], p = Drafter.build(i.start), name = "\(dir)/\(i.id.rawValue)"
        var small = PageOptions(), large = PageOptions(); small.sheet = .a4; large.sheet = .a1
        try! Files.pdf(Printer.plan(p, small), title: "\(i.id)").write(to: URL(fileURLWithPath: name + "-a4.pdf"))
        try! Files.pdf(Printer.plan(p, large), title: "\(i.id)").write(to: URL(fileURLWithPath: name + "-a1.pdf"))
        try! Files.svg(p).write(toFile: name + ".svg", atomically: false, encoding: .utf8)
    }
case "prints":
    // for tools/hands.py: every box in its first, its smallest, its largest and one more size, as the printer gives it, and the cutting file to compare
    var jobs: [(StyleInfo, String, BoxSpec)] = []
    for i in Catalog.all {
        let all = Bench.sizes(i).map { ($0, Rig(Drafter.build($0)).pieces.reduce(0.0) { $0 + $1.bounds.w * $1.bounds.h }) }.sorted { $0.1 < $1.1 }.map(\.0)
        jobs += [(i, "start", i.start), (i, "small", all[0]), (i, "large", all[all.count - 1]), (i, "middle", all[all.count / 2])]
        if !i.bare.isEmpty { var open = i.start; open.lid = 0; jobs.append((i, "open", open)) }
    }
    DispatchQueue.concurrentPerform(iterations: jobs.count) { n in
        let (i, k, spec) = jobs[n], p = Drafter.build(spec), name = "\(dir)/\(i.id.rawValue)-\(k)"
        var a4 = PageOptions(), letter = PageOptions(); a4.sheet = .a4; letter.sheet = .letter; letter.outside = true
        try! Files.pdf(Printer.plan(p, a4), title: "\(i.id)").write(to: URL(fileURLWithPath: name + "-inside.pdf"))
        try! Files.pdf(Printer.plan(p, letter), title: "\(i.id)").write(to: URL(fileURLWithPath: name + "-outside.pdf"))
        try! Files.svg(p).write(toFile: name + ".svg", atomically: false, encoding: .utf8)
    }
case "speed":
    func ms(_ n: Int, _ f: (Int) -> Void) -> Double { let t = Date(); for i in 0..<n { f(i) }; return Date().timeIntervalSince(t) / Double(n) * 1000 }
    _ = Photo([prop(.gift, 1)], w: 50, h: 50).take()
    for i in Catalog.all {
        let q = prop(i.id, 1)
        let draft = ms(5) { _ in _ = Rig(Drafter.build(i.start)) }, ink = ms(3) { _ in _ = Print(q.rig, q.art) }
        func shot(_ k: Double, _ fine: Bool) -> (Int) -> Void { { n in var r = q; r.fold = Double(n) / 5; var p = Photo([r], w: Int(393 * k), h: Int(437 * k), room: Box2(V2(0, 90 * k), V2(393 * k, 340 * k))); p.ground = .mat(cell: 10); p.fine = fine; _ = p.take() } }
        print(i.id, String(format: "draft %.1f, pattern %.1f, moving at 1 %.1f, at 1.5 %.1f, still at 3 %.0f ms", draft, ink, ms(5, shot(1, false)), ms(5, shot(1.5, false)), ms(2, shot(3, true))))
    }
default: print("sheet, steps, dump, photo, fits, icon, film, plates, touch, files or speed")
}
