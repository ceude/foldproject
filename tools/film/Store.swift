import Foundation
import FoldCore

/// The two pictures the App Store shows of the app itself: across the top of its page and among the search results.
/// Apple cuts them to fit the device, so what matters stays inside `safe`.
public enum Store {
    public struct Canvas: Sendable { public var name: String, w: Double, h: Double, safe: Box2 }
    public static let header = Canvas(name: "header", w: 3840, h: 1646, safe: Box2(V2(1097, 493), V2(2743, 1154)))
    public static let search = Canvas(name: "search", w: 3840, h: 2560, safe: Box2(V2(836, 765), V2(3004, 1795)))

    static func prop(_ s: Stand) -> Prop { let r = Rig(Drafter.build(s.spec)); return Prop(r, s.art, s.spec.stock, fold: s.fold, at: V3(s.x, s.y, s.z), turn: s.turn, print: Print(r, s.art)) }
    private static let low = BoxSpec(.gift, 170, 150, 74, lid: 30, stock: .board), top = Rig(Drafter.build(low)).finished.z + 0.6
    private static let yaw = 18.0
    /// `u` to the right and `v` away from the camera, in millimetres, for the camera of the header.
    private static func spot(_ u: Double, _ v: Double) -> (x: Double, y: Double) { let c = cos(yaw * .pi / 180), s = sin(yaw * .pi / 180); return (10 + u * c - v * s, 74 + u * s + v * c) }
    private static func far(_ spec: BoxSpec, _ art: Art, fold: Double = 1, _ u: Double, _ v: Double, turn: Double) -> Stand { let p = spot(u, v); return Stand(spec, art, fold: fold, x: p.x, y: p.y, turn: turn) }

    /// The boxes of the first page in the middle, where the opening leaves them, and others to both sides.
    static let table: [(name: String, prop: Prop)] = Opening.scene(Opening.seconds + 1) + [
        ("mailer", far(BoxSpec(.mailer, 190, 130, 56, stock: .eflute), Art(.kraft), fold: 0.86, -300, 30, turn: 40)),
        ("popcorn", far(BoxSpec(.popcorn, 90, 90, 130), Art(.white, .stripes, .rose), -476, 120, turn: 36)),
        ("hex", far(BoxSpec(.hex, 84, 0, 42, lid: 22, count: 6), Art(.lilac, .terrazzo, .cream), fold: 0.86, 262, -40, turn: 10)),
        ("drawer", far(BoxSpec(.drawer, 110, 150, 42), Art(.navy, .stars, .cream), fold: 0.9, 470, 30, turn: -20)),
        ("cone", far(BoxSpec(.card, 66, 22, 92), Art(.sky, .gingham, .white), 372, 96, turn: 30)),
        ("tray", far(BoxSpec(.tray, 150, 110, 34), Art(.sage, .dots, .cream), -590, -20, turn: 38)),
    ].map { ($0.0, prop($0.1)) } + [("flat", template(spot(-176, -190), 40))]

    /// The box of the icon as it comes off the paper.
    private static func template(_ p: (x: Double, y: Double), _ turn: Double, fold: Double = 0) -> Prop {
        let (rig, lines) = Opening.cross(1)
        var b = Prop(rig, Art(.sun), .card, fold: fold, at: V3(p.x, p.y, 0), turn: turn, print: lines); b.ink = Opening.table; b.through = true
        return b
    }
    /// And closed.
    static func yellow(_ at: V3, _ turn: Double) -> [(name: String, prop: Prop)] {
        let (rig, lines) = Opening.cross(1)
        var b = Prop(rig, Art(.sun), .card, fold: 1, at: at, turn: turn, print: lines); b.ink = Opening.table; b.through = true
        var l = Prop(Opening.lid, Art(.sun), .card, fold: 1, at: at + V3(0, 0, 0.6), turn: turn, print: nil); l.only = 1; l.through = true
        return [("box", b), ("lid", l)]
    }
    /// The same box as a template, half folded and closed.
    static let steps: [(name: String, prop: Prop)] = {
        var out = [(name: "flat", prop: template((-156, -4), 10)), (name: "half", prop: template((24, 0), 30, fold: 0.5))]
        out += yellow(V3(172, -4, 0), 28)
        for (name, s) in [
            ("large", Stand(BoxSpec(.gift, 170, 150, 74, lid: 30, stock: .board), Art(.rose), x: 362, y: 318, turn: 24)),
            ("bag", Stand(BoxSpec(.bag, 104, 58, 150, stock: .paper), Art(.blush, .stripes, .white), x: -400, y: 262, turn: -20)),
            ("pillow", Stand(BoxSpec(.pillow, 78, 27, 112), Art(.white, .dots, .rose), x: 318, y: -204, turn: 60)),
            ("pyramid", Stand(BoxSpec(.pyramid, 58, 0, 74, count: 4), Art(.navy, .stars, .cream), x: -330, y: -214, turn: 24)),
        ] { out.append((name, prop(s))) }
        return out
    }()

    /// `k` is the size against the finished picture.
    public static func shot(_ c: Canvas, _ k: Double) -> Photo {
        let head = c.name == "header"
        var p = Photo((head ? table : steps).map(\.prop), w: Int((c.w * k).rounded()), h: Int((c.h * k).rounded()))
        p.camera = head ? Camera(yaw: yaw, pitch: 23) : Camera(yaw: 0, pitch: 42); p.ground = .sheet(Opening.table)
        p.led = head ? Led(c: V3(10, 74, 80), scale: 2.75 * k, at: V2(1935, 770) * k, dist: 1500) : Led(c: V3(-10, 0, 10), scale: 4.55 * k, at: V2(1920, 1592) * k, dist: 1900)
        return p
    }
    public static func gaps(_ c: Canvas) -> [(pair: String, gap: Double)] { Touch.pairs(c.name == "header" ? table : steps) }
}
