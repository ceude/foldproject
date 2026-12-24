import Foundation
import FoldCore

// Looks at the engine without a phone: swift run -c release foldtool <what> <folder> ...
//   sheet  <folder> [style...]                                  every box in six stages of folding
//   photo  <folder> style width zoom yaw pitch fold ground      one box; ground is mat, clear or a colour
//   still  <folder> name width height top bottom yaw pitch colour margin
//   files  <folder> style...                                    the PDF, SVG and DXF files
//   speed                                                       how long everything takes
let a = Array(CommandLine.arguments.dropFirst()), what = a.first ?? "", dir = a.count > 1 ? a[1] : "."
let shop: [StyleID: Art] = [.gift: Art(.blush, .dots, .white), .drawer: Art(.navy, .stars, .cream), .pillow: Art(.white, .stripes, .rose), .bag: Art(.mint, .hearts, .white), .hex: Art(.lilac, .terrazzo, .cream), .round: Art(.sun, .waves, .white),
    .tuck: Art(.cream, .terrazzo, .sage), .tray: Art(.sage, .dots, .cream), .card: Art(.sky, .gingham, .white), .pyramid: Art(.rose, .stars, .white), .slice: Art(.white, .gingham, .rose), .explosion: Art(.black, .hearts, .rose), .popcorn: Art(.white, .stripes, .rose), .cone: Art(.sun, .dots, .rose)]
func arg(_ i: Int, _ d: Double) -> Double { a.count > i ? Double(a[i]) ?? d : d }
func save(_ r: Raster, _ name: String) { // a plain bitmap
    var d = Data("BM".utf8)
    func u32(_ v: Int) { withUnsafeBytes(of: UInt32(truncatingIfNeeded: v).littleEndian) { d.append(contentsOf: $0) } }
    for v in [54 + r.px.count, 0, 54, 40, r.w, -r.h, 1 | 32 << 16, 0, r.px.count, 2835, 2835, 0, 0] { u32(v) }
    var px = r.px; for i in stride(from: 0, to: px.count, by: 4) { px.swapAt(i, i + 2) }
    try! (d + px).write(to: URL(fileURLWithPath: "\(dir)/\(name).bmp"))
}
func ground(_ s: String) -> Ground { s == "clear" ? .clear : UInt32(s, radix: 16).map { .sheet(RGB($0)) } ?? .mat(cell: 10) }
func prop(_ id: StyleID, _ fold: Double) -> Prop { let i = Catalog.info(id), r = Rig(Drafter.build(i.start)), art = shop[id] ?? Art(.kraft); return Prop(r, art, i.start.stock, fold: fold, print: Print(r, art)) }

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
case "photo":
    let id = StyleID(rawValue: a[2])!, info = Catalog.info(id), n = Int(arg(3, 900))
    var p = Photo([prop(id, arg(7, info.show))], w: n, h: n * 9 / 10)
    p.camera = Camera(yaw: arg(5, info.yaw), pitch: arg(6, 28), zoom: arg(4, 1)); p.ground = ground(a.count > 8 ? a[8] : "mat")
    save(p.take(), id.rawValue)
case "still":
    let w = arg(3, 1024), h = arg(4, 1024), what = ["window": Still.window, "paid": Still.paid, "icon": Still.icon][a[2]]!
    var p = Photo(what, w: Int(w), h: Int(h), room: Box2(V2(0, arg(5, 0)), V2(w, h - arg(6, 0))))
    p.camera = Camera(yaw: arg(7, 18), pitch: arg(8, 17)); p.ground = ground(a.count > 9 ? a[9] : "1B5A50"); p.margin = arg(10, 0.03)
    save(p.take(), a[2])
case "files":
    for i in Catalog.all where a.contains(i.id.rawValue) {
        let p = Drafter.build(i.start), art = Art(.sky, .hearts, .white)
        let url = { (n: String) in URL(fileURLWithPath: "\(dir)/\(i.id)-\(n)") }
        try! Files.pdf(Printer.plan(p, PageOptions()), title: "\(i.id)").write(to: url("inside.pdf"))
        try! Files.pdf(Printer.plan(p, PageOptions(outside: true, art: art)), title: "\(i.id)").write(to: url("art.pdf"))
        try! Files.svg(p).write(to: url("cut.svg"), atomically: true, encoding: .utf8)
        try! Files.dxf(p).write(to: url("cut.dxf"), atomically: true, encoding: .utf8)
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
default: print("sheet, photo, still, files or speed")
}
