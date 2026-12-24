import SwiftUI

// MARK: size

struct SizeTab: View {
    var bench: Bench
    @Environment(Library.self) private var library
    @FocusState private var field: Dim?

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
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
                .scrollIndicators(.hidden).padding(.horizontal, -Theme.side).padding(.bottom, -6)
            }
            ForEach(bench.info.dims, id: \.field) { d in
                DimRow(name: loc("dim." + d.name), range: d.range, whole: isCount(d.field), unit: library.unit, me: d.field, field: $field, value: measure(d.field))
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
                Fact(name: loc("size.outside"), value: library.unit.full(bench.size))
                Fact(name: loc("size.sheet"), value: library.unit.full(bench.flat.x, bench.flat.y))
            }
        }
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) { Spacer(); Button(loc("done")) { field = nil } }
        }
    }

    private func matches(_ f: Fit) -> Bool {
        let s = bench.spec, near = 0.5
        if abs(s.w - f.w) >= near || abs(s.h - f.h) >= near { return false }
        return f.d == 0 || abs(s.d - f.d) < near
    }
    private func choose(_ f: Fit) { Haptic.tick(); withAnimation(Theme.spring) { bench.spec = f.keeping(bench.spec) } }
    private func isCount(_ d: Dim) -> Bool { d == .count || d == .count2 }
    private func measure(_ d: Dim) -> Binding<Double> { Binding<Double>(get: { bench.spec[d] }, set: { (v: Double) in bench.spec[d] = v }) }
    private var notch: Binding<Bool> { Binding<Bool>(get: { bench.spec.notch }, set: { (v: Bool) in bench.spec.notch = v }) }
    private var window: Binding<Window> { Binding<Window>(get: { bench.spec.window }, set: { (v: Window) in bench.spec.window = v }) }
    private var shapes: [(Window, String)] { Window.allCases.map { (w: Window) -> (Window, String) in (w, loc("window." + w.rawValue)) } }
}

struct Fact: View {
    var name: String, value: String
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(name).font(.subheadline).foregroundStyle(Theme.soft)
            Spacer(minLength: 0)
            Text(value).font(.ruler(17, .medium, .subheadline)).foregroundStyle(Theme.ink).multilineTextAlignment(.trailing)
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

/// One measure: slide it, step it, or tap the number and type.
struct DimRow: View {
    var name: String
    var range: ClosedRange<Double>
    var whole: Bool
    var unit: Unit
    var me: Dim
    var field: FocusState<Dim?>.Binding
    @Binding var value: Double
    @State private var typed: String?

    private var shown: String { whole ? "\(Int(value.rounded()))" : unit.text(value) }
    private func set(_ v: Double) {
        let to: Double = whole ? v.rounded() : unit.snapped(v)
        value = clamp(to, range.lowerBound, range.upperBound)
    }
    private func step(_ k: Double) {
        let one: Double = whole ? 1 : unit.step * unit.mm
        Haptic.tick()
        set(value + k * one)
    }
    /// Where the slider stands, from 0 to 1. Small sizes get more of it than large ones.
    private var place: Binding<Double> {
        let low: Double = range.lowerBound, span: Double = range.upperBound - range.lowerBound
        return Binding<Double>(get: { ((value - low) / span).squareRoot() }, set: { (v: Double) in set(low + v * v * span) })
    }
    private var text: Binding<String> { Binding<String>(get: { typed ?? shown }, set: { (t: String) in typed = t }) }
    private var spoken: String { whole ? shown : unit.full(value) }
    /// Takes over what was typed, when it is a number.
    private func finish() {
        guard let t = typed else { return }
        let v: Double? = whole ? Double(t) : unit.read(t)
        if let v { value = clamp(v, range.lowerBound, range.upperBound) }
        typed = nil
    }
    private func stepper(_ icon: String, _ k: Double) -> some View {
        Button { step(k) } label: {
            Image(systemName: icon).font(.system(size: 15, weight: .semibold)).foregroundStyle(Theme.ink).frame(width: 40, height: 40).contentShape(Rectangle())
        }
        .buttonStyle(Press()).accessibilityHidden(true)
    }
    private var number: some View {
        let keys: UIKeyboardType = whole ? .numberPad : .decimalPad
        return TextField(shown, text: text)
            .font(.ruler(28)).foregroundStyle(Theme.ink).multilineTextAlignment(.trailing).keyboardType(keys)
            .focused(field, equals: me).fixedSize().frame(minWidth: 30, alignment: .trailing)
    }

    var body: some View {
        VStack(spacing: 2) {
            HStack(spacing: 4) {
                Text(name).font(.body).foregroundStyle(Theme.ink).lineLimit(1).minimumScaleFactor(0.75)
                Spacer(minLength: 8)
                stepper("minus", -1)
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    number
                    if !whole { Text(unit.sign).font(.ruler(17, .medium, .subheadline)).foregroundStyle(Theme.soft) }
                }
                .frame(minWidth: 74)
                stepper("plus", 1)
            }
            Slider(value: place, in: 0...1).tint(Theme.ink)
                .accessibilityLabel(name).accessibilityValue(spoken)
        }
        .onChange(of: field.wrappedValue) { was, now in
            if was == me, now != me { finish() }
            if now == me { typed = "" }
        }
    }
}

// MARK: material

struct StockTab: View {
    var bench: Bench
    @Environment(Library.self) private var library
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(loc("stock.why")).font(.subheadline).foregroundStyle(Theme.soft).fixedSize(horizontal: false, vertical: true).padding(.bottom, 10)
            ForEach(Stock.allCases, id: \.self) { s in
                let on = bench.spec.stock == s
                Button { Haptic.tick(); withAnimation(Theme.spring) { bench.spec.stock = s } } label: {
                    HStack(spacing: 14) {
                        StockEdge(stock: s).frame(width: 58, height: 26)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(loc("stock." + s.rawValue)).font(.ruler(19, .semi, .headline)).foregroundStyle(Theme.ink)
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
