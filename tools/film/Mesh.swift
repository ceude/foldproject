import Foundation
import FoldCore

/// The boxes of the New Year film as numbers, for a renderer that knows light: every panel flat, where it is at every moment of the folding, and what is printed on it.
public enum Mesh {
    /// A box, what is printed on it, and how many moments of its folding are wanted.
    public static let yule: [(name: String, spec: BoxSpec, art: Art, moments: Int)] = [
        ("car", BoxSpec(.gift, 150, 96, 64, lid: 30), Art(.navy, .stars, .sun), 120),
        ("cookies", BoxSpec(.house, 112, 92, 74, lid: 50, window: .heart), Art(.kraft, .dots, .white), 120),
        ("candle", BoxSpec(.star, 190, 0, 92, lid: 34, count: 5), Art(.sun, .dots, .white), 120),
        ("ring", BoxSpec(.heart, 58, 0, 34, lid: 16), Art(.rose, .hearts, .white), 120),
        ("hex", BoxSpec(.hex, 118, 0, 60, lid: 30, count: 6), Art(.white, .stars, .rose), 1),
        ("drawer", BoxSpec(.drawer, 96, 132, 40), Art(.rose, .stripes, .white), 1),
        ("cracker", BoxSpec(.cracker, 50, 0, 130), Art(.sky, .stars, .white), 1),
        ("pyramid", BoxSpec(.pyramid, 92, 0, 120, count: 4), Art(.white, .gingham, .rose), 1),
        ("chest", BoxSpec(.chest, 120, 82, 48, lid: 34), Art(.lilac, .dots, .white), 1),
    ]
    /// The boxes of the film about the brown parcel.
    public static let parcel: [(name: String, spec: BoxSpec, art: Art, moments: Int)] = [
        ("gift", BoxSpec(.gift, 88, 64, 36, lid: 21), Art(.blush, .dots, .white), 120),
        ("hex", BoxSpec(.hex, 76, 0, 80, lid: 34, count: 6), Art(.lilac, .stars, .white), 120),
        ("drawer", BoxSpec(.drawer, 98, 142, 32), Art(.navy, .stars, .sun), 120),
        ("round", BoxSpec(.round, 84, 0, 40, lid: 20), Art(.sun, .waves, .white), 120),
    ]
    /// Seven boxes, each of them from one sheet of paper (A4 or Letter).
    public static let diy: [(name: String, spec: BoxSpec, art: Art, moments: Int)] = [
        ("gift", BoxSpec(.gift, 88, 64, 36, lid: 21), Art(.blush, .dots, .white), 240),
        ("pillow", BoxSpec(.pillow, 74, 28, 122), Art(.navy, .stars, .sun), 240),
        ("popcorn", BoxSpec(.popcorn, 46, 46, 72, lid: 13), Art(.white, .stripes, .rose), 240),
        ("pyramid", BoxSpec(.pyramid, 60, 0, 62, count: 4), Art(.mint, .waves, .white), 240),
        ("cracker", BoxSpec(.cracker, 42, 0, 104), Art(.sun, .dots, .white), 240),
        ("milk", BoxSpec(.milk, 52, 52, 62), Art(.sky, .dots, .white), 240),
        ("house", BoxSpec(.house, 60, 50, 42, lid: 29, window: .heart), Art(.white, .hearts, .rose), 240),
    ]
    /// Where a panel is, from its corners: the origin of the flat sheet, its two directions and the inside.
    static func frame(_ flat: [V2], _ at: [V3]) -> [V3] {
        let i = flat.indices.dropFirst(2).max { abs((flat[1] - flat[0]).cross(flat[$0] - flat[0])) < abs((flat[1] - flat[0]).cross(flat[$1] - flat[0])) }!
        let d1 = flat[1] - flat[0], d2 = flat[i] - flat[0], D1 = at[1] - at[0], D2 = at[i] - at[0], det = d1.cross(d2)
        let x = (D1 * d2.y - D2 * d1.y) * (1 / det), y = (D2 * d1.x - D1 * d2.x) * (1 / det)
        return [at[0] - x * flat[0].x - y * flat[0].y, x, y, x.cross(y)]
    }
    public static func json(_ spec: BoxSpec, _ art: Art, moments n: Int) -> [String: Any] {
        func pt(_ v: V2) -> [Double] { [v.x, v.y] }
        func pt(_ v: V3) -> [Double] { [v.x, v.y, v.z] }
        func hex(_ c: RGB) -> [Double] { [c.r, c.g, c.b] }
        let rig = Rig(Drafter.build(spec)), scale = Photo.motifScale(rig), stock = spec.stock
        let pieces: [[String: Any]] = rig.pieces.map { p in
            let panels: [[String: Any]] = p.panels.map { q in
                ["poly": q.poly.map(pt), "holes": q.holes.map { $0.map(pt) }, "layer": q.layer * Panel.pile, "parent": q.parent, "hinge": [pt(q.hinge.0), pt(q.hinge.1)], "soft": q.soft, "part": "\(q.part)", "folds": q.angle != 0 || !q.track.isEmpty]
            }
            let b = p.bounds, s = art.shapes(over: b, scale: scale)
            return ["name": p.name, "panels": panels, "box": [b.min.x, b.min.y, b.max.x, b.max.y], "solid": s.solid.map { $0.map(pt) }, "faint": s.soft.map { $0.map(pt) }]
        }
        let frames: [Any] = (0...n).map { k in zip(rig.pieces, rig.panels(at: Double(k) / Double(n), hand: stock.hand)).map { zip($0.panels, $1).map { frame($0.poly, $1).map(pt) } } }
        return ["style": spec.style.rawValue, "t": stock.drawn, "paper": hex(art.paper.rgb), "ink": hex(art.ink.rgb), "inside": hex(art.paper.inside), "kraft": art.paper == .kraft, "pieces": pieces, "frames": frames]
    }
}
