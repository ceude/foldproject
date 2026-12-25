import Foundation

public enum StyleID: String, CaseIterable, Codable, Sendable {
    case tray, gift, tuck, card, drawer, pillow, mailer, bag, envelope, hex, pyramid, slice, round, explosion, cone, popcorn, divider
}

public enum Window: String, CaseIterable, Codable, Sendable { case none, round, square, heart }

/// What the box is made of. The thickness goes into every measure of the template.
public enum Stock: String, CaseIterable, Codable, Sendable {
    case paper, card, kraft, board, eflute, bflute
    public var mm: Double {
        switch self { case .paper: 0.15; case .card: 0.3; case .kraft: 0.4; case .board: 1; case .eflute: 1.6; case .bflute: 3 }
    }
    /// How thick it is drawn: thin card would vanish, so it is a little thicker than it is.
    public var drawn: Double { max(0.42, mm * 1.05) }
    /// How far the end of a wall folded by hand may be off, in millimetres. More would push it through the wall next to it.
    public var hand: Double { 0.1 }
}

/// A size field of a style. The names are looked up as "dim.<name>".
public enum Dim: String, CaseIterable, Codable, Sendable { case w, d, h, lid, count, count2 }

public struct BoxSpec: Codable, Hashable, Sendable {
    public var style: StyleID
    /// Everything is the room inside, in millimetres.
    public var w: Double, d: Double, h: Double
    public var lid: Double = 0
    public var count: Int = 6
    public var count2: Int = 3
    public var stock: Stock = .card
    public var notch = false
    public var window: Window = .none
    public init(_ style: StyleID, _ w: Double, _ d: Double, _ h: Double, lid: Double = 0, count: Int = 6, count2: Int = 3, stock: Stock = .card, notch: Bool = false) {
        self.style = style; self.w = w; self.d = d; self.h = h; self.lid = lid; self.count = count; self.count2 = count2; self.stock = stock; self.notch = notch
    }
    public subscript(_ k: Dim) -> Double {
        get { switch k { case .w: w; case .d: d; case .h: h; case .lid: lid; case .count: Double(count); case .count2: Double(count2) } }
        set {
            switch k { case .w: w = newValue; case .d: d = newValue; case .h: h = newValue; case .lid: lid = newValue
            case .count: count = Int(newValue.rounded()); case .count2: count2 = Int(newValue.rounded()) }
        }
    }
}

public struct Step: Hashable, Sendable {
    /// Looked up as "step.<key>".
    public var key: String
    /// How far the box is folded when the step is done.
    public var until: Double
    public init(_ key: String, _ until: Double) { self.key = key; self.until = until }
}

public enum Shelf: String, CaseIterable, Sendable { case gift, shop, party, paper }

public struct StyleInfo: Sendable {
    public var id: StyleID
    public var free: Bool
    public var shelf: Shelf
    public var start: BoxSpec
    /// The fields in order. The text key may differ from the field: a cone has a lower and an upper width.
    public var dims: [(field: Dim, name: String, range: ClosedRange<Double>)]
    public var windows: Bool = false
    public var notches: Bool = false
    public var steps: [Step]
    /// How the picture on the first page shows it.
    public var show: Double = 1
    public var yaw: Double = 32
    /// How far it stays folded as long as it is not paid for. A flat template can be traced from a picture of the screen, a half folded one can't.
    public var peek: Double = 0
}

public enum Catalog {
    public static func info(_ id: StyleID) -> StyleInfo { all.first { $0.id == id }! }

    public static let all: [StyleInfo] = [
        StyleInfo(id: .gift, free: true, shelf: .gift, start: BoxSpec(.gift, 120, 90, 45, lid: 28),
                  dims: [(.w, "w", 20...400), (.d, "d", 20...400), (.h, "h", 10...250), (.lid, "lid", 8...250)],
                  steps: [Step("cut", 0), Step("frontback", 0.35), Step("tabs", 0.6), Step("lid", 1)], show: 0.83),
        StyleInfo(id: .drawer, free: false, shelf: .gift, start: BoxSpec(.drawer, 80, 110, 30),
                  dims: [(.w, "w", 20...300), (.d, "len", 20...350), (.h, "h", 8...150)], notches: true,
                  steps: [Step("cut", 0), Step("frontback", 0.3), Step("tabs", 0.5), Step("sleeve", 0.74), Step("slide", 1)], yaw: 34, peek: 0.6),
        StyleInfo(id: .bag, free: false, shelf: .gift, start: BoxSpec(.bag, 120, 60, 150, stock: .paper),
                  dims: [(.w, "w", 40...350), (.d, "d", 20...180), (.h, "h", 50...400)],
                  steps: [Step("cut", 0), Step("hem", 0.16), Step("wrap", 0.45), Step("bottomglue", 0.78), Step("handles", 1)], yaw: 34, peek: 0.3),
        StyleInfo(id: .hex, free: false, shelf: .gift, start: BoxSpec(.hex, 100, 0, 45, lid: 24, count: 6),
                  dims: [(.w, "across", 30...300), (.h, "h", 10...200), (.lid, "lid", 8...200), (.count, "sides", 3...12)],
                  steps: [Step("cut", 0), Step("walls", 0.34), Step("tabs", 0.6), Step("lid", 1)], show: 0.83, peek: 0.28),
        StyleInfo(id: .round, free: false, shelf: .gift, start: BoxSpec(.round, 90, 0, 60, lid: 24),
                  dims: [(.w, "diameter", 30...250), (.h, "h", 12...250), (.lid, "lid", 10...200)],
                  steps: [Step("cut", 0), Step("roll", 0.37), Step("teeth", 0.49), Step("discs", 0.71), Step("lid", 1)], show: 0.87, peek: 0.22),
        StyleInfo(id: .pillow, free: false, shelf: .gift, start: BoxSpec(.pillow, 80, 28, 130),
                  dims: [(.w, "w", 30...250), (.h, "len", 40...350), (.d, "thick", 8...100)],
                  steps: [Step("cut", 0), Step("bend", 0.55), Step("glueside", 0.68), Step("ends", 1)], yaw: 40, peek: 0.3),
        StyleInfo(id: .mailer, free: false, shelf: .shop, start: BoxSpec(.mailer, 200, 140, 50, stock: .eflute),
                  dims: [(.w, "w", 60...400), (.d, "d", 50...350), (.h, "h", 15...150)],
                  steps: [Step("cut", 0), Step("frontback", 0.36), Step("rollsides", 0.7), Step("closelid", 1)], show: 0.86, yaw: 30, peek: 0.45),
        StyleInfo(id: .tuck, free: true, shelf: .shop, start: BoxSpec(.tuck, 70, 45, 110),
                  dims: [(.w, "w", 15...300), (.d, "d", 10...200), (.h, "h", 15...350)], windows: true, notches: true,
                  steps: [Step("cut", 0), Step("wrap", 0.36), Step("bottomtuck", 0.66), Step("toptuck", 1)], show: 0.88),
        StyleInfo(id: .tray, free: true, shelf: .shop, start: BoxSpec(.tray, 130, 90, 35),
                  dims: [(.w, "w", 15...400), (.d, "d", 15...400), (.h, "h", 5...250)],
                  steps: [Step("cut", 0), Step("frontback", 0.45), Step("tabs", 1)]),
        StyleInfo(id: .divider, free: false, shelf: .shop, start: BoxSpec(.divider, 180, 120, 50, count: 4, count2: 3, stock: .board),
                  dims: [(.w, "w", 40...400), (.d, "d", 40...400), (.h, "h", 10...200), (.count, "cols", 2...8), (.count2, "rows", 2...8)],
                  steps: [Step("cut", 0), Step("slot", 1)], yaw: 34, peek: 0.5),
        StyleInfo(id: .popcorn, free: false, shelf: .party, start: BoxSpec(.popcorn, 60, 60, 110, lid: 18),
                  dims: [(.w, "basew", 15...250), (.d, "based", 15...250), (.h, "h", 15...300), (.lid, "flare", 0...80)],
                  steps: [Step("cut", 0), Step("frontback", 0.55), Step("tabs", 1)], peek: 0.65),
        StyleInfo(id: .card, free: false, shelf: .party, start: BoxSpec(.card, 64, 20, 90, notch: true),
                  dims: [(.w, "cardw", 30...200), (.h, "cardh", 30...250), (.d, "deck", 4...120)], windows: true, notches: true,
                  steps: [Step("cut", 0), Step("wrap", 0.36), Step("bottomglue", 0.66), Step("toptuck", 1)], show: 0.865, yaw: 28, peek: 0.28),
        StyleInfo(id: .cone, free: false, shelf: .party, start: BoxSpec(.cone, 120, 0, 170),
                  dims: [(.w, "bottomd", 0...350), (.d, "topd", 0...350), (.h, "h", 20...350)],
                  steps: [Step("cut", 0), Step("rollup", 0.66), Step("glueside", 1)], peek: 0.35),
        StyleInfo(id: .slice, free: false, shelf: .party, start: BoxSpec(.slice, 110, 0, 60, count: 10),
                  dims: [(.w, "radius", 40...250), (.h, "h", 15...150), (.count, "slices", 5...16)],
                  steps: [Step("cut", 0), Step("wrap", 0.36), Step("bottomslice", 0.66), Step("toptuck", 1)], yaw: 120, peek: 0.28),
        StyleInfo(id: .pyramid, free: false, shelf: .party, start: BoxSpec(.pyramid, 70, 0, 95, count: 4),
                  dims: [(.w, "edge", 20...250), (.h, "h", 15...300), (.count, "sides", 3...8)],
                  steps: [Step("cut", 0), Step("walls", 0.7), Step("ribbon", 1)], show: 0.9, peek: 0.4),
        StyleInfo(id: .explosion, free: false, shelf: .party, start: BoxSpec(.explosion, 100, 0, 100, lid: 28),
                  dims: [(.w, "edge", 40...250), (.h, "h", 30...250), (.lid, "lid", 10...100)],
                  steps: [Step("cut", 0), Step("lidmake", 0.25), Step("inner", 0.57), Step("outer", 0.75), Step("lid", 1)], show: 0.66, yaw: 30, peek: 0.6),
        StyleInfo(id: .envelope, free: true, shelf: .paper, start: BoxSpec(.envelope, 148, 0, 105, stock: .paper),
                  dims: [(.w, "cardw", 50...330), (.h, "cardh", 40...330)],
                  steps: [Step("cut", 0), Step("sideflaps", 0.4), Step("bottomflap", 0.7), Step("seal", 1)], show: 0.86, yaw: 24),
    ]
}

/// Things people make boxes for. Sizes in millimetres, with room to spare.
public struct Fit: Sendable, Hashable {
    /// Looked up as "fit.<name>".
    public var name: String
    public var style: StyleID
    public var w: Double, d: Double, h: Double
}

public enum Fits {
    public static let all: [Fit] = [
        Fit(name: "poker", style: .card, w: 64, d: 20, h: 90), Fit(name: "bridge", style: .card, w: 59, d: 20, h: 90),
        Fit(name: "sleeved60", style: .card, w: 68, d: 42, h: 94), Fit(name: "sleeved100", style: .card, w: 68, d: 70, h: 94),
        Fit(name: "tarot", style: .card, w: 72, d: 32, h: 122), Fit(name: "mini", style: .card, w: 46, d: 16, h: 70),
        Fit(name: "soap", style: .tuck, w: 62, d: 32, h: 92), Fit(name: "candle", style: .tuck, w: 82, d: 82, h: 95),
        Fit(name: "mug", style: .tuck, w: 125, d: 90, h: 105), Fit(name: "bottle30", style: .tuck, w: 36, d: 36, h: 105),
        Fit(name: "wine", style: .tuck, w: 86, d: 86, h: 320), Fit(name: "cupcake", style: .tuck, w: 85, d: 85, h: 95),
        Fit(name: "jewellery", style: .gift, w: 70, d: 70, h: 30), Fit(name: "ring", style: .gift, w: 45, d: 45, h: 35),
        Fit(name: "photos", style: .gift, w: 156, d: 106, h: 40), Fit(name: "a5", style: .gift, w: 216, d: 154, h: 30),
        Fit(name: "chocolates", style: .gift, w: 125, d: 85, h: 28), Fit(name: "babyshoes", style: .gift, w: 130, d: 110, h: 60),
        Fit(name: "giftcard", style: .pillow, w: 95, d: 18, h: 75), Fit(name: "tshirt", style: .pillow, w: 200, d: 50, h: 260), Fit(name: "scarf", style: .pillow, w: 150, d: 55, h: 220),
        Fit(name: "matches", style: .drawer, w: 36, d: 53, h: 13), Fit(name: "macarons", style: .drawer, w: 50, d: 170, h: 48), Fit(name: "pens", style: .drawer, w: 45, d: 155, h: 20),
        Fit(name: "book", style: .mailer, w: 215, d: 150, h: 40), Fit(name: "tshirtmail", style: .mailer, w: 250, d: 200, h: 40), Fit(name: "samples", style: .mailer, w: 150, d: 100, h: 50),
        Fit(name: "smallbag", style: .bag, w: 80, d: 45, h: 110), Fit(name: "winebag", style: .bag, w: 110, d: 95, h: 360), Fit(name: "bigbag", style: .bag, w: 200, d: 80, h: 240),
        Fit(name: "a6", style: .envelope, w: 148, d: 0, h: 105), Fit(name: "c57", style: .envelope, w: 178, d: 0, h: 127), Fit(name: "square", style: .envelope, w: 135, d: 0, h: 135), Fit(name: "giftcardenv", style: .envelope, w: 86, d: 0, h: 54), Fit(name: "dl", style: .envelope, w: 210, d: 0, h: 99),
    ]
    public static func of(_ s: StyleID) -> [Fit] { all.filter { $0.style == s } }
}

/// Keeps sizes within what can be cut and folded, whatever was typed.
public enum Limits {
    public static func fix(_ s: BoxSpec) -> BoxSpec {
        var s = s
        for f in Catalog.info(s.style).dims { s[f.field] = clamp(s[f.field].isFinite ? s[f.field] : f.range.lowerBound, f.range.lowerBound, f.range.upperBound) }
        switch s.style {
        case .pillow: s.d = min(s.d, s.w * 0.6, s.h * 0.75)
        case .cone: if max(s.w, s.d) < 20 { s.w = 20 }; if abs(s.w - s.d) < 0.5 { s.d = s.w }
        case .popcorn: s.lid = min(s.lid, s.h * 0.6)
        case .pyramid: s.h = max(s.h, s.w * 0.25)
        case .gift, .hex, .round, .explosion: s.lid = min(s.lid, s.h)
        case .card: s.d = min(s.d, max(s.w, 20))
        default: break
        }
        return s
    }
}
