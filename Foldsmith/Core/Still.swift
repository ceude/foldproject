import Foundation

/// A box somewhere on the table, as an order for a photograph.
public struct Stand: Hashable, Sendable {
    public var spec: BoxSpec, art: Art, fold: Double, x: Double, y: Double, z: Double, turn: Double
    public init(_ spec: BoxSpec, _ art: Art, fold: Double = 1, x: Double = 0, y: Double = 0, z: Double = 0, turn: Double = 0) {
        self.spec = spec; self.art = art; self.fold = fold; self.x = x; self.y = y; self.z = z; self.turn = turn
    }
}

extension Photo {
    public init(_ stands: [Stand], w: Int, h: Int, room: Box2? = nil, rig: (BoxSpec) -> Rig = { Rig(Drafter.build($0)) }, print: (Rig, Stand) -> Print? = { Print($0, $1.art) }) {
        self.init(stands.map { s in let r = rig(s.spec); return Prop(r, s.art, s.spec.stock, fold: s.fold, at: V3(s.x, s.y, s.z), turn: s.turn, print: print(r, s)) }, w: w, h: h, room: room)
    }
}
