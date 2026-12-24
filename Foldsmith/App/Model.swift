import SwiftUI

enum Unit: String, CaseIterable, Codable, Sendable {
    case mm, cm, inch
    var mm: Double { switch self { case .mm: 1; case .cm: 10; case .inch: 25.4 } }
    /// The smallest step, in this unit.
    var step: Double { switch self { case .mm: 1; case .cm: 0.1; case .inch: 1.0 / 16 } }
    var sign: String { switch self { case .mm: "mm"; case .cm: "cm"; case .inch: "in" } }
    /// Without the unit, with the decimal sign of the language.
    func text(_ v: Double) -> String {
        let most: Int
        switch self { case .mm: most = 0; case .cm: most = 1; case .inch: most = 2 }
        let style = FloatingPointFormatStyle<Double>().precision(.fractionLength(0...most)).grouping(.never), n: Double = v / mm
        return n.formatted(style)
    }
    func full(_ v: Double) -> String { text(v) + " " + sign }
    func full(_ a: Double, _ b: Double) -> String { text(a) + " × " + full(b) }
    func full(_ v: V3) -> String { v.z < 2 ? full(v.x, v.y) : "\(text(v.x)) × \(full(v.y, v.z))" }
    /// Reads "12,5" and "12.5".
    func read(_ s: String) -> Double? { Double(s.replacingOccurrences(of: ",", with: ".").trimmingCharacters(in: .whitespaces)).map { $0 * mm } }
    func snapped(_ v: Double) -> Double { (v / mm / step).rounded() * step * mm }
}

/// A box somebody has kept.
struct Project: Codable, Hashable, Identifiable {
    var id = UUID()
    var spec: BoxSpec
    var art: Art
}

/// What is kept on the device: the boxes and the few settings.
@MainActor @Observable final class Library {
    var boxes: [Project] = [] { didSet { keep(boxes, "boxes") } }
    var unit: Unit { didSet { UserDefaults.standard.set(unit.rawValue, forKey: "unit") } }
    var sheet: Sheet { didSet { UserDefaults.standard.set(sheet.rawValue, forKey: "sheet") } }

    init() {
        let d = UserDefaults.standard, metric = Locale.current.measurementSystem != .us
        let place: String = Locale.current.region?.identifier ?? "", letter: Set<String> = ["US", "CA", "MX", "PH", "CL", "CO"]
        let usual: Unit = metric ? .mm : .inch, page: Sheet = letter.contains(place) ? .letter : .a4
        unit = Unit(rawValue: d.string(forKey: "unit") ?? "") ?? usual
        sheet = Sheet(rawValue: d.string(forKey: "sheet") ?? "") ?? page
        if let data = d.data(forKey: "boxes"), let b = try? JSONDecoder().decode([Project].self, from: data) { boxes = b }
    }
    private func keep(_ v: some Encodable, _ key: String) { if let d = try? JSONEncoder().encode(v) { UserDefaults.standard.set(d, forKey: key) } }

    func save(_ p: Project) { if let i = boxes.firstIndex(where: { $0.id == p.id }) { boxes[i] = p } else { boxes.insert(p, at: 0) } }
    func has(_ p: Project) -> Bool { boxes.contains(p) }
}

/// The box on the table.
@MainActor @Observable final class Bench {
    var project: Project { didSet { if project.spec != oldValue.spec { rig = Rigs.of(project.spec) } } }
    private(set) var rig: Rig
    /// 0 is the flat sheet, 1 the finished box.
    var fold: Double
    var camera: Camera
    let info: StyleInfo

    init(_ p: Project) {
        info = Catalog.info(p.spec.style)
        var p = p; p.spec = Limits.fix(p.spec)
        project = p; rig = Rigs.of(p.spec); fold = info.show
        camera = Camera(yaw: info.yaw, pitch: 28)
    }
    var spec: BoxSpec {
        get { project.spec }
        set { project.spec = Limits.fix(newValue) }
    }
    var art: Art { get { project.art } set { project.art = newValue } }
    /// The step being done at this point of the folding.
    var step: Int { info.steps.firstIndex { fold <= $0.until + 0.001 } ?? info.steps.count - 1 }
    var size: V3 { Rigs.outside(spec) }
    var flat: V2 { Files.together(rig.pieces, outside: false).size }
}

/// Drafting a box takes a moment, so the last ones are kept.
@MainActor enum Rigs {
    private static var kept: [BoxSpec: Rig] = [:]
    static func of(_ s: BoxSpec) -> Rig {
        if let r = kept[s] { return r }
        if kept.count > 60 { kept.removeAll() }
        let r = Rig(Drafter.build(s))
        kept[s] = r
        return r
    }
    private static var printed: [String: Print] = [:]
    /// The pattern on the sheets of a box, or nothing when the paper is plain.
    static func print(_ s: BoxSpec, _ a: Art) -> Print? {
        guard a.motif != .none else { return nil }
        // the colour is not part of it
        let k = "\(s.hashValue) \(a.motif)"
        if let p = printed[k] { return p }
        if printed.count > 24 { printed.removeAll() }
        let p = Print(of(s), a)
        printed[k] = p
        return p
    }
    /// The finished box from outside. A drawer is shown half open but measured closed.
    static func outside(_ s: BoxSpec) -> V3 {
        let all = of(s).finished
        guard s.style == .drawer else { return all }
        return V3(all.x, s.d + 2 * s.stock.mm + 0.5, all.z)
    }
}

extension Catalog {
    /// The paper each box wears in the shop window.
    static func art(_ s: StyleID) -> Art {
        switch s {
        case .gift: Art(.blush, .dots, .white)
        case .drawer: Art(.navy, .stars, .cream)
        case .pillow: Art(.white, .stripes, .rose)
        case .bag: Art(.mint, .hearts, .white)
        case .hex: Art(.lilac, .terrazzo, .cream)
        case .round: Art(.sun, .waves, .white)
        case .tuck: Art(.cream, .terrazzo, .sage)
        case .mailer: Art(.kraft)
        case .tray: Art(.sage, .dots, .cream)
        case .divider: Art(.kraft)
        case .card: Art(.sky, .gingham, .white)
        case .pyramid: Art(.rose, .stars, .white)
        case .slice: Art(.white, .gingham, .rose)
        case .explosion: Art(.black, .hearts, .rose)
        case .popcorn: Art(.white, .stripes, .rose)
        case .cone: Art(.sun, .dots, .rose)
        case .envelope: Art(.kraft)
        }
    }
    static func fresh(_ s: StyleID) -> Project { Project(spec: info(s).start, art: art(s)) }
    static var free: Int { all.filter(\.free).count }
}

extension StyleID { var title: String { loc("style." + rawValue) } }
