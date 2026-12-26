import Foundation

/// Things that are folded from thin paper and stay flat.
extension Drafter {
    /// A corner cut off in a curve: from `p` around `m` to `n`.
    static func bent(_ p: V2, _ m: V2, _ n: V2, _ r: Double) -> [V2] {
        let q = min(r, (p - m).length * 0.45, (n - m).length * 0.45), a = m + (p - m).unit * q, b = m + (n - m).unit * q
        return (0...10).map { let x = Double($0) / 10; return a * ((1 - x) * (1 - x)) + m * (2 * x * (1 - x)) + b * (x * x) }
    }

    /// Four points that meet in the middle, as on an invitation.
    static func pointed(_ s: BoxSpec) -> Piece {
        var p = Piece("box")
        let w = s.w + 7, h = s.h + 6, r = p.root(center(w, h))
        func flap(_ l: Double, _ deep: Double, _ i: Double) -> [V2] {
            let a = V2(i, 0), b = V2(l - i, 0), c = V2(l / 2, deep)
            return [a, b] + bent(b, c, a, min(l, deep) * 0.22)
        }
        // The lower one is glued along its two slanted edges only, so nothing is marked on the sides: they show inside. Each one reaches a little past the middle; a point loses some of its length where it is rounded
        for (e, a) in [(1, 0.05), (3, 0.14)] { p.add(r, side: e, flap(h, w * 0.56 + 3, 0.6), fold: 180, a, a + 0.28, .flap, layer: e == 1 ? -1 : -2) }
        p.add(r, side: 0, flap(w, h * 0.6 + 4, 0.4), fold: 180, 0.46, 0.7, .flap, layer: -3)
        p.add(r, side: 2, flap(w, h * 0.6 + 4, 0.4), fold: 179.7, 0.74, 1, .flap, layer: -4)
        return p
    }

    /// Opens at the short end: for seeds, coins, cutlery or photographs.
    static func pocket(_ s: BoxSpec) -> Piece {
        var p = Piece("box")
        let w = s.w + 5, h = s.h + 5, r = p.root(center(w, h)), over = clamp(w * 0.14, 9, 18), low = clamp(h * 0.14, 11, 22), top = clamp(h * 0.2, 14, 40)
        // all glue is on what is folded in first
        p.add(r, side: 0, tab(w, low, 0.8, slant: 0.4), fold: 180, 0.05, 0.22, .glue, layer: -1)
        let one = p.add(r, side: 1, rect(h, w * 0.5 - over / 2, 0.2), fold: 180, 0.2, 0.42, layer: -2)
        p.add(one, side: 2, rect(h - 0.4, over, 0), fold: 0, 0.2, 0.42, .glue, layer: -2, soft: true)
        p.add(r, side: 3, rect(h, w * 0.5 + over / 2 - 1, 0.2), fold: 180, 0.48, 0.72, layer: -3)
        p.add(r, side: 2, tongue(w, top, 0.8), fold: 179.7, 0.76, 1, .flap, layer: -4)
        return p
    }

    /// A small book without pages: the cover tucks in behind a strip at the bottom.
    static func matchbook(_ s: BoxSpec) -> Piece {
        var p = Piece("box")
        let t = s.stock.mm, w = s.w, d = s.d + 2 * t, h = s.h + t, lip = clamp(h * 0.22, 9, 20)
        let back = p.root(center(w, h)), foot = p.add(back, side: 0, rect(w, d + t + 0.75), fold: 90, 0.08, 0.32)
        p.add(foot, side: 2, rect(w, lip), fold: 90, 0.2, 0.44)
        let top = p.add(back, side: 2, rect(w, d - 0.2), fold: 90, 0.6, 0.86)
        let cover = p.add(top, side: 2, rect(w, h - 0.8 - t, 0.5), fold: 90, 0.7, 1)
        p.panels[cover].held = (min(24, 190 / h * 8), 0.72, 1)
        return p
    }

    /// Two halves, each with a pocket.
    static func folder(_ s: BoxSpec) -> Piece {
        var p = Piece("box")
        let t = s.stock.mm, w = s.w + 6, h = s.h + 5, deep = clamp(h * 0.36, 16, 110), g = clamp(w * 0.07, 6, 15)
        // the spine runs through the middle; the left half stays on the table
        let back = p.root([V2(-w, -h / 2), V2(0, -h / 2), V2(0, h / 2), V2(-w, h / 2)])
        // creased twice, so that there is room for what is inside
        let spine = p.add(back, side: 1, rect(h, max(3.2, 5 * t + 2.2)), fold: 90, 0.74, 1), front = p.add(spine, side: 2, rect(h, w), fold: 87, 0.7, 0.98)
        for (half, side) in [(back, 0), (front, 1)] {
            // the inner corner is cut back a little, so that it closes
            let slope = min(deep * 0.12, 7), shape = half == back ? [V2(1, 0), V2(w, 0), V2(w, deep), V2(1 + slope, deep)] : [V2(0, 0), V2(w - 1, 0), V2(w - 1 - slope, deep), V2(0, deep)]
            p.add(half, side: side, shape, fold: 179.7, 0.24, 0.46, .face, layer: -1.6)
            // a tab on the outer edge of the half goes in under the pocket
            p.add(half, side: half == back ? 3 : 2, half == back ? [V2(1, 0), V2(deep - 1.5, 0), V2(deep - 1.5 - g * 0.6, g), V2(1 + g * 0.4, g)] : [V2(h - deep + 1.5, 0), V2(h - 1, 0), V2(h - 1 - g * 0.4, g), V2(h - deep + 1.5 + g * 0.6, g)],
                  fold: 179.8, 0.05, 0.22, .glue, layer: -0.8)
        }
        return p
    }
}
