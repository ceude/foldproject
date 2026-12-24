import Foundation

/// A box somewhere on the table, as an order for a photograph.
public struct Stand: Hashable, Sendable {
    public var spec: BoxSpec, art: Art, fold: Double, x: Double, y: Double, z: Double, turn: Double
    public init(_ spec: BoxSpec, _ art: Art, fold: Double = 1, x: Double = 0, y: Double = 0, z: Double = 0, turn: Double = 0) {
        self.spec = spec; self.art = art; self.fold = fold; self.x = x; self.y = y; self.z = z; self.turn = turn
    }
}

/// Boxes arranged for a picture.
public enum Still {
    /// The first thing people see: a stack of presents and what goes with it.
    public static let window: [Stand] = {
        let low = BoxSpec(.gift, 170, 150, 74, lid: 30, stock: .board), mid = BoxSpec(.round, 122, 0, 52, lid: 20), top = BoxSpec(.gift, 62, 62, 40, lid: 18)
        let a = Rig(Drafter.build(low)).finished.z, b = Rig(Drafter.build(mid)).finished.z
        return [
            Stand(low, Art(.rose), x: -30, y: 30, turn: 14),
            Stand(mid, Art(.cream, .waves, .rose), x: -34, y: 32, z: a + 0.6, turn: 30),
            Stand(top, Art(.sun), fold: 0.88, x: -36, y: 30, z: a + b + 1.2, turn: -24),
            Stand(BoxSpec(.bag, 104, 58, 176, stock: .paper), Art(.blush, .stripes, .white), x: 118, y: 62, turn: -12),
            Stand(BoxSpec(.pillow, 78, 27, 112), Art(.white, .dots, .rose), x: 92, y: -72, turn: 62),
            Stand(BoxSpec(.pyramid, 58, 0, 74, count: 4), Art(.navy, .stars, .cream), x: -78, y: -104, turn: 24),
        ]
    }()

    /// The box on the icon.
    public static let icon = [Stand(BoxSpec(.gift, 100, 100, 62, lid: 34), Art(.rose), fold: 0.87)]

    /// Boxes that come with the full version.
    public static let paid: [Stand] = [
        Stand(BoxSpec(.mailer, 190, 130, 56, stock: .eflute), Art(.kraft), fold: 0.86, x: -36, y: 74, turn: 4),
        Stand(BoxSpec(.round, 92, 0, 62, lid: 24), Art(.sun, .waves, .white), x: 116, y: 26),
        Stand(BoxSpec(.hex, 84, 0, 42, lid: 22, count: 6), Art(.lilac, .terrazzo, .cream), fold: 0.86, x: 62, y: -66, turn: 10),
        Stand(BoxSpec(.drawer, 66, 92, 26), Art(.navy, .stars, .cream), x: -76, y: -72, turn: -38),
        Stand(BoxSpec(.slice, 84, 0, 48, count: 8), Art(.white, .gingham, .rose), x: -148, y: -22, turn: 30),
    ]
}

extension Photo {
    public init(_ stands: [Stand], w: Int, h: Int, room: Box2? = nil, rig: (BoxSpec) -> Rig = { Rig(Drafter.build($0)) }, print: (Rig, Stand) -> Print? = { Print($0, $1.art) }) {
        self.init(stands.map { s in let r = rig(s.spec); return Prop(r, s.art, s.spec.stock, fold: s.fold, at: V3(s.x, s.y, s.z), turn: s.turn, print: print(r, s)) }, w: w, h: h, room: room)
    }
}
