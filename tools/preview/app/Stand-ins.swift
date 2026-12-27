import SwiftUI

// What the phone does with UIKit and StoreKit, for the preview.
@MainActor enum Words { static var all: [String: String] = [:]; static var missing: Set<String> = [] }
func loc(_ key: String, _ args: String...) -> String { MainActor.assumeIsolated { if Words.all[key] == nil { Words.missing.insert(key) }; return fill(Words.all[key] ?? key, args) } }
@MainActor enum Haptic { static func tick() {}; static func done() {} }
@MainActor enum Device { static let version = "1.0"; static func awake(_ on: Bool) {}; static func print(_ u: URL, _ n: String, _ s: Sheet) { Swift.print("PRINT \(u.lastPathComponent) \(s)") } }
enum Preview { static let on = true }
@MainActor var album = 0
extension Image {
    /// Puts the picture into a file next to the page. The same picture is only written once.
    init(raster r: Raster) {
        var h: UInt64 = 14695981039346656037
        r.px.withUnsafeBytes { p in for i in stride(from: 0, to: p.count - 7, by: 8) { h = (h ^ p.loadUnaligned(fromByteOffset: i, as: UInt64.self)) &* 1099511628211; h ^= h >> 29 } }
        let path = CommandLine.arguments[4] + "/img/\(String(h, radix: 16)).bmp"
        if !FileManager.default.fileExists(atPath: path) {
            var d = Data()
            func u32(_ v: Int) { withUnsafeBytes(of: UInt32(truncatingIfNeeded: v).littleEndian) { d.append(contentsOf: $0) } }
            func u16(_ v: Int) { withUnsafeBytes(of: UInt16(v).littleEndian) { d.append(contentsOf: $0) } }
            // the long header, because only that one knows about opacity
            d.append(contentsOf: [0x42, 0x4D]); u32(122 + r.px.count); u32(0); u32(122)
            u32(108); u32(r.w); u32(-r.h); u16(1); u16(32); u32(3); u32(r.px.count); u32(2835); u32(2835); u32(0); u32(0)
            u32(0xFF); u32(0xFF00); u32(0xFF0000); u32(0xFF000000); u32(0x73524742); for _ in 0..<12 { u32(0) }
            var px = r.px; for i in stride(from: 0, to: px.count, by: 4) where px[i + 3] < 255 && px[i + 3] > 0 { let k = 255 / Double(px[i + 3]); for j in 0..<3 { px[i + j] = UInt8(min(255, Double(px[i + j]) * k)) } }
            d.append(contentsOf: px)
            try! d.write(to: URL(fileURLWithPath: path), options: .atomic)
        }
        self.init(file: path)
    }
}
struct ShareSheet: View { var file: SharedFile; var body: some View { Text(file.url.lastPathComponent) } }
@MainActor @Observable final class Shop {
    var unlocked = false; var busy = false; var note: String?; var price: String? = "8,99 €"
    func can(_ s: StyleID) -> Bool { unlocked || Catalog.info(s).free }
    func thank() {}; func load() async {}; func buy() async {}; func restore() async {}
}
/// The finished pictures straight from the folder of the app.
@MainActor enum Album { static func warm() {}; static func picture(_ n: String) -> Image { Image(file: FileManager.default.currentDirectoryPath + "/Foldsmith/Pictures/\(n).webp") } }
struct Drape<C: View>: View {
    var open: Bool, peek: CGFloat
    @ViewBuilder var content: C
    var body: some View { if open { content } else { Color.clear.frame(height: peek).overlay(alignment: .top) { content.fixedSize(horizontal: false, vertical: true) }.clipped() } }
}
struct FilmView: View { var name: String, speed: Double, rolling: Bool; var ready: () -> Void; var body: some View { Color.clear } }
@MainActor final class Posts { var high: CGFloat = 0; func raise(_ s: Shelf?, calm: Bool) {} }
struct Post: View { var posts: Posts, shelf: Shelf?; var body: some View { Color.clear } }
struct Glide: View { var mark: Int, first: Int, last: Int, pitch: CGFloat, moved: (Double) -> Void, picked: (Int) -> Void; var body: some View { Color.clear } }
