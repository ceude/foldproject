import SwiftUI

extension CGPoint { init(_ v: V2) { self.init(x: v.x, y: v.y) } }
extension V2 { init(_ s: CGSize) { self.init(Double(s.width), Double(s.height)) } }

extension Path {
    init(_ shapes: [[V2]], closed: Bool) {
        self.init()
        for s in shapes where s.count > 1 { addLines(s.map { CGPoint($0) }); if closed { closeSubpath() } }
    }
}

/// The flat template on a mat with a real centimetre (or inch) grid: magenta is cut, cyan is folded.
struct NetPicture: View {
    var pieces: [Piece]
    var paper: Paper
    var unit: Unit
    /// Leaves room for controls over the picture.
    var insets = EdgeInsets(top: 24, leading: 40, bottom: 24, trailing: 24)
    var perforate = false
    var body: some View {
        let (pieces, paper, unit, insets, perforate) = (pieces, paper, unit, insets, perforate)
        Canvas { g, size in
            let t = Files.together(pieces, outside: false)
            let room = CGSize(width: size.width - insets.leading - insets.trailing, height: size.height - insets.top - insets.bottom)
            guard room.width > 20, room.height > 20, t.size.x > 0, t.size.y > 0 else { return }
            let k = min(room.width / t.size.x, room.height / t.size.y)
            let o = CGPoint(x: insets.leading + (room.width - t.size.x * k) / 2, y: insets.top + (room.height - t.size.y * k) / 2)
            func at(_ v: V2) -> CGPoint { CGPoint(x: o.x + v.x * k, y: o.y + v.y * k) }
            func path(_ l: [[V2]]) -> Path { Path { p in for s in l where s.count > 1 { let closed = s.count > 3 && s.first == s.last; p.addLines((closed ? Array(s.dropLast()) : s).map(at)); if closed { p.closeSubpath() } } } }

            // the grid starts at the corner of the template, so it can be read off
            let cell = (unit == .inch ? 25.4 : 10) * k, thin = cell > 7
            var fine = Path(), strong = Path()
            let first = (x: Int((-o.x / cell).rounded(.down)), y: Int((-o.y / cell).rounded(.down)))
            for i in first.x...Int((size.width - o.x) / cell) + 1 where thin || i % 5 == 0 {
                let x = o.x + CGFloat(i) * cell; if i % 5 == 0 { strong.move(to: CGPoint(x: x, y: 0)); strong.addLine(to: CGPoint(x: x, y: size.height)) } else { fine.move(to: CGPoint(x: x, y: 0)); fine.addLine(to: CGPoint(x: x, y: size.height)) }
            }
            for i in first.y...Int((size.height - o.y) / cell) + 1 where thin || i % 5 == 0 {
                let y = o.y + CGFloat(i) * cell; if i % 5 == 0 { strong.move(to: CGPoint(x: 0, y: y)); strong.addLine(to: CGPoint(x: size.width, y: y)) } else { fine.move(to: CGPoint(x: 0, y: y)); fine.addLine(to: CGPoint(x: size.width, y: y)) }
            }
            g.stroke(fine, with: .color(Theme.matLine.opacity(0.45)), lineWidth: 0.5)
            g.stroke(strong, with: .color(Theme.matLine), lineWidth: 0.8)
            for i in 0...Int(t.size.x * k / cell) + 1 where i % 5 == 0 { g.draw(Text("\(i)").font(.ruler(12, .medium, .caption2)).foregroundStyle(Theme.onMat.opacity(0.75)), at: CGPoint(x: o.x + CGFloat(i) * cell + 3, y: o.y - 4), anchor: .bottomLeading) }
            for i in 1...max(1, Int(t.size.y * k / cell) + 1) where i % 5 == 0 { g.draw(Text("\(i)").font(.ruler(12, .medium, .caption2)).foregroundStyle(Theme.onMat.opacity(0.75)), at: CGPoint(x: o.x - 4, y: o.y + CGFloat(i) * cell + 1), anchor: .topTrailing) }

            let sheet = path(t.cuts.filter { $0.count > 3 && $0.first == $0.last })
            g.drawLayer { l in l.addFilter(.blur(radius: 5)); l.opacity = 0.3; l.translateBy(x: 0, y: 3); l.fill(sheet, with: .color(.black), style: FillStyle(eoFill: true)) }
            g.fill(sheet, with: .color(Color(rgb: paper.inside)), style: FillStyle(eoFill: true))
            g.stroke(path(t.folds), with: .color(perforate ? Theme.cut : Theme.crease), style: StrokeStyle(lineWidth: 1.3, lineCap: .butt, dash: perforate ? [3, 3] : [6, 3.5]))
            g.stroke(path(t.cuts), with: .color(Theme.cut), style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round))
        }
        .accessibilityHidden(true)
    }
}

/// One page as it leaves the printer.
struct PagePicture: View {
    var page: Page
    var body: some View {
        let page = page
        Canvas { g, size in
            let k = size.width / page.size.x
            func at(_ v: V2) -> CGPoint { CGPoint(x: v.x * k, y: v.y * k) }
            func path(_ l: [[V2]], closed: Bool) -> Path { Path { p in for s in l where s.count > 1 { p.addLines(s.map(at)); if closed { p.closeSubpath() } } } }
            var clipped = g
            clipped.clip(to: Path(CGRect(x: page.frame.min.x * k, y: page.frame.min.y * k, width: page.frame.w * k, height: page.frame.h * k)))
            for m in page.marks {
                switch m {
                case .paint(let s, let c, let o, let inside):
                    var l = clipped
                    l.clip(to: path(inside, closed: true))
                    l.fill(path(s, closed: true), with: .color(Color(rgb: c).opacity(o)))
                case .glue(let s): clipped.fill(path([s], closed: true), with: .color(.black.opacity(0.13)))
                case .fold(let s): g.stroke(path([s], closed: false), with: .color(Theme.crease), style: StrokeStyle(lineWidth: 0.8, dash: [3, 2]))
                case .cut(let s): g.stroke(path([s], closed: false), with: .color(Theme.ink), lineWidth: 0.9)
                case .guide(let s): g.stroke(path([s], closed: false), with: .color(Theme.soft.opacity(0.5)), lineWidth: 0.5)
                case .cross(let c): g.stroke(path([[c - V2(3, 0), c + V2(3, 0)], [c - V2(0, 3), c + V2(0, 3)]], closed: false), with: .color(Theme.soft), lineWidth: 0.5)
                case .text: break
                }
            }
        }
        .background(Color.white, ignoresSafeAreaEdges: [])
        .aspectRatio(page.size.x / page.size.y, contentMode: .fit)
    }
}

/// The edge of the material, three times as thick as it is.
struct StockEdge: View {
    var stock: Stock
    var body: some View {
        let stock = stock
        Canvas { g, size in
            let t = max(1.4, stock.mm * 3 * 1.9), y = size.height / 2, w = size.width
            let liner = stock == .kraft || stock == .eflute || stock == .bflute ? Color(rgb: Paper.kraft.rgb) : stock == .board ? Color(rgb: RGB(0x9AA19E)) : Color(rgb: RGB(0xB9C4C0))
            if stock == .eflute || stock == .bflute {
                let len: CGFloat = stock == .eflute ? 7 : 12
                var wave = Path()
                for i in 0...Int(w) { let x = CGFloat(i), turn = Double(x / len) * 2 * Double.pi, p = CGPoint(x: x, y: y + CGFloat(sin(turn)) * (t / 2 - 1)); if i == 0 { wave.move(to: p) } else { wave.addLine(to: p) } }
                g.stroke(wave, with: .color(liner), lineWidth: 1.2)
                for s in [-1.0, 1.0] { g.fill(Path(CGRect(x: 0, y: y + s * t / 2 - 0.9, width: w, height: 1.8)), with: .color(liner)) }
            } else { g.fill(Path(CGRect(x: 0, y: y - t / 2, width: w, height: t)), with: .color(liner)) }
        }
        .accessibilityHidden(true)
    }
}
