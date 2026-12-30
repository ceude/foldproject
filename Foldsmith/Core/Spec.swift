import Foundation

public enum StyleID: String, CaseIterable, Codable, Sendable {
    case tray, gift, tuck, card, drawer, pillow, mailer, bag, envelope, hex, pyramid, slice, round, explosion, cone, popcorn, divider
    case heart, oval, star, flower, petal, book, hinged, shoulder, coffin, cutcorner, chest, gem, tetra
    case sleeve, hangtab, shipper, bookwrap, display, prism, locktray, dispenser, slipcase
    case takeout, burger, fries, cakebox, sandwich, cup, milk, carry
    case cracker, house, lantern, basket
    case pointed, pocket, matchbook, folder
    case insert, file, frame
    // 1.2
    case moon, egg, cloud, bone, bear, bunny, butterfly, arch, fir, cross, pumpkin, ghost
    case drawers, tissue, crate, organizer, castle
    case crown, wrapper, valet, pine, purse, bowl, twist, ball, riser, tent, pencil, fliptop
    case letterA, letterB, letterC, letterD, letterE, letterF, letterG, letterH, letterI, letterJ, letterK, letterL, letterM, letterN, letterO, letterP, letterQ, letterR, letterS, letterT, letterU, letterV, letterW, letterX, letterY, letterZ
    case digit0, digit1, digit2, digit3, digit4, digit5, digit6, digit7, digit8, digit9
    /// The letter or the digit a box has the shape of.
    public var sign: Character? { rawValue.count == 7 && rawValue.hasPrefix("letter") || rawValue.count == 6 && rawValue.hasPrefix("digit") ? rawValue.last : nil }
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
    public init(_ style: StyleID, _ w: Double, _ d: Double, _ h: Double, lid: Double = 0, count: Int = 6, count2: Int = 3, stock: Stock = .card, notch: Bool = false, window: Window = .none) {
        self.style = style; self.w = w; self.d = d; self.h = h; self.lid = lid; self.count = count; self.count2 = count2; self.stock = stock; self.notch = notch; self.window = window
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

public enum Shelf: String, CaseIterable, Sendable { case gift, shape, shop, food, party, paper, home, letters, numbers }

public struct StyleInfo: Sendable {
    public var id: StyleID
    public var free: Bool
    public var shelf: Shelf
    public var start: BoxSpec
    /// The fields in order. The text key may differ from the field: a cone has a lower and an upper width.
    public var dims: [(field: Dim, name: String, range: ClosedRange<Double>)]
    public var windows: Bool = false
    public var notches: Bool = false
    /// The steps without a lid, for a box that works without one. It has none when the lid is 0 high.
    public var bare: [Step] = []
    public var steps: [Step]
    /// How the picture on the first page shows it.
    public var show: Double = 1
    public var yaw: Double = 32
    /// How much further from above it is shown, in degrees: a bear is a bear only when its outline is seen.
    public var tilt: Double = 0
    /// How far it stays folded as long as it is not paid for. A flat template can be traced from a picture of the screen, a half folded one can't.
    public var peek: Double = 0
    /// The thickest material it can be made of. Corrugated card does not go round a small curve.
    public var most: Stock = .bflute
    public var stocks: [Stock] { Stock.allCases.filter { $0.mm <= most.mm } }
    private func open(_ s: BoxSpec) -> Bool { !bare.isEmpty && s.lid <= 0 }
    public func steps(_ s: BoxSpec) -> [Step] { open(s) ? bare : steps }
    public func dims(_ s: BoxSpec) -> [(field: Dim, name: String, range: ClosedRange<Double>)] { open(s) ? dims.filter { $0.field != .lid } : dims }
    /// How far it is folded in its picture.
    public func shown(_ s: BoxSpec) -> Double { open(s) ? 1 : show }
}

public enum Catalog {
    public static func info(_ id: StyleID) -> StyleInfo { all.first { $0.id == id }! }

    private static let outline = [Step("cut", 0), Step("shape", 0.37), Step("teeth", 0.49), Step("discs", 0.71), Step("lid", 1)]
    private static let shaped = [Step("cut", 0), Step("strips", 0.27), Step("teeth", 0.37), Step("join", 0.54), Step("plates", 0.73), Step("lid", 1)]
    private static let rolled = [Step("cut", 0), Step("roll", 0.37), Step("teeth", 0.49), Step("discs", 0.71), Step("lid", 1)]
    /// Letters and digits. Those with holes have a small wall for each of them.
    private static func signs(_ shelf: Shelf) -> [StyleInfo] {
        StyleID.allCases.filter { $0.sign != nil && $0.rawValue.hasPrefix(shelf == .letters ? "letter" : "digit") }.map { id in
            let holes = Drafter.glyphs[id.sign!]!.contains("|")
            return StyleInfo(id: id, free: false, shelf: shelf, start: BoxSpec(id, 0, 160, 45, lid: 20), dims: [(.d, "tall", 100...400), (.h, "deep", 15...120), (.lid, "lid", 10...100)],
                             bare: [Step("cut", 0), Step("strips", 0.24), Step(holes ? "teethin" : "teeth", 0.34), Step("join", 0.53)] + (holes ? [Step("holes", 0.77)] : []) + [Step("back", 1)],
                             steps: [Step("cut", 0), Step("strips", 0.24), Step(holes ? "teethin" : "teeth", 0.32), Step("join", 0.47)] + (holes ? [Step("holes", 0.6)] : []) + [Step("plates", 0.75), Step("lid", 1)], show: 0.89,
                             yaw: 12, tilt: 26, peek: 0.24, most: .eflute)
        }
    }

    public static let all: [StyleInfo] = boxes + signs(.letters) + signs(.numbers)
    private static let boxes: [StyleInfo] = forGift + forShape + forShop + forFood + forParty + forPaper + forHome
    private static let forGift: [StyleInfo] = [
        StyleInfo(id: .gift, free: true, shelf: .gift, start: BoxSpec(.gift, 120, 90, 45, lid: 28),
                  dims: [(.w, "w", 20...400), (.d, "d", 20...400), (.h, "h", 10...250), (.lid, "lid", 8...250)],
                  steps: [Step("cut", 0), Step("frontback", 0.35), Step("tabs", 0.6), Step("lid", 1)], show: 0.83),
        StyleInfo(id: .drawer, free: false, shelf: .gift, start: BoxSpec(.drawer, 80, 110, 30),
                  dims: [(.w, "w", 20...300), (.d, "len", 20...350), (.h, "h", 8...150)], notches: true,
                  steps: [Step("cut", 0), Step("frontback", 0.3), Step("tabs", 0.5), Step("sleeve", 0.74), Step("slide", 1)], yaw: 34, peek: 0.6),
        StyleInfo(id: .bag, free: false, shelf: .gift, start: BoxSpec(.bag, 120, 60, 150, stock: .paper),
                  dims: [(.w, "w", 40...350), (.d, "d", 20...180), (.h, "h", 50...400)],
                  steps: [Step("cut", 0), Step("hem", 0.16), Step("wrap", 0.45), Step("bottomglue", 0.78), Step("handles", 1)], yaw: 34, peek: 0.3),
        StyleInfo(id: .hinged, free: false, shelf: .gift, start: BoxSpec(.hinged, 110, 80, 50, lid: 18),
                  dims: [(.w, "w", 30...300), (.d, "d", 30...300), (.h, "h", 15...200), (.lid, "lid", 8...100)], windows: true,
                  steps: [Step("cut", 0), Step("boxwalls", 0.43), Step("hingelid", 0.73), Step("lidclose", 1)], show: 0.86, peek: 0.36),
        StyleInfo(id: .book, free: false, shelf: .gift, start: BoxSpec(.book, 110, 150, 30),
                  dims: [(.w, "w", 40...250), (.d, "d", 40...300), (.h, "h", 10...100)],
                  steps: [Step("cut", 0), Step("traywalls", 0.45), Step("bookglue", 0.71), Step("bookclose", 1)], show: 0.87, yaw: 30, peek: 0.4),
        StyleInfo(id: .petal, free: false, shelf: .gift, start: BoxSpec(.petal, 85, 0, 70),
                  dims: [(.w, "w", 35...200), (.h, "h", 20...250)],
                  steps: [Step("cut", 0), Step("wrap", 0.36), Step("bottomglue", 0.66), Step("petals", 1)], show: 0.93, peek: 0.28, most: .eflute),
        StyleInfo(id: .pillow, free: false, shelf: .gift, start: BoxSpec(.pillow, 80, 28, 130),
                  dims: [(.w, "w", 30...250), (.h, "len", 40...350), (.d, "thick", 8...100)],
                  steps: [Step("cut", 0), Step("bend", 0.55), Step("glueside", 0.68), Step("ends", 1)], yaw: 40, peek: 0.3),
        StyleInfo(id: .shoulder, free: false, shelf: .gift, start: BoxSpec(.shoulder, 90, 90, 60, lid: 28),
                  dims: [(.w, "w", 30...250), (.d, "d", 30...250), (.h, "h", 26...200), (.lid, "lid", 10...150)],
                  steps: [Step("cut", 0), Step("ringtrays", 0.43), Step("collar", 0.71), Step("lid", 1)], show: 0.86, peek: 0.3),
        StyleInfo(id: .chest, free: false, shelf: .gift, start: BoxSpec(.chest, 110, 75, 45, lid: 32),
                  dims: [(.w, "w", 45...250), (.d, "d", 40...200), (.h, "h", 20...150), (.lid, "vault", 15...100)],
                  steps: [Step("cut", 0), Step("boxwalls", 0.39), Step("vault", 0.72), Step("lidclose", 1)], show: 0.87, peek: 0.34, most: .eflute),
        StyleInfo(id: .drawers, free: false, shelf: .gift, start: BoxSpec(.drawers, 70, 90, 28, count: 1, count2: 3, notch: true),
                  dims: [(.w, "w", 25...200), (.d, "len", 30...250), (.h, "h", 10...100), (.count, "drawersx", 1...3), (.count2, "drawersy", 1...4)], notches: true,
                  steps: [Step("cut", 0), Step("alltrays", 0.25), Step("cases", 0.47), Step("stack", 0.68), Step("slideall", 1)], yaw: 30, peek: 0.25, most: .eflute),
    ]
    private static let forShape: [StyleInfo] = [
        StyleInfo(id: .hex, free: false, shelf: .shape, start: BoxSpec(.hex, 100, 0, 45, lid: 24, count: 6),
                  dims: [(.w, "across", 30...300), (.h, "h", 10...200), (.lid, "lid", 8...200), (.count, "sides", 3...12)],
                  steps: [Step("cut", 0), Step("walls", 0.34), Step("tabs", 0.6), Step("lid", 1)], show: 0.83, peek: 0.28),
        StyleInfo(id: .round, free: false, shelf: .shape, start: BoxSpec(.round, 90, 0, 60, lid: 24),
                  dims: [(.w, "diameter", 30...250), (.h, "h", 12...250), (.lid, "lid", 10...200)],
                  steps: [Step("cut", 0), Step("roll", 0.37), Step("teeth", 0.49), Step("discs", 0.71), Step("lid", 1)], show: 0.87, peek: 0.22),
        StyleInfo(id: .heart, free: false, shelf: .shape, start: BoxSpec(.heart, 90, 0, 50, lid: 22),
                  dims: [(.w, "w", 45...250), (.h, "h", 12...200), (.lid, "lid", 10...150)],
                  steps: [Step("cut", 0), Step("shape", 0.37), Step("teeth", 0.49), Step("discs", 0.71), Step("lid", 1)], show: 0.87, yaw: 18, tilt: 26, peek: 0.24, most: .eflute),
        StyleInfo(id: .star, free: false, shelf: .shape, start: BoxSpec(.star, 130, 0, 45, lid: 22, count: 5),
                  dims: [(.w, "diameter", 70...300), (.h, "h", 12...200), (.lid, "lid", 10...150), (.count, "points", 5...8)],
                  steps: [Step("cut", 0), Step("shape", 0.37), Step("teeth", 0.49), Step("discs", 0.71), Step("lid", 1)], show: 0.87, yaw: 12, tilt: 26, peek: 0.24, most: .eflute),
        StyleInfo(id: .flower, free: false, shelf: .shape, start: BoxSpec(.flower, 110, 0, 50, lid: 22, count: 6),
                  dims: [(.w, "diameter", 60...250), (.h, "h", 12...200), (.lid, "lid", 10...150), (.count, "petals", 4...8)],
                  steps: [Step("cut", 0), Step("shape", 0.37), Step("teeth", 0.49), Step("discs", 0.71), Step("lid", 1)], show: 0.87, yaw: 12, tilt: 26, peek: 0.24, most: .eflute),
        StyleInfo(id: .oval, free: false, shelf: .shape, start: BoxSpec(.oval, 120, 80, 50, lid: 22),
                  dims: [(.w, "w", 40...300), (.d, "d", 30...250), (.h, "h", 12...200), (.lid, "lid", 10...150)],
                  steps: [Step("cut", 0), Step("roll", 0.37), Step("teeth", 0.49), Step("discs", 0.71), Step("lid", 1)], show: 0.87, tilt: 26, peek: 0.24, most: .eflute),
        StyleInfo(id: .gem, free: false, shelf: .shape, start: BoxSpec(.gem, 42, 0, 45, lid: 45, count: 6),
                  dims: [(.w, "edge", 25...150), (.h, "upper", 15...200), (.lid, "lower", 20...200), (.count, "sides", 4...8)],
                  steps: [Step("cut", 0), Step("lowerhalf", 0.44), Step("gemclose", 1)], show: 0.9, yaw: 195, peek: 0.4, most: .eflute),
        StyleInfo(id: .cutcorner, free: false, shelf: .shape, start: BoxSpec(.cutcorner, 110, 80, 40, lid: 22),
                  dims: [(.w, "w", 40...300), (.d, "d", 40...300), (.h, "h", 10...200), (.lid, "lid", 8...200)],
                  steps: [Step("cut", 0), Step("walls", 0.34), Step("tabs", 0.6), Step("lid", 1)], show: 0.83, tilt: 26, peek: 0.28),
        StyleInfo(id: .coffin, free: false, shelf: .shape, start: BoxSpec(.coffin, 85, 160, 35, lid: 20),
                  dims: [(.w, "w", 40...200), (.d, "len", 60...350), (.h, "h", 10...120), (.lid, "lid", 8...120)],
                  steps: [Step("cut", 0), Step("walls", 0.34), Step("tabs", 0.6), Step("lid", 1)], show: 0.83, yaw: 38, tilt: 26, peek: 0.28),
        StyleInfo(id: .tetra, free: false, shelf: .shape, start: BoxSpec(.tetra, 80, 0, 95),
                  dims: [(.w, "edge2", 30...250), (.h, "face", 30...350)],
                  steps: [Step("cut", 0), Step("three", 0.52), Step("lastface", 1)], show: 0.86, yaw: -30, peek: 0.4, most: .eflute),
        StyleInfo(id: .moon, free: false, shelf: .shape, start: BoxSpec(.moon, 130, 0, 45, lid: 22),
                  dims: [(.w, "diameter", 80...300), (.h, "h", 12...200), (.lid, "lid", 10...150)],
                  steps: shaped, show: 0.88, yaw: 18, tilt: 26, peek: 0.24, most: .eflute),
        StyleInfo(id: .egg, free: false, shelf: .shape, start: BoxSpec(.egg, 95, 125, 50, lid: 22),
                  dims: [(.w, "w", 45...250), (.d, "len", 55...300), (.h, "h", 12...200), (.lid, "lid", 10...150)],
                  steps: shaped, show: 0.88, yaw: 24, tilt: 26, peek: 0.24, most: .eflute),
        StyleInfo(id: .cloud, free: false, shelf: .shape, start: BoxSpec(.cloud, 145, 0, 45, lid: 22),
                  dims: [(.w, "w", 80...300), (.h, "h", 12...200), (.lid, "lid", 10...150)],
                  steps: shaped, show: 0.88, yaw: 14, tilt: 26, peek: 0.24, most: .eflute),
        StyleInfo(id: .bone, free: false, shelf: .shape, start: BoxSpec(.bone, 170, 0, 45, lid: 22),
                  dims: [(.w, "len", 100...350), (.h, "h", 12...150), (.lid, "lid", 10...120)],
                  steps: shaped, show: 0.88, yaw: 26, tilt: 26, peek: 0.24, most: .eflute),
        StyleInfo(id: .bear, free: false, shelf: .shape, start: BoxSpec(.bear, 115, 0, 45, lid: 22),
                  dims: [(.w, "w", 65...280), (.h, "h", 12...200), (.lid, "lid", 10...150)],
                  steps: shaped, show: 0.88, yaw: 14, tilt: 26, peek: 0.24, most: .eflute),
        StyleInfo(id: .bunny, free: false, shelf: .shape, start: BoxSpec(.bunny, 95, 0, 45, lid: 22),
                  dims: [(.w, "w", 65...220), (.h, "h", 12...200), (.lid, "lid", 10...150)],
                  steps: shaped, show: 0.88, yaw: 14, tilt: 26, peek: 0.24, most: .eflute),
        StyleInfo(id: .butterfly, free: false, shelf: .shape, start: BoxSpec(.butterfly, 140, 0, 40, lid: 20),
                  dims: [(.w, "w", 80...300), (.h, "h", 12...200), (.lid, "lid", 10...150)],
                  steps: shaped, show: 0.88, yaw: 14, tilt: 26, peek: 0.24, most: .eflute),
        StyleInfo(id: .arch, free: false, shelf: .shape, start: BoxSpec(.arch, 85, 130, 45, lid: 22),
                  dims: [(.w, "w", 40...250), (.d, "len", 50...350), (.h, "h", 12...200), (.lid, "lid", 10...150)],
                  steps: shaped, show: 0.88, yaw: 24, tilt: 26, peek: 0.24, most: .eflute),
        StyleInfo(id: .fir, free: false, shelf: .shape, start: BoxSpec(.fir, 130, 165, 45, lid: 22),
                  dims: [(.w, "w", 90...280), (.d, "len", 110...350), (.h, "h", 12...150), (.lid, "lid", 10...120)],
                  steps: shaped, show: 0.88, yaw: 18, tilt: 26, peek: 0.24, most: .eflute),
        StyleInfo(id: .cross, free: false, shelf: .shape, start: BoxSpec(.cross, 105, 145, 40, lid: 20),
                  dims: [(.w, "w", 65...250), (.d, "len", 80...350), (.h, "h", 12...150), (.lid, "lid", 10...120)],
                  steps: shaped, show: 0.88, yaw: 22, tilt: 26, peek: 0.24, most: .eflute),
        StyleInfo(id: .pumpkin, free: false, shelf: .shape, start: BoxSpec(.pumpkin, 125, 0, 45, lid: 22),
                  dims: [(.w, "w", 75...300), (.h, "h", 12...200), (.lid, "lid", 10...150)],
                  steps: shaped, show: 0.88, yaw: 14, tilt: 26, peek: 0.24, most: .eflute),
        StyleInfo(id: .ghost, free: false, shelf: .shape, start: BoxSpec(.ghost, 100, 130, 45, lid: 22),
                  dims: [(.w, "w", 65...250), (.d, "len", 70...350), (.h, "h", 12...200), (.lid, "lid", 10...150)],
                  steps: shaped, show: 0.88, yaw: 18, tilt: 26, peek: 0.24, most: .eflute),
        StyleInfo(id: .twist, free: false, shelf: .shape, start: BoxSpec(.twist, 42, 0, 75, count: 6),
                  dims: [(.w, "side", 20...120), (.h, "h", 20...250), (.count, "sides", 3...8)],
                  steps: [Step("cut", 0), Step("twistwalls", 0.54), Step("twistclose", 1)], show: 0.9, yaw: 24, peek: 0.3, most: .eflute),
        StyleInfo(id: .ball, free: false, shelf: .shape, start: BoxSpec(.ball, 42, 0, 0),
                  dims: [(.w, "side", 25...110)],
                  steps: [Step("cut", 0), Step("balllower", 0.48), Step("ballupper", 0.71), Step("ballclose", 1)], show: 0.87, yaw: 24, peek: 0.36, most: .board),
    ]
    private static let forShop: [StyleInfo] = [
        StyleInfo(id: .mailer, free: false, shelf: .shop, start: BoxSpec(.mailer, 200, 140, 50, stock: .eflute),
                  dims: [(.w, "w", 60...400), (.d, "d", 50...350), (.h, "h", 15...150)],
                  steps: [Step("cut", 0), Step("frontback", 0.36), Step("rollsides", 0.7), Step("closelid", 1)], show: 0.86, yaw: 30, peek: 0.45),
        StyleInfo(id: .tuck, free: true, shelf: .shop, start: BoxSpec(.tuck, 70, 45, 110),
                  dims: [(.w, "w", 15...300), (.d, "d", 10...200), (.h, "h", 15...350)], windows: true, notches: true,
                  steps: [Step("cut", 0), Step("wrap", 0.36), Step("bottomtuck", 0.66), Step("toptuck", 1)], show: 0.88),
        StyleInfo(id: .tray, free: true, shelf: .shop, start: BoxSpec(.tray, 130, 90, 35),
                  dims: [(.w, "w", 15...400), (.d, "d", 15...400), (.h, "h", 5...250)],
                  steps: [Step("cut", 0), Step("frontback", 0.45), Step("tabs", 1)]),
        StyleInfo(id: .sleeve, free: false, shelf: .shop, start: BoxSpec(.sleeve, 90, 60, 25),
                  dims: [(.w, "w", 10...350), (.d, "len", 10...350), (.h, "h", 4...200)],
                  steps: [Step("cut", 0), Step("band", 1)], show: 1, yaw: 34, peek: 0.5),
        StyleInfo(id: .hangtab, free: false, shelf: .shop, start: BoxSpec(.hangtab, 60, 25, 90),
                  dims: [(.w, "w", 25...200), (.d, "d", 8...120), (.h, "h", 20...300)], windows: true,
                  steps: [Step("cut", 0), Step("wrapback", 0.37), Step("bottomtuck", 0.66), Step("toptuck", 1)], show: 0.88, yaw: 28, peek: 0.28, most: .eflute),
        StyleInfo(id: .shipper, free: false, shelf: .shop, start: BoxSpec(.shipper, 200, 150, 110, stock: .eflute),
                  dims: [(.w, "w", 50...500), (.d, "d", 40...400), (.h, "h", 30...400)],
                  steps: [Step("cut", 0), Step("wrap", 0.36), Step("bottomtape", 0.66), Step("toptape", 1)], show: 0.86, peek: 0.28),
        StyleInfo(id: .bookwrap, free: false, shelf: .shop, start: BoxSpec(.bookwrap, 150, 210, 25, stock: .kraft),
                  dims: [(.w, "w", 60...350), (.d, "len", 60...400), (.h, "thick", 3...100)],
                  steps: [Step("cut", 0), Step("wrapends", 0.47), Step("wrapsides", 1)], show: 0.8, yaw: 34, peek: 0.45),
        StyleInfo(id: .display, free: false, shelf: .shop, start: BoxSpec(.display, 170, 100, 110, lid: 40),
                  dims: [(.w, "w", 50...400), (.d, "d", 40...300), (.h, "backh", 30...350), (.lid, "fronth", 12...200)],
                  steps: [Step("cut", 0), Step("frontback", 0.47), Step("tabs", 1)], peek: 0.6),
        StyleInfo(id: .locktray, free: false, shelf: .shop, start: BoxSpec(.locktray, 150, 110, 35),
                  dims: [(.w, "w", 50...350), (.d, "d", 50...300), (.h, "h", 15...120)],
                  steps: [Step("cut", 0), Step("frontback", 0.36), Step("rollsides", 1)], peek: 0.45),
        StyleInfo(id: .dispenser, free: false, shelf: .shop, start: BoxSpec(.dispenser, 75, 70, 150),
                  dims: [(.w, "w", 40...200), (.d, "d", 25...200), (.h, "h", 70...350)],
                  steps: [Step("cut", 0), Step("wrap", 0.36), Step("bottomglue", 0.66), Step("toptuck", 1)], show: 1, peek: 0.28, most: .eflute),
        StyleInfo(id: .prism, free: false, shelf: .shop, start: BoxSpec(.prism, 45, 0, 160, count: 3),
                  dims: [(.w, "side", 18...150), (.h, "len", 30...350), (.count, "sides", 3...8)],
                  steps: [Step("cut", 0), Step("wrap", 0.36), Step("bottomflaps", 0.66), Step("toptuck", 1)], show: 0.88, peek: 0.28, most: .eflute),
        StyleInfo(id: .slipcase, free: false, shelf: .shop, start: BoxSpec(.slipcase, 30, 110, 150),
                  dims: [(.w, "thick", 8...150), (.d, "d", 40...330), (.h, "h", 40...330)],
                  steps: [Step("cut", 0), Step("casesides", 0.42), Step("caseends", 1)], yaw: 48, peek: 0.3),
        StyleInfo(id: .riser, free: false, shelf: .shop, start: BoxSpec(.riser, 200, 60, 45, count: 3, stock: .board),
                  dims: [(.w, "w", 60...400), (.d, "tread", 25...150), (.h, "rise", 20...150), (.count, "stepcount", 2...4)],
                  steps: [Step("cut", 0), Step("risersides", 0.31), Step("riserfold", 0.59), Step("riserglue", 1)], yaw: 30, peek: 0.35),
    ]
    private static let forFood: [StyleInfo] = [
        StyleInfo(id: .takeout, free: false, shelf: .food, start: BoxSpec(.takeout, 75, 62, 80, lid: 9),
                  dims: [(.w, "basew", 45...160), (.d, "based", 35...160), (.h, "h", 40...200), (.lid, "flare1", 3...25)],
                  steps: [Step("cut", 0), Step("pinch", 0.42), Step("corners", 0.62), Step("pailclose", 1)], show: 0.79, peek: 0.3, most: .eflute),
        StyleInfo(id: .cakebox, free: false, shelf: .food, start: BoxSpec(.cakebox, 130, 130, 70, window: .square),
                  dims: [(.w, "w", 50...350), (.d, "d", 50...350), (.h, "h", 25...200)], windows: true,
                  steps: [Step("cut", 0), Step("boxwalls", 0.61), Step("closelid", 1)], show: 0.88, yaw: 30, peek: 0.45),
        StyleInfo(id: .popcorn, free: false, shelf: .food, start: BoxSpec(.popcorn, 60, 60, 110, lid: 18),
                  dims: [(.w, "basew", 15...250), (.d, "based", 15...250), (.h, "h", 15...300), (.lid, "flare", 0...80)],
                  steps: [Step("cut", 0), Step("frontback", 0.55), Step("tabs", 1)], peek: 0.65),
        StyleInfo(id: .cup, free: false, shelf: .food, start: BoxSpec(.cup, 62, 92, 95),
                  dims: [(.w, "bottomd", 30...200), (.d, "topd", 30...250), (.h, "h", 25...250)],
                  steps: [Step("cut", 0), Step("cuproll", 0.48), Step("teeth", 0.66), Step("cupbottom", 1)], peek: 0.3, most: .eflute),
        StyleInfo(id: .fries, free: false, shelf: .food, start: BoxSpec(.fries, 62, 30, 115, lid: 12),
                  dims: [(.w, "basew", 25...150), (.d, "based", 12...100), (.h, "h", 40...250), (.lid, "flare1", 0...40)],
                  steps: [Step("cut", 0), Step("frontback", 0.47), Step("tabs", 1)], peek: 0.6, most: .eflute),
        StyleInfo(id: .burger, free: false, shelf: .food, start: BoxSpec(.burger, 115, 115, 80),
                  dims: [(.w, "w", 50...250), (.d, "d", 50...250), (.h, "h", 30...160)],
                  steps: [Step("cut", 0), Step("boxwalls", 0.43), Step("lidmake", 0.73), Step("shellclose", 1)], show: 0.86, peek: 0.34, most: .eflute),
        StyleInfo(id: .milk, free: false, shelf: .food, start: BoxSpec(.milk, 68, 68, 85),
                  dims: [(.w, "w", 30...150), (.d, "d", 25...150), (.h, "walls", 25...250)],
                  steps: [Step("cut", 0), Step("wrap", 0.36), Step("bottomglue", 0.66), Step("ridge", 1)], show: 1, peek: 0.28, most: .eflute),
        StyleInfo(id: .carry, free: false, shelf: .food, start: BoxSpec(.carry, 150, 95, 85),
                  dims: [(.w, "w", 60...300), (.d, "d", 40...200), (.h, "walls", 30...200)],
                  steps: [Step("cut", 0), Step("wrap", 0.36), Step("bottomglue", 0.66), Step("handles2", 1)], show: 1, peek: 0.28, most: .eflute),
        StyleInfo(id: .slice, free: false, shelf: .food, start: BoxSpec(.slice, 110, 0, 60, count: 10),
                  dims: [(.w, "radius", 40...250), (.h, "h", 15...150), (.count, "slices", 5...16)],
                  steps: [Step("cut", 0), Step("wrap", 0.36), Step("bottomslice", 0.66), Step("toptuck", 1)], yaw: 120, peek: 0.28),
        StyleInfo(id: .sandwich, free: false, shelf: .food, start: BoxSpec(.sandwich, 70, 120, 120, window: .square),
                  dims: [(.w, "w", 25...150), (.d, "d", 40...200), (.h, "h", 40...200)], windows: true,
                  steps: [Step("cut", 0), Step("backwall", 0.35), Step("wedgesides", 0.61), Step("slantclose", 1)], show: 0.9, yaw: 36, peek: 0.5, most: .eflute),
        StyleInfo(id: .bowl, free: false, shelf: .food, start: BoxSpec(.bowl, 80, 130, 45, count: 8),
                  dims: [(.w, "acrosslow", 30...250), (.d, "acrosstop", 30...350), (.h, "h", 12...180), (.count, "sides", 3...12)],
                  steps: [Step("cut", 0), Step("walls", 0.55), Step("tabs", 1)], yaw: 24, peek: 0.5, most: .eflute),
        StyleInfo(id: .wrapper, free: false, shelf: .food, start: BoxSpec(.wrapper, 50, 68, 42),
                  dims: [(.w, "bottomd", 20...150), (.d, "topd", 20...180), (.h, "h", 15...120)],
                  steps: [Step("cut", 0), Step("rollup", 0.66), Step("glueside", 1)], yaw: 24, peek: 0.35, most: .board),
    ]
    private static let forParty: [StyleInfo] = [
        StyleInfo(id: .explosion, free: false, shelf: .party, start: BoxSpec(.explosion, 100, 0, 100, lid: 28),
                  dims: [(.w, "edge", 40...250), (.h, "h", 30...250), (.lid, "lid", 10...100)],
                  steps: [Step("cut", 0), Step("lidmake", 0.25), Step("inner", 0.57), Step("outer", 0.75), Step("lid", 1)], show: 0.66, yaw: 30, peek: 0.6),
        StyleInfo(id: .house, free: false, shelf: .party, start: BoxSpec(.house, 90, 75, 60, lid: 42, window: .heart),
                  dims: [(.w, "w", 35...250), (.d, "d", 30...250), (.h, "walls", 25...200), (.lid, "roof", 15...150)], windows: true,
                  steps: [Step("cut", 0), Step("frontback", 0.25), Step("housewalls", 0.45), Step("roofglue", 0.67), Step("roofclose", 1)], yaw: 30, peek: 0.4, most: .eflute),
        StyleInfo(id: .lantern, free: false, shelf: .party, start: BoxSpec(.lantern, 85, 0, 115, lid: 42),
                  dims: [(.w, "w", 45...200), (.h, "walls", 50...300), (.lid, "roof", 15...150)],
                  steps: [Step("cut", 0), Step("wraproof", 0.45), Step("footrim", 0.57), Step("roofpoint", 1)], peek: 0.36, most: .eflute),
        StyleInfo(id: .basket, free: false, shelf: .party, start: BoxSpec(.basket, 120, 90, 55, lid: 95),
                  dims: [(.w, "w", 50...300), (.d, "d", 40...250), (.h, "h", 25...150), (.lid, "handleh", 30...250)],
                  steps: [Step("cut", 0), Step("traywalls", 0.62), Step("handle", 1)], peek: 0.45, most: .eflute),
        StyleInfo(id: .cracker, free: false, shelf: .party, start: BoxSpec(.cracker, 45, 0, 120),
                  dims: [(.w, "across", 20...120), (.h, "len", 40...250)],
                  steps: [Step("cut", 0), Step("tube", 0.6), Step("ribbonends", 1)], yaw: 30, peek: 0.3, most: .eflute),
        StyleInfo(id: .pyramid, free: false, shelf: .party, start: BoxSpec(.pyramid, 70, 0, 95, count: 4),
                  dims: [(.w, "edge", 20...250), (.h, "h", 15...300), (.count, "sides", 3...8)],
                  steps: [Step("cut", 0), Step("walls", 0.7), Step("ribbon", 1)], show: 0.9, peek: 0.4),
        StyleInfo(id: .cone, free: false, shelf: .party, start: BoxSpec(.cone, 120, 0, 170),
                  dims: [(.w, "bottomd", 0...350), (.d, "topd", 0...350), (.h, "h", 20...350)],
                  steps: [Step("cut", 0), Step("rollup", 0.66), Step("glueside", 1)], peek: 0.35),
        StyleInfo(id: .card, free: false, shelf: .party, start: BoxSpec(.card, 64, 20, 90, notch: true),
                  dims: [(.w, "cardw", 30...200), (.h, "cardh", 30...250), (.d, "deck", 4...120)], windows: true, notches: true,
                  steps: [Step("cut", 0), Step("wrap", 0.36), Step("bottomglue", 0.66), Step("toptuck", 1)], show: 0.865, yaw: 28, peek: 0.28),
        StyleInfo(id: .purse, free: false, shelf: .party, start: BoxSpec(.purse, 110, 55, 85, lid: 80),
                  dims: [(.w, "basew", 50...250), (.d, "based", 25...150), (.h, "h", 30...200), (.lid, "handleh", 30...220)],
                  steps: [Step("cut", 0), Step("boxwalls", 0.41), Step("flapclose", 0.69), Step("handle", 1)], yaw: 30, peek: 0.3, most: .eflute),
        StyleInfo(id: .castle, free: false, shelf: .party, start: BoxSpec(.castle, 90, 90, 85),
                  dims: [(.w, "w", 40...250), (.d, "d", 40...250), (.h, "h", 35...250)],
                  steps: [Step("cut", 0), Step("frontback", 0.45), Step("tabs", 1)], peek: 0.6, most: .eflute),
        StyleInfo(id: .crown, free: false, shelf: .party, start: BoxSpec(.crown, 180, 0, 55, lid: 45, count: 9),
                  dims: [(.w, "diameter", 80...220), (.h, "band", 15...120), (.lid, "pointh", 8...100), (.count, "spikes", 4...12)],
                  steps: [Step("cut", 0), Step("bend2", 0.47), Step("join", 1)], peek: 0.35, most: .board),
        StyleInfo(id: .pencil, free: false, shelf: .party, start: BoxSpec(.pencil, 26, 0, 150, lid: 48),
                  dims: [(.w, "side", 15...80), (.h, "len", 50...350), (.lid, "tip", 20...150)],
                  steps: [Step("cut", 0), Step("tube", 0.35), Step("pencilpoint", 0.63), Step("pencilclose", 1)], yaw: 24, peek: 0.3, most: .eflute),
        StyleInfo(id: .fliptop, free: false, shelf: .party, start: BoxSpec(.fliptop, 58, 24, 92),
                  dims: [(.w, "w", 30...150), (.d, "d", 14...80), (.h, "h", 45...200)],
                  steps: [Step("cut", 0), Step("flipbody", 0.39), Step("flipcollar", 0.59), Step("lidmake", 0.77), Step("lidclose", 1)], show: 0.88, yaw: 30, peek: 0.3, most: .board),
        StyleInfo(id: .pine, free: false, shelf: .party, start: BoxSpec(.pine, 110, 0, 160),
                  dims: [(.w, "w", 60...300), (.h, "h", 80...400)],
                  steps: [Step("cut", 0), Step("treeslot", 1)], yaw: 24, peek: 0.5, most: .eflute),
    ]
    private static let forPaper: [StyleInfo] = [
        StyleInfo(id: .envelope, free: true, shelf: .paper, start: BoxSpec(.envelope, 148, 0, 105, stock: .paper),
                  dims: [(.w, "cardw", 50...330), (.h, "cardh", 40...330)],
                  steps: [Step("cut", 0), Step("sideflaps", 0.4), Step("bottomflap", 0.7), Step("seal", 1)], show: 0.86, yaw: 24),
        StyleInfo(id: .pointed, free: false, shelf: .paper, start: BoxSpec(.pointed, 130, 0, 130, stock: .paper),
                  dims: [(.w, "cardw", 50...300), (.h, "cardh", 50...300)],
                  steps: [Step("cut", 0), Step("sideflaps", 0.43), Step("lowerpoint", 0.71), Step("seal", 1)], show: 0.88, yaw: 24, peek: 0.235, most: .board),
        StyleInfo(id: .pocket, free: false, shelf: .paper, start: BoxSpec(.pocket, 80, 0, 115, stock: .paper),
                  dims: [(.w, "cardw", 30...250), (.h, "cardh", 40...350)],
                  steps: [Step("cut", 0), Step("pocketfold", 0.44), Step("backseam", 0.73), Step("sealtop", 1)], show: 0.9, yaw: 24, peek: 0.31, most: .board),
        StyleInfo(id: .matchbook, free: false, shelf: .paper, start: BoxSpec(.matchbook, 52, 6, 62),
                  dims: [(.w, "w", 20...150), (.d, "thick", 1...30), (.h, "h", 30...200)],
                  steps: [Step("cut", 0), Step("foot", 0.46), Step("covertuck", 1)], show: 0.86, yaw: 30, peek: 0.3, most: .board),
        StyleInfo(id: .folder, free: false, shelf: .paper, start: BoxSpec(.folder, 105, 0, 148),
                  dims: [(.w, "cardw", 50...250), (.h, "cardh", 50...350)],
                  steps: [Step("cut", 0), Step("foldertabs", 0.23), Step("pockets", 0.48), Step("foldhalf", 1)], show: 0.84, yaw: 24, peek: 0.38, most: .board),
        StyleInfo(id: .tent, free: false, shelf: .paper, start: BoxSpec(.tent, 100, 45, 65),
                  dims: [(.w, "w", 40...300), (.h, "h", 25...200), (.d, "based", 15...150)],
                  steps: [Step("cut", 0), Step("tentfold", 1)], yaw: 24, peek: 0.5),
    ]
    private static let forHome: [StyleInfo] = [
        StyleInfo(id: .divider, free: false, shelf: .home, start: BoxSpec(.divider, 180, 120, 50, count: 4, count2: 3, stock: .board),
                  dims: [(.w, "w", 40...400), (.d, "d", 40...400), (.h, "h", 10...200), (.count, "cols", 2...8), (.count2, "rows", 2...8)],
                  steps: [Step("cut", 0), Step("slot", 1)], yaw: 34, peek: 0.5),
        StyleInfo(id: .insert, free: false, shelf: .home, start: BoxSpec(.insert, 170, 170, 45, lid: 52, count: 2, count2: 2),
                  dims: [(.w, "w", 40...400), (.d, "d", 40...400), (.h, "h", 10...150), (.lid, "hole", 6...120), (.count, "holesx", 1...8), (.count2, "holesy", 1...8)],
                  steps: [Step("cut", 0), Step("frontback", 0.33), Step("tabs", 0.64), Step("turnover", 1)], peek: 0.4),
        StyleInfo(id: .file, free: false, shelf: .home, start: BoxSpec(.file, 70, 130, 180, lid: 70, stock: .kraft),
                  dims: [(.w, "w", 25...200), (.d, "d", 60...280), (.h, "backh", 60...350), (.lid, "fronth", 20...250)],
                  steps: [Step("cut", 0), Step("wrap", 0.43), Step("bottomglue", 1)], yaw: 40, peek: 0.3),
        StyleInfo(id: .frame, free: false, shelf: .home, start: BoxSpec(.frame, 150, 150, 30, lid: 16),
                  dims: [(.w, "w", 50...350), (.d, "h", 50...350), (.h, "d", 10...100), (.lid, "border", 5...60)],
                  steps: [Step("cut", 0), Step("allwalls", 0.47), Step("frameback", 0.76), Step("turnframe", 1)], peek: 0.3),
        StyleInfo(id: .tissue, free: false, shelf: .home, start: BoxSpec(.tissue, 235, 120, 60),
                  dims: [(.w, "w", 90...350), (.d, "d", 60...250), (.h, "h", 25...250)],
                  steps: [Step("cut", 0), Step("frontback", 0.33), Step("tabs", 0.64), Step("overtissues", 1)], peek: 0.3),
        StyleInfo(id: .crate, free: false, shelf: .home, start: BoxSpec(.crate, 220, 140, 75, lid: 130, stock: .board),
                  dims: [(.w, "w", 70...400), (.d, "d", 85...300), (.h, "h", 20...200), (.lid, "endh", 55...300)],
                  steps: [Step("cut", 0), Step("frontback", 0.45), Step("tabs", 1)], peek: 0.6),
        StyleInfo(id: .organizer, free: false, shelf: .home, start: BoxSpec(.organizer, 90, 55, 105, lid: 45, count: 3, stock: .board),
                  dims: [(.w, "w", 30...300), (.d, "d", 25...200), (.h, "backh", 30...250), (.lid, "fronth", 15...250), (.count, "boxes", 2...4)],
                  steps: [Step("cut", 0), Step("everywall", 0.57), Step("row", 1)], yaw: 30, peek: 0.4),
        StyleInfo(id: .valet, free: false, shelf: .home, start: BoxSpec(.valet, 130, 130, 32),
                  dims: [(.w, "w", 50...300), (.d, "d", 50...300), (.h, "h", 15...80)],
                  steps: [Step("cut", 0), Step("pinchstay", 1)], peek: 0.6, most: .board),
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
        Fit(name: "shoes", style: .gift, w: 330, d: 200, h: 120), Fit(name: "cookies", style: .cakebox, w: 160, d: 110, h: 45), Fit(name: "cake20", style: .cakebox, w: 215, d: 215, h: 110),
        Fit(name: "earrings", style: .hangtab, w: 50, d: 15, h: 70), Fit(name: "teabags", style: .dispenser, w: 70, d: 65, h: 140), Fit(name: "records", style: .slipcase, w: 25, d: 316, h: 316),
        Fit(name: "seeds", style: .pocket, w: 80, d: 0, h: 115), Fit(name: "cutlery", style: .pocket, w: 70, d: 0, h: 230), Fit(name: "papers", style: .folder, w: 212, d: 0, h: 299),
        Fit(name: "photoframe", style: .frame, w: 172, d: 122, h: 30),
    ]
    public static func of(_ s: StyleID) -> [Fit] { all.filter { $0.style == s } }
}

/// Keeps sizes within what can be cut and folded, whatever was typed.
public enum Limits {
    public static func fix(_ s: BoxSpec) -> BoxSpec {
        var s = s
        let info = Catalog.info(s.style)
        for f in info.dims where f.field != .lid || info.bare.isEmpty || s.lid > 0 { s[f.field] = clamp(s[f.field].isFinite ? s[f.field] : f.range.lowerBound, f.range.lowerBound, f.range.upperBound) }
        if s.stock.mm > info.most.mm { s.stock = info.most }
        if s.style.sign != nil, s.lid > 0 {
            // the lid goes down on both sides of the narrowest gap, 0.65 of 7 units in 6 and 9
            s.lid = min(s.lid, s.h); s.d = max(s.d, ((2 * Drafter.reach(s.stock.mm) + 2.5 * s.stock.mm + 1) * 7 / 0.65).rounded(.up))
        }
        switch s.style {
        case .pillow: s.d = min(s.d, s.w * 0.6, s.h * 0.75)
        case .cone: if max(s.w, s.d) < 20 { s.w = 20 }; if abs(s.w - s.d) < 0.5 { s.d = s.w }
        case .popcorn: s.lid = min(s.lid, s.h * 0.6)
        case .bag: s.h = max(s.h, s.d * 0.6 + 4, s.d * 0.5 + 18) // the folds of the sides end below the hem
        case .pyramid: s.h = max(min(s.h, s.w * 5), s.w * 0.25, s.w * 0.28 / tan(.pi / Double(max(3, s.count))))
        case .mailer, .locktray: s.h = min(s.h, s.w * 0.8) // the walls are rolled in, there has to be room for that
        case .oval: s.lid = min(s.lid, s.h); s.w = max(s.w, s.d * 0.45); s.d = max(s.d, s.w * 0.45)
        case .gift, .hex, .round, .explosion, .star, .flower, .coffin, .cutcorner, .hinged, .heart, .moon, .cloud, .bone, .bear, .bunny, .butterfly, .pumpkin: s.lid = min(s.lid, s.h)
        case .egg: s.lid = min(s.lid, s.h); s.w = max(s.w, s.d * 0.6); s.d = max(s.d, s.w * 0.8)
        case .ghost: s.lid = min(s.lid, s.h); s.d = clamp(s.d, s.w * 1.2, s.w * 2.2)
        case .drawers: if s.count * s.count2 < 2 { s.count2 = 2 }; s.h = min(s.h, s.d)
        case .crate: s.lid = max(s.lid, s.h + 36)
        case .organizer: s.lid = min(s.lid, s.h)
        case .castle: s.h = max(s.h, 35)
        case .crown: s.lid = min(s.lid, .pi * s.w / Double(s.count) * 1.6)
        case .wrapper: if abs(s.w - s.d) < 0.5 { s.d = s.w }; s.h = max(s.h, abs(s.w - s.d) * 0.3)
        case .valet: s.h = min(s.h, s.w * 0.4, s.d * 0.4)
        case .purse: s.lid = max(s.lid, s.w * 0.3, s.d * 1.1)
        case .bowl: // steep enough for tabs between the walls: the more sides, the less room
            s.d = clamp(s.d, s.w, s.w * 2.5)
            let c = 1 - Double(max(3, s.count)) / 30
            s.h = max(s.h, (s.d - s.w) / 2 * (1 - c * c).squareRoot() / c)
        case .twist: s.h = clamp(s.h, s.w * 0.6, s.w * 4)
        case .riser: s.h = min(s.h, s.d * 2); s.d = min(s.d, s.h * 3)
        case .tent: s.d = min(s.d, s.h * 1.6)
        case .pencil: s.lid = clamp(s.lid, s.w * 1.2, s.w * 4)
        case .fliptop: s.d = min(s.d, s.w, s.h * 0.4)
        case .pine: s.h = clamp(s.h, s.w * 0.9, s.w * 2.2)
        case .arch: s.lid = min(s.lid, s.h); s.d = max(s.d, s.w * 0.85)
        case .fir: s.lid = min(s.lid, s.h); s.d = clamp(s.d, s.w * 0.9, s.w * 1.9)
        case .cross: s.lid = min(s.lid, s.h); s.d = max(s.d, s.w * 0.9)
        case .shoulder: s.lid = min(s.lid, s.h - 14)
        case .chest: s.lid = min(max(s.lid, s.d * 0.2), s.d * 0.7); s.h = max(s.h, 20)
        case .gem: s.lid = clamp(s.lid, s.w * 0.6, s.w * 4); s.h = max(min(s.h, s.w * 4), s.w * 0.45, s.w * 0.25 / tan(.pi / Double(s.count)))
        case .tetra: s.h = clamp(s.h, s.w * 0.7, s.w * 1.8)
        case .display, .file: s.lid = min(s.lid, s.h * 0.8)
        case .insert:
            // at least 4 mm of card around every hole
            s.count = min(s.count, max(1, Int(s.w / 14))); s.count2 = min(s.count2, max(1, Int(s.d / 14)))
            s.lid = min(s.lid, (s.w - 8) / Double(s.count) - 4, (s.d - 8) / Double(s.count2) - 4)
        case .takeout: s.d = min(s.d, s.w); s.lid = min(s.lid, s.h * 0.25)
        case .milk, .carry: s.d = min(s.d, s.w)
        case .cup: s.d = clamp(s.d, s.w, s.w * 2.2) // the bottom goes in from above
        case .fries: s.lid = min(s.lid, s.h * 0.3, s.w * 0.5)
        case .sandwich: s.d = clamp(s.d, s.h * 0.5, s.h * 2)
        case .house: s.lid = clamp(s.lid, s.w * 0.2, s.w)
        case .lantern: s.lid = clamp(s.lid, s.w * 0.25, s.w * 1.2)
        case .basket: s.lid = max(s.lid, s.w * 0.3)
        case .matchbook: s.d = min(s.d, s.h * 0.4)
        case .frame: s.lid = min(s.lid, min(s.w, s.d) * 0.3)
        case .bookwrap: s.h = min(s.h, s.d * 0.35, s.w * 0.6)
        case .card: s.d = min(s.d, max(s.w, 20))
        default: break
        }
        return s
    }
}
