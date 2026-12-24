import Foundation
import FoldCore

/// The film at the start of the app: the template of the icon folds along its dashes, the lid settles on it, and the camera draws back while the other boxes come down around it.
/// Nothing may go through anything else; the tests measure it.
public enum Opening {
    public static let table = RGB(0x1B5A50), seconds = 2.95

    /// How the picture is cut: upright for a phone, square for a tablet.
    public struct Cut: Sendable {
        /// Points of the screen. `head` of them lie above the top of the screen, for a film that is shifted at the start.
        public var w: Double, h: Double, head: Double
        /// The template at the start and the group at the end: points per millimetre, and where their middle lies, from the top of the screen.
        public var near: Double, start: V2, far: Double, end: V2
    }
    public static let tall = Cut(w: 390, h: 850, head: 0, near: 1.75, start: V2(195, 425), far: 1.02, end: V2(189, 278))
    public static let wide = Cut(w: 1376, h: 1500, head: 110, near: 2.5, start: V2(688, 590), far: 1.5, end: V2(680, 318))

    struct Actor { var name: String, s: Stand, rig: Rig, print: Print?, from: Double, to: Double, begin: Double }
    private static func actor(_ name: String, _ s: Stand, _ from: Double, _ to: Double, begin: Double) -> Actor {
        let r = Rig(Drafter.build(s.spec))
        return Actor(name: name, s: s, rig: r, print: Print(r, s.art), from: from, to: to, begin: begin)
    }
    private static let low = BoxSpec(.gift, 170, 150, 74, lid: 30, stock: .board), top = Rig(Drafter.build(low)).finished.z + 0.6
    static let cast: [Actor] = [
        actor("large", Stand(low, Art(.rose), x: -38, y: 152, turn: 12), 1.12, 2.3, begin: 1),
        actor("bag", Stand(BoxSpec(.bag, 104, 58, 176, stock: .paper), Art(.blush, .stripes, .white), x: 128, y: 88, turn: -12), 1.26, 2.42, begin: 0.55),
        actor("pyramid", Stand(BoxSpec(.pyramid, 58, 0, 74, count: 4), Art(.navy, .stars, .cream), x: -106, y: -22, turn: 24), 1.4, 2.56, begin: 0.5),
        actor("pillow", Stand(BoxSpec(.pillow, 78, 27, 112), Art(.white, .dots, .rose), x: 118, y: -44, turn: 62), 1.52, 2.68, begin: 0.55),
        actor("round", Stand(BoxSpec(.round, 122, 0, 52, lid: 20), Art(.cream, .waves, .rose), x: -44, y: 152, z: top, turn: 30), 1.66, 2.84, begin: 1),
    ]
    private static let across = 78.0, high = 50.0, lid = Rig(Drafter.build(BoxSpec(.gift, across, across, high, lid: 20)))

    static func part(_ t: Double, _ a: Double, _ b: Double) -> Double { min(1, max(0, (t - a) / (b - a))) }
    static func soft(_ x: Double) -> Double { x * x * x * (x * (6 * x - 15) + 10) }
    static func mix(_ a: Double, _ b: Double, _ k: Double) -> Double { a + (b - a) * k }

    /// The template of the icon with the dashes that are drawn so far.
    static func cross(_ dashes: Double) -> (Rig, Print?) {
        var box = Piece("cross")
        let h = across / 2, root = box.root([V2(-h, -h), V2(h, -h), V2(h, h), V2(-h, h)])
        for k in 0..<4 { let late = Double(k % 2) * 0.12; box.add(root, side: k, [V2(0, 0), V2(across, 0), V2(across, high), V2(0, high)], fold: -90, late, 0.88 + late) }
        box.stand = 180; box.stood = true
        let rig = Rig([box]), sides = box.panels.dropFirst()
        let lines = Print(rig) { _, _, _ in
            var all: [[V2]] = []
            for (n, q) in sides.enumerated() {
                let a = q.hinge.0, d = q.hinge.1 - a, u = d.unit, side = u.left * 2.3, one = d.length / 10.2
                for i in 0..<5 {
                    let from = (Double(n) + Double(i) / 5) / 4, born = part(dashes, from, from + 0.05)
                    if born <= 0.02 { continue }
                    let s = a + u * (one * (0.6 + Double(i) * 2)), e = s + u * (one * born)
                    all.append([s - side, e - side, e + side, s + side])
                }
            }
            return (all, [])
        }
        return (rig, lines)
    }

    /// Everything that is on the table (or above it) at a moment.
    static func scene(_ t: Double) -> [(name: String, prop: Prop)] {
        var all: [(name: String, prop: Prop)] = []
        let (rig, lines) = cross(part(t, 0.02, 0.5)), turn = mix(0, -20, soft(part(t, 0.6, 2.5))), fall = part(t, 0.98, 2.1)
        var b = Prop(rig, Art(.sun), .card, fold: soft(part(t, 0.36, 1.42)), turn: turn, print: lines)
        b.ink = table; b.through = true
        all.append(("box", b))
        if fall > 0 { // sinks on its own air at the end, as a lid does
            var l = Prop(lid, Art(.sun), .card, fold: 1, at: V3(0, 0, 0.6 + 230 * pow(1 - fall, 2.6)), turn: turn, print: nil)
            l.only = 1; l.through = true
            all.append(("lid", l))
        }
        for c in cast where t > c.from {
            let u = part(t, c.from, c.to), f = c.begin + (c.s.fold - c.begin) * (1 - pow(1 - u, 1.6)), z = c.s.z + 460 * pow(1 - u, 2.6)
            all.append((c.name, Prop(c.rig, c.s.art, c.s.spec.stock, fold: f, at: V3(c.s.x, c.s.y, z), turn: c.s.turn, print: c.print)))
        }
        return all
    }

    /// One picture of the film; `k` is points of the picture per point of the screen.
    public static func shot(_ t: Double, _ cut: Cut, _ k: Double) -> Photo {
        var p = Photo(scene(t).map(\.prop), w: Int(cut.w * k), h: Int(cut.h * k))
        let m = soft(part(t, 0.7, 2.75)), tilt = soft(part(t, 0.2, 2.1)), look = V3(10, 74, 80) * m
        p.camera = Camera(yaw: mix(45, 18, soft(part(t, 0.2, 2.6))), pitch: mix(74, 23, tilt)); p.ground = .sheet(table)
        p.led = Led(c: look, scale: cut.near * pow(cut.far / cut.near, m) * k, at: V2(mix(cut.start.x, cut.end.x, m), mix(cut.start.y, cut.end.y, m) + cut.head) * k, dist: mix(1000, 994, m))
        return p
    }
}

/// The group on the page with the offer.
public enum Still {
    /// Boxes that come with the full version.
    public static let paid: [Stand] = [
        Stand(BoxSpec(.mailer, 190, 130, 56, stock: .eflute), Art(.kraft), fold: 0.86, x: -36, y: 74, turn: 4),
        Stand(BoxSpec(.round, 92, 0, 62, lid: 24), Art(.sun, .waves, .white), x: 128, y: 8),
        Stand(BoxSpec(.hex, 84, 0, 42, lid: 22, count: 6), Art(.lilac, .terrazzo, .cream), fold: 0.86, x: 62, y: -66, turn: 10),
        Stand(BoxSpec(.drawer, 66, 92, 26), Art(.navy, .stars, .cream), x: -76, y: -72, turn: -38),
        Stand(BoxSpec(.slice, 84, 0, 48, count: 8), Art(.white, .gingham, .rose), x: -160, y: -26, turn: 30),
    ]
}
