import SwiftUI

// MARK: size

struct SizeTab: View {
    var bench: Bench
    @Environment(Library.self) private var library
    @FocusState private var field: Dim?
    /// The measure on the ruler.
    @State private var now: Dim?

    var body: some View {
        let dims = bench.info.dims(bench.spec), chosen: Dim = dims.contains { $0.field == now } ? now! : dims[0].field, unit = library.unit
        VStack(alignment: .leading, spacing: 0) {
            // more than four do not fit side by side: what goes in above, how it is divided below
            VStack(spacing: 10) {
                ForEach(dims.count > 4 ? [0..<3, 3..<dims.count] : [0..<dims.count], id: \.self) { row in
                    HStack(alignment: .bottom, spacing: 0) {
                        ForEach(Array(dims[row]), id: \.field) { d in
                            let on = d.field == chosen
                            Measure(name: loc("dim." + d.name), range: d.range, whole: isCount(d.field), unit: unit, me: d.field, on: on, field: $field, value: measure(d.field)) { choose(d.field) }
                        }
                    }
                }
            }
            .padding(.horizontal, 10)
            ForEach(dims.filter { $0.field == chosen }, id: \.field) { d in
                Ruler(name: loc("dim." + d.name), scale: Scale(d.range, whole: isCount(d.field), unit), value: measure(d.field))
                    .id("\(d.field) \(unit.rawValue)")
            }
            .padding(.top, 12)
            ready.padding(.top, 16)
            VStack(alignment: .leading, spacing: 16) {
                if !bench.info.bare.isEmpty {
                    Toggle(isOn: lid) { Text(loc("size.lid")).font(.body).foregroundStyle(Theme.ink) }.tint(Theme.ink)
                }
                if bench.info.notches {
                    Toggle(isOn: notch) { Text(loc("size.notch")).font(.body).foregroundStyle(Theme.ink) }.tint(Theme.ink)
                }
                if bench.info.windows {
                    VStack(alignment: .leading, spacing: 10) {
                        Text(loc("size.window")).font(.body).foregroundStyle(Theme.ink)
                        Choice(items: shapes, value: window)
                    }
                }
                VStack(spacing: 0) {
                    Fact(name: loc("size.outside"), value: unit.full(bench.size))
                    Fact(name: loc("size.sheet"), value: unit.full(bench.flat.x, bench.flat.y))
                }
            }
            .padding(.horizontal, Theme.side).padding(.top, 18)
        }
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) { Spacer(); Button(loc("done")) { field = nil } }
        }
        .cued { now = $0.dim }
    }
    /// Sizes for things people make this box for.
    @ViewBuilder private var ready: some View {
        let fits = Fits.of(bench.spec.style)
        if !fits.isEmpty {
            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    ForEach(fits, id: \.self) { f in
                        Button { choose(f) } label: { Chip(text: loc("fit." + f.name), on: matches(f)) }
                            .buttonStyle(Press()).chosen(matches(f))
                    }
                }
                .padding(.horizontal, Theme.side)
            }
            .scrollIndicators(.hidden)
        }
    }

    private func matches(_ f: Fit) -> Bool {
        let s = bench.spec, near = 0.5
        if abs(s.w - f.w) >= near || abs(s.h - f.h) >= near { return false }
        return f.d == 0 || abs(s.d - f.d) < near
    }
    private func choose(_ d: Dim) { Haptic.tick(); field = nil; now = d }
    private func choose(_ f: Fit) { Haptic.tick(); withAnimation(Theme.spring) { bench.spec = f.keeping(bench.spec) } }
    private func isCount(_ d: Dim) -> Bool { d == .count || d == .count2 }
    private func measure(_ d: Dim) -> Binding<Double> { Binding<Double>(get: { bench.spec[d] }, set: { (v: Double) in bench.spec[d] = v }) }
    private var notch: Binding<Bool> { Binding<Bool>(get: { bench.spec.notch }, set: { (v: Bool) in bench.spec.notch = v }) }
    /// Without its lid the box is open. It is shown finished either way.
    private var lid: Binding<Bool> {
        Binding<Bool>(get: { bench.spec.lid > 0 }, set: { (v: Bool) in bench.spec.lid = v ? bench.info.start.lid : 0; bench.fold = bench.info.shown(bench.spec) })
    }
    private var window: Binding<Window> { Binding<Window>(get: { bench.spec.window }, set: { (v: Window) in bench.spec.window = v }) }
    private var shapes: [(Window, String)] { Window.allCases.map { (w: Window) -> (Window, String) in (w, loc("window." + w.rawValue)) } }
}

struct Fact: View {
    var name: String, value: String
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(name).font(.subheadline).foregroundStyle(Theme.soft)
            Spacer(minLength: 0)
            Text(value).font(.funnel(17, .subheadline)).foregroundStyle(Theme.ink).multilineTextAlignment(.trailing)
        }
        .padding(.vertical, 9)
        .overlay(alignment: .top) { Rectangle().fill(Theme.line).frame(height: 1) }
        .accessibilityElement(children: .combine)
    }
}

extension Fit {
    /// The same box with other material and extras already chosen.
    func keeping(_ s: BoxSpec) -> BoxSpec { var n = spec; n.stock = s.stock; n.notch = s.notch; n.window = s.window; return n }
}

/// One measure of the box. The first tap puts it on the ruler, the next one takes a number typed in.
struct Measure: View {
    var name: String
    var range: ClosedRange<Double>
    var whole: Bool
    var unit: Unit
    var me: Dim
    var on: Bool
    var field: FocusState<Dim?>.Binding
    @Binding var value: Double
    var choose: () -> Void
    @State private var typed: String?

    private var shown: String { whole ? "\(Int(value.rounded()))" : unit.text(value) }
    private var text: Binding<String> { Binding<String>(get: { typed ?? shown }, set: { (t: String) in typed = t }) }
    private var tall: CGFloat { shown.count > 4 ? 26 : 31 }
    /// Takes over what was typed, when it is a number.
    private func finish() {
        guard let t = typed else { return }
        let v: Double? = whole ? Double(t) : unit.read(t)
        if let v { value = clamp(v, range.lowerBound, range.upperBound) }
        typed = nil
    }

    var body: some View {
        let ink: Color = on ? Theme.ink : Theme.soft
        VStack(spacing: 1) {
            Text(name).font(.footnote.weight(.medium)).lineLimit(2).minimumScaleFactor(0.75).multilineTextAlignment(.center).accessibilityHidden(on)
            if on { number } else { Text(shown).font(.funnel(tall, .title, .regular)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.6).frame(minHeight: 38) }
        }
        .foregroundStyle(ink)
        .padding(.horizontal, 3)
        .frame(maxWidth: .infinity, minHeight: 62, alignment: .bottom)
        .contentShape(Rectangle())
        .onTapGesture { if on { field.wrappedValue = me } else { choose() } }
        .accessibilityElement(children: on ? .contain : .combine)
        .accessibilityAddTraits(on ? [] : .isButton)
        .onChange(of: field.wrappedValue) { was, now in
            if was == me, now != me { finish() }
            if now == me { typed = "" }
        }
    }
    private var number: some View {
        let keys: UIKeyboardType = whole ? .numberPad : .decimalPad
        return HStack(alignment: .firstTextBaseline, spacing: 3) {
            TextField(shown, text: text)
                .font(.funnel(tall, .title)).monospacedDigit().multilineTextAlignment(.center).keyboardType(keys)
                .focused(field, equals: me).fixedSize().accessibilityLabel(name)
            if !whole { Text(unit.sign).font(.footnote.weight(.medium)).foregroundStyle(Theme.soft).accessibilityHidden(true) }
        }
        .frame(minHeight: 38)
    }
}

/// The marks of a ruler for one measure.
struct Scale: Equatable {
    /// Millimetres (or pieces) from one mark to the next.
    var one: Double
    var first: Int, last: Int
    var pitch: CGFloat
    /// Marks between two numbers.
    var every: Int
    /// What the numbers count, in marks.
    var per: Int
    init(_ r: ClosedRange<Double>, whole: Bool, _ unit: Unit) {
        one = whole ? 1 : unit.step * unit.mm
        switch (whole, unit) {
        case (true, _): pitch = 52; every = 1; per = 1
        case (_, .mm): pitch = 8; every = 10; per = 1
        case (_, .cm): pitch = 8; every = 10; per = 10
        case (_, .inch): pitch = 10; every = 16; per = 16
        }
        first = Int((r.lowerBound / one - 0.001).rounded(.up)); last = max(first, Int((r.upperBound / one + 0.001).rounded(.down)))
    }
    func mark(_ v: Double) -> Double { v / one }
    /// How long a mark is, from 0 to 1.
    func long(_ i: Int) -> CGFloat {
        let n = abs(i) % every
        if n == 0 { return 1 }
        if every == 16 { return n == 8 ? 0.74 : n % 4 == 0 ? 0.58 : n % 2 == 0 ? 0.45 : 0.33 }
        return n == 5 ? 0.7 : 0.45
    }
}

/// A steel ruler that is pushed along under a pointer.
struct Ruler: View {
    var name: String
    var scale: Scale
    @Binding var value: Double
    /// Between two marks while it moves.
    @State private var at: Double?

    var body: some View {
        let mark: Double = Cue.rolling ? scale.mark(value) : at ?? scale.mark(value), me = self
        Canvas { g, size in me.draw(&g, size, mark) }
            .overlay { Glide(mark: Int(scale.mark(value).rounded()), first: scale.first, last: scale.last, pitch: scale.pitch, moved: { at = $0 }, picked: { set($0) }) }
            .background { steel }
            .overlay(alignment: .top) { Pointer().fill(Theme.cut).frame(width: 14, height: 47).offset(y: -8).allowsHitTesting(false) }
            .frame(height: 74)
            .dynamicTypeSize(.large)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(name).accessibilityValue(spoken)
            .accessibilityAdjustableAction { way in set(Int(scale.mark(value).rounded()) + (way == .increment ? 1 : -1)) }
    }
    private var spoken: String { let v: Double = scale.mark(value) / Double(scale.per); return v.formatted(FloatingPointFormatStyle<Double>().precision(.fractionLength(0...2))) }
    private func set(_ i: Int) { value = Double(min(scale.last, max(scale.first, i))) * scale.one }
    private var steel: some View {
        let c: [Color] = [Color(rgb: RGB(0xF4F6F6)), Color(rgb: RGB(0xD9DFE0)), Color(rgb: RGB(0xC9D0D1)), Color(rgb: RGB(0xB9C1C3)), Color(rgb: RGB(0x8F999B))]
        return LinearGradient(stops: [Gradient.Stop(color: c[0], location: 0), Gradient.Stop(color: c[1], location: 0.12), Gradient.Stop(color: c[2], location: 0.6), Gradient.Stop(color: c[3], location: 0.96), Gradient.Stop(color: c[4], location: 1)], startPoint: .top, endPoint: .bottom)
    }
    private func draw(_ g: inout GraphicsContext, _ size: CGSize, _ mark: Double) {
        let half = Int(size.width / 2 / scale.pitch) + scale.every + 1, from = Int(mark) - half, to = Int(mark) + half
        var strong = Path(), fine = Path(), off = Path()
        for i in from...to where i >= 0 {
            let x: CGFloat = size.width / 2 + CGFloat(Double(i) - mark) * scale.pitch, whole = i % scale.every == 0, w: CGFloat = whole ? 1.4 : 1
            let bar = CGRect(x: x - w / 2, y: 0, width: w, height: 33 * scale.long(i)), out = i < scale.first || i > scale.last
            if out { off.addRect(bar) } else if whole { strong.addRect(bar) } else { fine.addRect(bar) }
            if whole { g.draw(number(i / scale.per, out), at: CGPoint(x: x, y: 42), anchor: .top) }
        }
        let ink = Color(rgb: RGB(0x1C2628))
        g.fill(strong, with: .color(ink)); g.fill(fine, with: .color(ink.opacity(0.66))); g.fill(off, with: .color(ink.opacity(0.22)))
    }
    private func number(_ n: Int, _ out: Bool) -> Text {
        Text(verbatim: "\(n)").font(.funnel(16, .subheadline)).foregroundStyle(Color(rgb: RGB(0x1C2628)).opacity(out ? 0.25 : 1))
    }
}

/// A line with a head, both in the ink that marks cuts.
private struct Pointer: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.minY)); p.addLine(to: CGPoint(x: r.maxX, y: r.minY)); p.addLine(to: CGPoint(x: r.midX + 1, y: r.minY + 10))
        p.addLine(to: CGPoint(x: r.midX + 1, y: r.maxY)); p.addLine(to: CGPoint(x: r.midX - 1, y: r.maxY)); p.addLine(to: CGPoint(x: r.midX - 1, y: r.minY + 10)); p.closeSubpath()
        return p
    }
}

// MARK: material

struct StockTab: View {
    var bench: Bench
    @Environment(Library.self) private var library
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(loc("stock.why")).font(.subheadline).foregroundStyle(Theme.soft).fixedSize(horizontal: false, vertical: true).padding(.bottom, 10)
            ForEach(bench.info.stocks, id: \.self) { s in
                let on = bench.spec.stock == s
                Button { Haptic.tick(); withAnimation(Theme.spring) { bench.spec.stock = s } } label: {
                    HStack(spacing: 14) {
                        StockEdge(stock: s).frame(width: 58, height: 26)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(loc("stock." + s.rawValue)).font(.funnel(19, .headline)).foregroundStyle(Theme.ink)
                            Text(loc("stock." + s.rawValue + ".use")).font(.footnote).foregroundStyle(Theme.soft).multilineTextAlignment(.leading)
                        }
                        Spacer(minLength: 0)
                        Image(systemName: "checkmark").font(.system(size: 16, weight: .bold)).foregroundStyle(on ? Theme.cut : Color.clear)
                    }
                    .frame(minHeight: 60).contentShape(Rectangle())
                    .overlay(alignment: .top) { Rectangle().fill(Theme.line).frame(height: 1) }
                }
                .buttonStyle(Press()).chosen(on)
            }
        }
    }
}

// MARK: colour and pattern

struct LookTab: View {
    var bench: Bench
    private let six = [GridItem](repeating: GridItem(.flexible(), spacing: 10), count: 6), four = [GridItem](repeating: GridItem(.flexible(), spacing: 10), count: 4)
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Head(loc("look.paper"))
            papers(bench.art.paper, wear)
            Head(loc("look.motif")).padding(.top, 10)
            LazyVGrid(columns: four, spacing: 10) {
                ForEach(Motif.allCases, id: \.self) { m in
                    let on = bench.art.motif == m
                    Button { Haptic.tick(); bench.art.motif = m } label: {
                        Swatch(art: Art(bench.art.paper, m, bench.art.ink)).frame(height: 58).clipShape(RoundedRectangle(cornerRadius: 6)).overlay { Ring(on: on) }
                    }
                    .buttonStyle(Press()).accessibilityLabel(loc("motif." + m.rawValue)).chosen(on)
                }
            }
            if bench.art.motif != .none {
                Head(loc("look.ink")).padding(.top, 10)
                papers(bench.art.ink) { bench.art.ink = $0 }
            }
            Text(loc("look.note")).font(.footnote).foregroundStyle(Theme.soft).fixedSize(horizontal: false, vertical: true).padding(.top, 6)
        }
    }
    /// New paper. A pattern of the same colour would vanish on it.
    private func wear(_ p: Paper) {
        bench.art.paper = p
        if bench.art.ink == p { bench.art.ink = p == .white ? Paper.rose : Paper.white }
    }
    private func papers(_ now: Paper, _ set: @escaping (Paper) -> Void) -> some View {
        LazyVGrid(columns: six, spacing: 10) {
            ForEach(Paper.allCases, id: \.self) { p in
                Button { Haptic.tick(); set(p) } label: { RoundedRectangle(cornerRadius: 6).fill(Color(rgb: p.rgb)).frame(height: 46).overlay { Ring(on: now == p) } }
                    .buttonStyle(Press()).accessibilityLabel(loc("paper." + p.rawValue)).chosen(now == p)
            }
        }
    }
}

private struct Ring: View {
    var on: Bool
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 6).strokeBorder(Color.black.opacity(0.1), lineWidth: 1)
            if on { RoundedRectangle(cornerRadius: 9).strokeBorder(Theme.cut, lineWidth: 2.5).padding(-4) }
        }
    }
}

struct Swatch: View {
    var art: Art
    var body: some View {
        let art = art
        Canvas { g, size in
            g.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Color(rgb: art.paper.rgb)))
            let s = art.shapes(over: Box2(V2(0, 0), V2(size)), scale: 1.25)
            g.fill(Path(s.solid, closed: true), with: .color(Color(rgb: art.ink.rgb)))
            for x in s.soft { g.fill(Path([x], closed: true), with: .color(Color(rgb: art.ink.rgb).opacity(0.45))) }
        }
        .accessibilityHidden(true)
    }
}
