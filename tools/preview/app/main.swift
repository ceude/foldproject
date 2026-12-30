import SwiftUI

// swift run preview <folder with fonts> <folder with symbols> <words.json> <out folder> [language]
let a = CommandLine.arguments
nonisolated(unsafe) let _names: [String: String] = ["gearshape": "settings", "lock.fill": "lock-solid", "bookmark": "bookmark", "bookmark.fill": "bookmark", "play.fill": "play", "list.number": "list-ordered", "xmark": "x", "minus": "minus", "plus": "plus", "checkmark": "check", "chevron.left": "chevron-left", "chevron.down": "chevron-down", "arrow.clockwise": "rotate-cw", "envelope": "mail", "hand.raised": "hand", "doc.text": "file-text"]
// the pictures can be shared out: PART=0 PARTS=4
let shard = Int(ProcessInfo.processInfo.environment["PART"] ?? "0")!, shards = Int(ProcessInfo.processInfo.environment["PARTS"] ?? "1")!
nonisolated(unsafe) var shotCount = -1
let langs = a.count > 5 ? a[5].split(separator: ",").map(String.init) : ["en"]
let words = try! JSONSerialization.jsonObject(with: Data(contentsOf: URL(fileURLWithPath: a[3]))) as! [String: [String: String]]

@MainActor struct Shot { var library = Library(), shop = Shop(), phone = Phone.phone, scroll: CGFloat = 0
    /// Draws the view, pressing the named buttons one after the other.
    func take<V: View>(_ name: String, _ v: V, press: [String] = [], dark: Bool = true) {
        shotCount += 1; if shotCount % shards != shard { return }
        Memory.forget()
        let root = v.environment(library).environment(shop)
        var r = phone.shoot(root, scroll: scroll, dark: dark)
        for p in press {
            guard let t = r.out.taps.first(where: { $0.name == p }) ?? r.out.taps.last(where: { $0.name.contains(p) }) else { print("\(name): no button \(p) in \(r.out.taps.map(\.name))"); return }
            t.act(); r = phone.shoot(root, scroll: scroll, dark: dark)
        }
        for t in r.out.tight { print("\(name): \(t)") }
        for t in r.out.taps where t.rect.height < 40 || t.rect.width < 40 { print("\(name): small target \(t.name) \(t.rect.size)") }
        let faces = Type.used.sorted().map { "@font-face{font-family:'\($0)';src:url('file://\(Type.folder)/\($0).ttf')}" }.joined()
        try! "<!doctype html><meta charset=utf-8><style>body{margin:0}text{font-kerning:none;font-variant-ligatures:none}\(faces)</style>\(r.svg)".write(toFile: "\(a[4])/\(name).html", atomically: true, encoding: .utf8)
    }
}
@MainActor func shots(_ lang: String) {
    Words.all = words.mapValues { $0[lang] ?? $0["en"] ?? "?" }
    let pre = lang == "en" ? "" : lang + "-"
    for k in ["boxes", "unit", "sheet"] { UserDefaults.standard.removeObject(forKey: k) }
    var s = Shot(); s.library.unit = .mm; s.library.sheet = .a4
    s.take(pre + "home", HomeView())
    s.scroll = 760; s.take(pre + "home2", HomeView())
    s.scroll = 1400; s.take(pre + "home3", HomeView())
    s.scroll = 2150; s.take(pre + "home4", HomeView())
    s.scroll = 2850; s.take(pre + "home5", HomeView())
    for (n, k, y) in [("home-shape", "shelf.shape", 1150.0), ("home-letters", "shelf.letters", 1850), ("home-letters2", "shelf.letters", 2400), ("home-numbers", "shelf.numbers", 3700)] {
        s.scroll = y; s.take(pre + n, HomeView(), press: [loc(k)])
    }
    // a shelf opened
    s.scroll = 626; s.take(pre + "home-open", HomeView(), press: [loc("shelf.gift")]); s.scroll = 1300; s.take(pre + "home-open2", HomeView(), press: [loc("shelf.gift")]); s.scroll = 0
    s.take(pre + "studio", HomeView(), press: [loc("style.gift")])
    s.take(pre + "studio-round", HomeView(), press: [loc("shelf.gift"), loc("style.round"), loc("tab.look")])
    s.take(pre + "studio-flat", HomeView(), press: [loc("style.mailer"), loc("tab.stock"), loc("studio.flat")])
    var open = Catalog.fresh(.letterA); open.spec.lid = 0
    s.take(pre + "letter", StudioView(Catalog.fresh(.letterA)), press: [loc("dim.lid")]); s.take(pre + "letter-open", StudioView(open))
    s.take(pre + "divider", StudioView(Project(spec: Catalog.info(.divider).start, art: Art(.rose, .dots, .white))), press: [loc("tab.look")])
    s.take(pre + "studio-net", HomeView(), press: [loc("style.gift"), loc("studio.flat")])
    s.take(pre + "studio-unfold", HomeView(), press: [loc("style.mailer"), loc("studio.unfold")])
    s.take(pre + "cut-locked", HomeView(), press: [loc("style.mailer"), loc("studio.export"), loc("export.cut")])
    s.take(pre + "studio-card", HomeView(), press: [loc("fit.poker")])
    s.take(pre + "print", HomeView(), press: [loc("style.gift"), loc("studio.export")])
    s.take(pre + "print-colour", HomeView(), press: [loc("style.gift"), loc("studio.export"), "toggle"])
    s.take(pre + "print-locked", HomeView(), press: [loc("style.mailer"), loc("studio.export")])
    s.take(pre + "pay", HomeView(), press: [loc("style.mailer"), loc("studio.export"), loc("export.unlock")])
    s.take(pre + "settings", HomeView(), press: [loc("settings.title")])
    s.shop.unlocked = true
    s.take(pre + "cut", HomeView(), press: [loc("style.tuck"), loc("studio.export"), loc("export.cut")])
    s.take(pre + "along2", HomeView(), press: [loc("style.mailer"), loc("along.title"), loc("along.next"), loc("along.next")])
    s.take(pre + "along", HomeView(), press: [loc("style.gift"), loc("along.title"), loc("along.next"), loc("along.next")])
    // the longest texts of the instructions
    s.take(pre + "along-tuck", HomeView(), press: [loc("style.tuck"), loc("along.title"), loc("along.next"), loc("along.next")])
    s.take(pre + "along-wrap", HomeView(), press: [loc("style.bag"), loc("along.title"), loc("along.next"), loc("along.next")])
    s.take(pre + "along-round", HomeView(), press: [loc("shelf.gift"), loc("style.round"), loc("along.title"), loc("along.next")])
    for (box, steps) in [("chest", 2), ("takeout", 3), ("lantern", 1), ("shoulder", 1), ("milk", 3)] {
        let i = Catalog.all.first { $0.id.rawValue == box }!
        s.take(pre + "along-" + box, HomeView(), press: [loc("shelf." + i.shelf.rawValue), loc("style." + box), loc("along.title")] + [String](repeating: loc("along.next"), count: steps))
    }
    s.library.boxes = [Project(spec: Fits.all[0].spec, art: Art(.navy, .stars, .sun)), Project(spec: Catalog.info(.round).start, art: Art(.rose, .dots, .white)), Catalog.fresh(.pyramid)]
    s.take(pre + "home-mine", HomeView()); s.scroll = 560
    s.library.boxes = (0..<100).map { Catalog.fresh(Catalog.all[$0 * 7 % Catalog.all.count].id) }
    s.take(pre + "home-kept", HomeView()); s.take(pre + "home-kept-open", HomeView(), press: [loc("home.mine")]); s.scroll = 0
    if lang == "en" {
        s.library.unit = .inch; s.take("inch", HomeView(), press: [loc("style.gift")]); s.take("counts", HomeView(), press: [loc("style.divider"), loc("dim.cols")]); s.library.unit = .mm
        // the picture of all the boxes in the App Store, as appstore.yml takes it
        s.library.boxes = []; s.phone = .max; s.scroll = 775; s.take("max-shelf", HomeView(), press: [loc("shelf.shape")]); s.scroll = 1920; s.take("max-letters", HomeView(), press: [loc("shelf.letters")]); s.phone = .pad; s.scroll = 664; s.take("pad-shelf", HomeView()); s.scroll = 3500; s.take("pad-letters2", HomeView()); s.scroll = 0
        s.phone = .se; s.take("se-home", HomeView()); s.take("se-studio", HomeView(), press: [loc("style.gift")]); s.take("se-along", HomeView(), press: [loc("style.tuck"), loc("along.title"), loc("along.next"), loc("along.next")]); s.take("se-print", HomeView(), press: [loc("style.gift"), loc("studio.export")]); s.shop.unlocked = false; s.take("se-pay", HomeView(), press: [loc("style.mailer"), loc("studio.export"), loc("export.unlock")]); s.shop.unlocked = true
        s.phone = .pad; s.take("pad-home", HomeView()); s.scroll = 900; s.take("pad-home2", HomeView()); s.scroll = 1900; s.take("pad-home3", HomeView()); s.scroll = 2300; s.take("pad-letters", HomeView(), press: [loc("shelf.letters")]); s.scroll = 700; s.take("pad-shapes", HomeView(), press: [loc("shelf.shape")]); s.phone = .se; s.scroll = 1850; s.take("se-letters", HomeView(), press: [loc("shelf.letters")]); s.phone = .pad; s.scroll = 0; s.take("pad-studio", HomeView(), press: [loc("style.hex"), loc("tab.look")]); s.take("pad-print", HomeView(), press: [loc("style.gift"), loc("studio.export")])
    }
}
/// For the film: the page of the gift box while its three sizes are typed in, picture by picture (tools/reel.py).
@MainActor func typing(_ n: Int) {
    Words.all = words.mapValues { $0["en"] ?? "?" }
    for k in ["boxes", "unit", "sheet"] { UserDefaults.standard.removeObject(forKey: k) }
    let s = Shot(); s.library.unit = .inch
    for i in 0..<n {
        let t = Double(i) / Double(n - 1) * 3, from = [4.75, 3.5, 1.75], to = [3.25, 2.25, 1.0], on = min(2, Int(t))
        let v: [Double] = (0..<3).map { k in let u = min(1, max(0, (t - Double(k)) / 0.8)), e = u * u * (3 - 2 * u); return ((from[k] + (to[k] - from[k]) * e) * 16).rounded() / 16 * 25.4 }
        s.take(String(format: "typing-%02d", i), StudioView(Project(spec: BoxSpec(.gift, v[0], v[1], v[2], lid: 15), art: Art(.sun))), press: on == 0 ? [] : [loc(on == 1 ? "dim.d" : "dim.h")])
    }
}
/// For the films with a story: a box is chosen, measured and coloured (tools/reel.py).
@MainActor func story() {
    Words.all = words.mapValues { $0["en"] ?? "?" }
    for k in ["boxes", "unit", "sheet"] { UserDefaults.standard.removeObject(forKey: k) }
    let s = Shot(); s.library.unit = .inch; s.shop.unlocked = true
    let explosion = BoxSpec(.explosion, 101.6, 0, 101.6, lid: 28), round = Limits.fix(BoxSpec(.round, 76.2, 0, 88.9, lid: 30))
    for (n, a) in [Art(.white, .none, .rose), Art(.black, .none, .rose), Art(.black, .hearts, .rose)].enumerated() { s.take("gift-\(n)", StudioView(Project(spec: explosion, art: a)), press: [loc("tab.look")]) }
    for (n, a) in [Art(.white), Art(.sun), Art(.sun, .hearts, .white)].enumerated() { s.take("order-\(n + 9)", StudioView(Project(spec: round, art: a)), press: [loc("tab.look")]) }
    for i in 0..<9 { // the size is dragged to the one of the candle
        let u = Double(i) / 8, e = u * u * (3 - 2 * u), w = ((4.5 - 1.5 * e) * 16).rounded() / 16 * 25.4
        s.take("order-\(i)", StudioView(Project(spec: Limits.fix(BoxSpec(.round, w, 0, 88.9, lid: 30)), art: Art(.white))))
    }
}
/// The page of every box, its materials, and the longest instructions on the smallest phone: preview … all:de
@MainActor func everyBox(_ lang: String) {
    Words.all = words.mapValues { $0[lang] ?? "?" }
    for k in ["boxes", "unit", "sheet"] { UserDefaults.standard.removeObject(forKey: k) }
    var s = Shot(); s.library.unit = .mm; s.library.sheet = .a4; s.shop.unlocked = true
    for i in Catalog.all { s.take("all-\(lang)-\(i.id.rawValue)", StudioView(Catalog.fresh(i.id))) }
    s.phone = .se
    for i in Catalog.all { s.take("all-\(lang)-\(i.id.rawValue)-stock", StudioView(Catalog.fresh(i.id)), press: [loc("tab.stock")]) }
    for (b, n) in [("milk", 3), ("chest", 2), ("lantern", 1), ("shoulder", 1)] {
        s.take("all-\(lang)-\(b)-steps", StudioView(Catalog.fresh(StyleID(rawValue: b)!)), press: [loc("along.title")] + [String](repeating: loc("along.next"), count: n))
    }
}
/// Every page of the instructions of every box, one after the other, as somebody sees them who folds along: preview … walk:tr or walk:tr:gift,bag
@MainActor func walk(_ what: String) {
    let part = what.split(separator: ":").map(String.init), lang = part[0], only = part.count > 1 ? part[1].split(separator: ",").map(String.init) : []
    Words.all = words.mapValues { $0[lang] ?? "?" }
    for k in ["boxes", "unit", "sheet"] { UserDefaults.standard.removeObject(forKey: k) }
    let s = Shot(); s.library.unit = .mm; s.library.sheet = .a4; s.shop.unlocked = true
    for i in Catalog.all where only.isEmpty || only.contains(i.id.rawValue) { for n in i.steps(i.start).indices {
        s.take("walk-\(i.id.rawValue)-\(n)", FoldAlongView(bench: Bench(Catalog.fresh(i.id)), step: n))
    } }
}
MainActor.assumeIsolated {
    Type.folder = a[1]; Type.symbols = a[2]; Image.names = _names
    if langs == ["typing"] { typing(54) } else if langs == ["story"] { story() } else if a.count > 5, a[5].hasPrefix("walk:") { walk(String(a[5].dropFirst(5))) } else if a.count > 5, a[5].hasPrefix("all:") { everyBox(String(a[5].dropFirst(4))) } else { for l in langs { shots(l) } }
    if !Words.missing.isEmpty { print("no words for: \(Words.missing.sorted())") }
}
