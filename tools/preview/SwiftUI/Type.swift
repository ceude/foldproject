// Measures and breaks text with the numbers in the font files.
final class Face {
    let up: CGFloat, down: CGFloat; private var wide: [CGFloat] = [], groups: [(UInt32, UInt32, UInt32)] = [], map4: [UInt16: UInt16] = [:]
    init?(_ path: String) {
        guard let d = FileManager.default.contents(atPath: path) else { return nil }
        let b = [UInt8](d)
        func u16(_ i: Int) -> Int { Int(b[i]) << 8 | Int(b[i + 1]) }
        func s16(_ i: Int) -> Int { let v = u16(i); return v > 32767 ? v - 65536 : v }
        func u32(_ i: Int) -> Int { u16(i) << 16 | u16(i + 2) }
        var t: [String: Int] = [:]
        for i in 0..<u16(4) { let o = 12 + i * 16; t[String(decoding: b[o..<o + 4], as: UTF8.self)] = u32(o + 8) }
        guard let head = t["head"], let hhea = t["hhea"], let hmtx = t["hmtx"], let cmap = t["cmap"], let maxp = t["maxp"] else { return nil }
        let em = CGFloat(u16(head + 18)); up = CGFloat(s16(hhea + 4)) / em; down = -CGFloat(s16(hhea + 6)) / em
        let n = u16(hhea + 34)
        for g in 0..<u16(maxp + 4) { wide.append(g < n ? CGFloat(u16(hmtx + g * 4)) / em : wide[n - 1]) }
        for i in 0..<u16(cmap + 2) {
            let o = cmap + u32(cmap + 4 + i * 8 + 4)
            if u16(o) == 12 { groups = (0..<u32(o + 12)).map { let g = o + 16 + $0 * 12; return (UInt32(u32(g)), UInt32(u32(g + 4)), UInt32(u32(g + 8))) } }
            if u16(o) == 4, map4.isEmpty {
                let k = u16(o + 6) / 2
                for s in 0..<k {
                    let end = u16(o + 14 + s * 2), start = u16(o + 16 + k * 2 + s * 2), delta = u16(o + 16 + k * 4 + s * 2), ro = o + 16 + k * 6 + s * 2, r = u16(ro)
                    if start > end || start == 0xFFFF { continue }
                    for c in start...end { let g = r == 0 ? (c + delta) & 0xFFFF : { let v = u16(ro + r + (c - start) * 2); return v == 0 ? 0 : (v + delta) & 0xFFFF }(); if g > 0 { map4[UInt16(c)] = UInt16(g) } }
                }
            }
        }
    }
    func width(_ c: UnicodeScalar) -> CGFloat? {
        if c.value < 0x10000, let g = map4[UInt16(c.value)] { return wide[Int(g)] }
        for g in groups where c.value >= g.0 && c.value <= g.1 { return wide[Int(g.2 + c.value - g.0)] }
        return nil
    }
}
@MainActor public enum Type {
    public static var folder = "."
    /// Where the pictures of the symbols are.
    public static var symbols = "."
    static var faces: [String: Face?] = [:]
    public static var used: Set<String> = []
    static func file(_ f: Font) -> String {
        if let n = f.name { return n }
        return "Inter-" + (f.w.rawValue >= 700 ? "Bold" : f.w == .semibold ? "SemiBold" : f.w == .medium ? "Medium" : "Regular")
    }
    static func face(_ n: String) -> Face? { if let f = faces[n] { return f }; let f = Face("\(folder)/\(n).ttf"); if f == nil { print("missing font \(n)") }; faces[n] = f; used.insert(n); return f }
    static func width(_ s: String, _ f: Font, _ kern: CGFloat) -> CGFloat {
        let a = face(file(f)); var w: CGFloat = 0
        for c in s.unicodeScalars {
            if f.mono, c.value >= 48, c.value <= 57, let z = a?.width("0") { w += z; continue }
            w += a?.width(c) ?? face("NotoJP")?.width(c) ?? face("NotoKR")?.width(c) ?? 0.5
        }
        return w * f.size + kern * CGFloat(s.count)
    }
    static func high(_ f: Font) -> (up: CGFloat, down: CGFloat) { if f.name == nil { return (f.size * 0.952, f.size * 0.242) }; let a = face(file(f)); return ((a?.up ?? 1) * f.size, (a?.down ?? 0.2) * f.size) }
    static func lines(_ s: String, _ f: Font, _ kern: CGFloat, _ w: CGFloat, _ most: Int?) -> [String] {
        var out: [String] = []
        for para in s.components(separatedBy: "\n") {
            var line = "", words: [String] = [], word = ""
            for c in para { // a word with its spaces, or one character of a script without spaces
                let cjk = c.unicodeScalars.first!.value > 0x2E80 && !(0xAC00...0xD7A3).contains(c.unicodeScalars.first!.value)
                if cjk { if !word.isEmpty { words.append(word); word = "" }; if "、。！？）」".contains(c), !words.isEmpty { words[words.count - 1].append(c) } else { words.append(String(c)) } }
                else { word.append(c); if c == " " || c == "-" || c == "/" { words.append(word); word = "" } }
            }
            if !word.isEmpty { words.append(word) }
            for x in words {
                let t = line + x
                if width(t.trimmingCharacters(in: .whitespaces), f, kern) > w + 0.01, !line.isEmpty { out.append(line.trimmingCharacters(in: .whitespaces)); line = x } else { line = t }
            }
            out.append(line.trimmingCharacters(in: .whitespaces))
        }
        if let most, out.count > most {
            var last: String = Array(out[(most - 1)...]).joined(separator: " ")
            while !last.isEmpty, width(last + "…", f, kern) > w { last.removeLast() }
            out = Array(out[..<(most - 1)]) + [last.trimmingCharacters(in: .whitespaces) + "…"]
        }
        if out.count == 1, width(out[0], f, kern) > w + 0.5 { var l = out[0]; while !l.isEmpty, width(l + "…", f, kern) > w { l.removeLast() }; out = [l + "…"] }
        return out
    }
}
