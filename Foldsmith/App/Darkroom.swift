import SwiftUI

/// Everything a photograph depends on.
struct Order: Hashable, Sendable {
    var stands: [Stand]
    var camera = Camera()
    var ground = Ground.clear
    var size = CGSize.zero
    /// Kept free of boxes, for words and buttons over the picture.
    var top = 0.0, side = 0.0, bottom = 0.0
    /// What is covered on the right, besides.
    var right = 0.0
    var margin = 0.08
    /// Gray tabs where the glue goes.
    var guide = false
    /// How far from its edge a long shadow runs out.
    var fade = 0.0
    /// The same boxes seen the same way, only in another size.
    func shows(_ o: Order) -> Bool { stands == o.stands && camera == o.camera && ground == o.ground }
}

/// Takes the pictures. While something moves they are quick and a little soft; what stays is developed properly, away from the main thread.
@MainActor enum Darkroom {
    private static var album: [(order: Order, image: Image)] = []
    private static let room = DispatchQueue(label: "darkroom", qos: .userInitiated)
    /// Points of the quick picture per point on the screen. Slower phones settle on fewer.
    private static var sharp = 1.5

    private static func photo(_ o: Order, _ k: Double, fine: Bool) -> Photo {
        let wide: Double = Double(o.size.width) * k, tall: Double = Double(o.size.height) * k, w = max(8, Int(wide)), h = max(8, Int(tall))
        let right: Double = Double(w) - (o.side + o.right) * k, bottom: Double = Double(h) - o.bottom * k
        let room = Box2(V2(o.side * k, o.top * k), V2(right, bottom))
        var p = Photo(o.stands, w: w, h: h, room: room, rig: Rigs.of, print: { _, s in Rigs.print(s.spec, s.art) })
        p.camera = o.camera; p.ground = o.ground; p.margin = o.margin; p.fine = fine; p.fade = Int(o.fade * k)
        for i in p.props.indices { p.props[i].guide = o.guide }
        return p
    }
    static func quick(_ o: Order) -> Image {
        let t = Date(), r = photo(o, sharp, fine: false).take(), ms = Date().timeIntervalSince(t) * 1000
        if ms > 13 { sharp = max(0.8, sharp * 0.93) } else if ms < 8 { sharp = min(2, sharp * 1.03) }
        return Image(raster: r)
    }
    static func kept(_ o: Order) -> Image? { album.last { $0.order == o }?.image }
    /// The picture at full sharpness. `keep` puts it into the album, for pages that come back.
    static func develop(_ o: Order, _ density: Double, keep: Bool) async -> Image? {
        if let i = kept(o) { return i }
        let p = photo(o, min(3, density), fine: true)
        // what nobody waits for any more is not even begun
        let stop = Stop()
        let r: Raster? = await withTaskCancellationHandler {
            await withCheckedContinuation { c in room.async { c.resume(returning: stop.called ? nil : p.take()) } }
        } onCancel: { stop.call() }
        guard let r, !Task.isCancelled || keep else { return nil }
        let i = Image(raster: r)
        if keep { album.append((o, i)); if album.count > 36 { album.removeFirst(8) } }
        return i
    }
    /// For drawing without waiting.
    static func now(_ o: Order, _ density: Double) -> Image {
        if let i = kept(o) { return i }
        let i = Image(raster: photo(o, min(3, density), fine: true).take())
        album.append((o, i)); if album.count > 60 { album.removeFirst(20) }
        return i
    }
}

/// Says from any thread that a picture is no longer needed.
private final class Stop: @unchecked Sendable {
    private let lock = NSLock()
    private var off = false
    var called: Bool { lock.lock(); defer { lock.unlock() }; return off }
    func call() { lock.lock(); off = true; lock.unlock() }
}

/// A photograph that follows the finger: it folds when `fold` is animated and turns with `camera`.
struct BoxPhoto: View, Animatable {
    var project: Project
    var fold: Double
    var camera = Camera()
    var ground = Ground.mat(cell: 10)
    var top = 0.0, side = 0.0, bottom = 0.0, right = 0.0
    var margin = 0.08
    var guide = false
    @State private var ready: (order: Order, image: Image)?
    @Environment(\.displayScale) private var density
    var animatableData: Double { get { fold } set { fold = newValue } }

    var body: some View {
        GeometryReader { g in
            let o = Order(stands: [Stand(project.spec, project.art, fold: fold)], camera: camera, ground: ground, size: g.size, top: top, side: side, bottom: bottom, right: right, margin: margin, guide: guide)
            if g.size.width > 10, g.size.height > 10 {
                picture(o).resizable().interpolation(.high).frame(width: g.size.width, height: g.size.height)
                    .task(id: o) {
                        guard ready?.order != o, (try? await Task.sleep(for: .milliseconds(110))) != nil, let i = await Darkroom.develop(o, Double(density), keep: false) else { return }
                        ready = (o, i)
                    }
            }
        }
        .accessibilityHidden(true)
    }
    private func picture(_ o: Order) -> Image {
        if Preview.on { return Darkroom.now(o, Double(density)) }
        if Cue.rolling { return Darkroom.now(o, 2.4) }
        if let r = ready, r.order == o { return r.image }
        return Darkroom.quick(o)
    }
}

/// A photograph that stays as it is, of boxes on nothing but their shadow.
struct StillPhoto: View {
    var stands: [Stand]
    var camera = Camera()
    var top = 0.0, side = 0.0, bottom = 0.0
    var margin = 0.08, fade = 0.0
    @State private var ready: (order: Order, image: Image)?
    @Environment(\.displayScale) private var density
    var body: some View {
        GeometryReader { g in
            let o = Order(stands: stands, camera: camera, ground: .clear, size: g.size, top: top, side: side, bottom: bottom, margin: margin, fade: fade)
            ZStack {
                Color.clear
                if g.size.width > 10, g.size.height > 10, let p = picture(o) {
                    p.image.resizable().interpolation(.high).frame(width: p.size.width, height: p.size.height)
                        .frame(width: g.size.width, height: g.size.height).clipped().transition(.opacity)
                }
            }
            .task(id: o) {
                guard g.size.width > 10, ready?.order != o else { return }
                // a page being pulled changes its size all the time: wait until it rests
                if ready != nil, (try? await Task.sleep(for: .milliseconds(180))) == nil { return }
                guard let i = await Darkroom.develop(o, Double(density), keep: true) else { return }
                withAnimation(.easeOut(duration: 0.3)) { ready = (o, i) }
            }
        }
        .clipped()
        .accessibilityHidden(true)
    }
    /// The picture and how large to draw it.
    private func picture(_ o: Order) -> (image: Image, size: CGSize)? {
        if Preview.on { return (Darkroom.now(o, Double(density)), o.size) }
        if let r = ready, r.order == o { return (r.image, o.size) }
        if let i = Darkroom.kept(o) { return (i, o.size) }
        // never an empty page: the last picture stays and covers the new size until the next one is there
        guard let r = ready, r.order.shows(o) else { return nil }
        let was: CGSize = r.order.size, k: CGFloat = max(o.size.width / was.width, o.size.height / was.height)
        return (r.image, CGSize(width: was.width * k, height: was.height * k))
    }
}
