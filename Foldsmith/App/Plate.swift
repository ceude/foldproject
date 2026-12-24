import SwiftUI

/// A finished picture of a box that the app carries, so there is never a moment without it: where the box is in the picture, in pixels.
struct Plate: Sendable {
    var w: CGFloat, h: CGFloat, x: CGFloat, y: CGFloat, wide: CGFloat, high: CGFloat
    static func of(_ name: String) -> Plate { all[name] ?? Plate(w: 1, h: 1, x: 0, y: 0, wide: 1, high: 1) }
    /// Points for every pixel when the box fills this room.
    func fit(_ room: CGSize) -> CGFloat { min(room.width / wide, room.height / high) }
}

/// The box stands in the middle on the lower edge. Its shadow falls outside of the view.
struct PlateView: View {
    var name: String
    var middle = false
    var body: some View {
        let p = Plate.of(name)
        GeometryReader { g in
            let k: CGFloat = p.fit(g.size), free: CGFloat = g.size.height - p.high * k
            let x: CGFloat = (g.size.width - p.wide * k) / 2 - p.x * k, y: CGFloat = (middle ? free / 2 : free) - p.y * k
            Album.picture("box-" + name).resizable().interpolation(.high).frame(width: p.w * k, height: p.h * k).offset(x: x, y: y)
        }
        .accessibilityHidden(true)
    }
}
