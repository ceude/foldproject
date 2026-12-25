import SwiftUI

extension CGPoint { init(_ v: V2) { self.init(x: v.x, y: v.y) } }
extension V2 { init(_ s: CGSize) { self.init(Double(s.width), Double(s.height)) } }

extension Path {
    init(_ shapes: [[V2]], closed: Bool) {
        self.init()
        for s in shapes where s.count > 1 { addLines(s.map { CGPoint($0) }); if closed { closeSubpath() } }
    }
}

/// Where a template lies in its picture. Everything here is in points of the screen.
private struct Plot {
    var k: CGFloat, x: CGFloat, y: CGFloat
    /// The template in the middle of the room that is left.
    init?(_ t: V2, in size: CGSize, _ e: EdgeInsets) {
        let w: CGFloat = size.width - e.leading - e.trailing, h: CGFloat = size.height - e.top - e.bottom
        let tw = CGFloat(t.x), th = CGFloat(t.y)
        guard w > 20, h > 20, tw > 0, th > 0 else { return nil }
        k = min(w / tw, h / th)
        x = e.leading + (w - tw * k) / 2
        y = e.top + (h - th * k) / 2
    }
    init(scale: CGFloat) { k = scale; x = 0; y = 0 }
    func at(_ v: V2) -> CGPoint { CGPoint(x: x + CGFloat(v.x) * k, y: y + CGFloat(v.y) * k) }
    func line(_ s: [V2], closed: Bool) -> Path {
        var p = Path()
        guard s.count > 1 else { return p }
        p.addLines(s.map { (v: V2) -> CGPoint in at(v) })
        if closed { p.closeSubpath() }
        return p
    }
    func lines(_ l: [[V2]], closed: Bool) -> Path {
        var p = Path()
        for s in l { p.addPath(line(s, closed: closed)) }
        return p
    }
    /// Lines that end where they begin are closed properly.
    func outline(_ l: [[V2]]) -> Path {
        var p = Path()
        for s in l {
            let round = s.count > 3 && s.first == s.last
            p.addPath(line(round ? Array(s.dropLast()) : s, closed: round))
        }
        return p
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
    /// Only a hint of the sheet, without a line or a measure to trace.
    var veiled = false
    var body: some View {
        let me = self
        Canvas { g, size in me.draw(&g, size) }
            .accessibilityHidden(true)
    }

    private func draw(_ g: inout GraphicsContext, _ size: CGSize) {
        let t = Files.together(pieces, outside: false)
        guard let plot = Plot(t.size, in: size, insets) else { return }
        let step: CGFloat = unit == .inch ? 25.4 : 10
        grid(&g, size, plot, step * plot.k)
        let sheet = plot.outline(t.cuts.filter { (l: [V2]) -> Bool in l.count > 3 && l.first == l.last })
        if veiled {
            g.drawLayer { l in
                l.addFilter(.blur(radius: 17)); l.opacity = 0.8
                l.fill(sheet, with: .color(Color(rgb: paper.inside)), style: FillStyle(eoFill: true))
            }
            return
        }
        numbers(&g, t.size, plot, step * plot.k)
        g.drawLayer { l in
            l.addFilter(.blur(radius: 5)); l.opacity = 0.3; l.translateBy(x: 0, y: 3)
            l.fill(sheet, with: .color(Color.black), style: FillStyle(eoFill: true))
        }
        g.fill(sheet, with: .color(Color(rgb: paper.inside)), style: FillStyle(eoFill: true))
        let ink: Color = perforate ? Theme.cut : Theme.crease, dash: [CGFloat] = perforate ? [3, 3] : [6, 3.5]
        g.stroke(plot.outline(t.folds), with: .color(ink), style: StrokeStyle(lineWidth: 1.3, lineCap: .butt, dash: dash))
        g.stroke(plot.outline(t.cuts), with: .color(Theme.cut), style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round))
    }
    /// The grid starts at the corner of the template, so it can be read off.
    private func grid(_ g: inout GraphicsContext, _ size: CGSize, _ plot: Plot, _ cell: CGFloat) {
        var fine = Path(), strong = Path()
        let all = cell > 7
        for i in NetPicture.count(plot.x, size.width, cell) where all || i % 5 == 0 {
            let x: CGFloat = plot.x + CGFloat(i) * cell, a = CGPoint(x: x, y: 0), b = CGPoint(x: x, y: size.height)
            if i % 5 == 0 { strong.move(to: a); strong.addLine(to: b) } else { fine.move(to: a); fine.addLine(to: b) }
        }
        for i in NetPicture.count(plot.y, size.height, cell) where all || i % 5 == 0 {
            let y: CGFloat = plot.y + CGFloat(i) * cell, a = CGPoint(x: 0, y: y), b = CGPoint(x: size.width, y: y)
            if i % 5 == 0 { strong.move(to: a); strong.addLine(to: b) } else { fine.move(to: a); fine.addLine(to: b) }
        }
        g.stroke(fine, with: .color(Theme.matLine.opacity(0.45)), lineWidth: 0.5)
        g.stroke(strong, with: .color(Theme.matLine), lineWidth: 0.8)
    }
    private static func count(_ from: CGFloat, _ long: CGFloat, _ cell: CGFloat) -> ClosedRange<Int> {
        let first: CGFloat = (-from / cell).rounded(.down), last: CGFloat = (long - from) / cell
        return Int(first)...(Int(last) + 1)
    }
    private func numbers(_ g: inout GraphicsContext, _ t: V2, _ plot: Plot, _ cell: CGFloat) {
        let across = Int(CGFloat(t.x) * plot.k / cell) + 1, down = Int(CGFloat(t.y) * plot.k / cell) + 1
        for i in stride(from: 0, through: across, by: 5) {
            let x: CGFloat = plot.x + CGFloat(i) * cell + 3
            g.draw(number(i), at: CGPoint(x: x, y: plot.y - 4), anchor: .bottomLeading)
        }
        for i in stride(from: 5, through: down, by: 5) {
            let y: CGFloat = plot.y + CGFloat(i) * cell + 1
            g.draw(number(i), at: CGPoint(x: plot.x - 4, y: y), anchor: .topTrailing)
        }
    }
    private func number(_ i: Int) -> Text { Text(verbatim: "\(i)").font(.funnel(12, .caption2)).foregroundStyle(Theme.onMat.opacity(0.75)) }
}

/// One page as it leaves the printer.
struct PagePicture: View {
    var page: Page
    /// Out of focus: how many pages there will be can be seen, what is on them can't.
    var veiled = false
    var body: some View {
        let me = self, shape = CGFloat(page.size.x / page.size.y)
        Canvas { g, size in me.draw(&g, size) }
            .background(Color.white, ignoresSafeAreaEdges: [])
            .aspectRatio(shape, contentMode: .fit)
    }
    private func draw(_ g: inout GraphicsContext, _ size: CGSize) {
        let plot = Plot(scale: size.width / CGFloat(page.size.x)), a = plot.at(page.frame.min), b = plot.at(page.frame.max)
        if veiled {
            g.drawLayer { l in
                l.addFilter(.blur(radius: 7)); l.opacity = 0.5
                for case .cut(let s) in page.marks { l.stroke(plot.line(s, closed: false), with: .color(Theme.soft), lineWidth: 7) }
            }
            return
        }
        var clipped = g
        clipped.clip(to: Path(CGRect(x: a.x, y: a.y, width: b.x - a.x, height: b.y - a.y)))
        for m in page.marks {
            switch m {
            case .paint(let s, let c, let o, let inside):
                var l = clipped
                l.clip(to: plot.lines(inside, closed: true))
                l.fill(plot.lines(s, closed: true), with: .color(Color(rgb: c).opacity(o)))
            case .glue(let s): clipped.fill(plot.line(s, closed: true), with: .color(Color.black.opacity(0.13)))
            case .fold(let s): g.stroke(plot.line(s, closed: false), with: .color(Theme.crease), style: StrokeStyle(lineWidth: 0.8, dash: [3, 2]))
            case .cut(let s): g.stroke(plot.line(s, closed: false), with: .color(Theme.ink), lineWidth: 0.9)
            case .guide(let s): g.stroke(plot.line(s, closed: false), with: .color(Theme.soft.opacity(0.5)), lineWidth: 0.5)
            case .cross(let c):
                let across: [V2] = [V2(c.x - 3, c.y), V2(c.x + 3, c.y)], down: [V2] = [V2(c.x, c.y - 3), V2(c.x, c.y + 3)]
                g.stroke(plot.lines([across, down], closed: false), with: .color(Theme.soft), lineWidth: 0.5)
            case .text: break
            }
        }
    }
}

/// The edge of the material, three times as thick as it is.
struct StockEdge: View {
    var stock: Stock
    var body: some View {
        let me = self
        Canvas { g, size in me.draw(&g, size) }
            .accessibilityHidden(true)
    }
    private var wavy: Bool { stock == .eflute || stock == .bflute }
    private var liner: Color {
        if wavy || stock == .kraft { return Color(rgb: Paper.kraft.rgb) }
        return Color(rgb: stock == .board ? RGB(0x9AA19E) : RGB(0xB9C4C0))
    }
    private func draw(_ g: inout GraphicsContext, _ size: CGSize) {
        let t: CGFloat = max(1.4, CGFloat(stock.mm) * 5.7), y: CGFloat = size.height / 2, w: CGFloat = size.width, ink = liner
        guard wavy else { g.fill(Path(CGRect(x: 0, y: y - t / 2, width: w, height: t)), with: .color(ink)); return }
        let turn: Double = 2 * Double.pi / (stock == .eflute ? 7 : 12), high: CGFloat = t / 2 - 1
        var wave = Path()
        wave.move(to: CGPoint(x: 0, y: y))
        for i in 1...max(1, Int(w)) {
            let up = CGFloat(sin(Double(i) * turn))
            wave.addLine(to: CGPoint(x: CGFloat(i), y: y + up * high))
        }
        g.stroke(wave, with: .color(ink), lineWidth: 1.2)
        for edge in [y - t / 2, y + t / 2] { g.fill(Path(CGRect(x: 0, y: edge - 0.9, width: w, height: 1.8)), with: .color(ink)) }
    }
}
