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
                            let on = abs(bench.spec.w - f.w) < 0.5 && abs(bench.spec.h - f.h) < 0.5 && (f.d == 0 || abs(bench.spec.d - f.d) < 0.5)
                            Button { Haptic.tick(); withAnimation(Theme.spring) { bench.spec = f.keeping(bench.spec) } } label: {
                                Text(loc("fit." + f.name)).font(.ruler(17, .medium, .subheadline)).foregroundStyle(on ? .white : Theme.ink).lineLimit(1)
                                    .padding(.horizontal, 12).frame(minHeight: 36).background(on ? Theme.ink : Theme.wash, in: RoundedRectangle(cornerRadius: 9))
                                    .frame(minHeight: 44)
                            }
                            .buttonStyle(Press()).accessibilityAddTraits(on ? .isSelected : [])
                        }
                    }
                    .padding(.horizontal, Theme.side)
                }
                .scrollIndicators(.hidden).padding(.horizontal, -Theme.side).padding(.bottom, -6)
            }
            ForEach(bench.info.dims, id: \.field) { d in
                DimRow(name: loc("dim." + d.name), range: d.range, whole: d.field == .count || d.field == .count2, unit: library.unit, me: d.field, field: $field,
                       value: Binding(get: { bench.spec[d.field] }, set: { bench.spec[d.field] = $0 }))
            }
            if bench.info.notches {
                Toggle(isOn: Binding(get: { bench.spec.notch }, set: { bench.spec.notch = $0 })) { Text(loc("size.notch")).font(.body).foregroundStyle(Theme.ink) }.tint(Theme.ink)
            }
            if bench.info.windows {
                VStack(alignment: .leading, spacing: 10) {
                    Text(loc("size.window")).font(.body).foregroundStyle(Theme.ink)
                    Choice(items: Window.allCases.map { ($0, loc("window." + $0.rawValue)) }, value: Binding(get: { bench.spec.window }, set: { bench.spec.window = $0 }))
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
    private func set(_ v: Double) { value = clamp(whole ? v.rounded() : unit.snapped(v), range.lowerBound, range.upperBound) }
    private func step(_ k: Double) { Haptic.tick(); set(value + k * (whole ? 1 : unit.step * unit.mm)) }

    var body: some View {
        VStack(spacing: 2) {
            HStack(spacing: 4) {
                Text(name).font(.body).foregroundStyle(Theme.ink).lineLimit(1).minimumScaleFactor(0.75)
                Spacer(minLength: 8)
                Button { step(-1) } label: { Image(systemName: "minus").font(.system(size: 15, weight: .semibold)).foregroundStyle(Theme.ink).frame(width: 40, height: 40).contentShape(Rectangle()) }.buttonStyle(Press()).accessibilityHidden(true)
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    TextField(shown, text: Binding(get: { typed ?? shown }, set: { typed = $0 }))
                        .font(.ruler(28)).foregroundStyle(Theme.ink).multilineTextAlignment(.trailing).keyboardType(whole ? .numberPad : .decimalPad)
                        .focused(field, equals: me).fixedSize().frame(minWidth: 30, alignment: .trailing)
                    if !whole { Text(unit.sign).font(.ruler(17, .medium, .subheadline)).foregroundStyle(Theme.soft) }
                }
                .frame(minWidth: 74)
                Button { step(1) } label: { Image(systemName: "plus").font(.system(size: 15, weight: .semibold)).foregroundStyle(Theme.ink).frame(width: 40, height: 40).contentShape(Rectangle()) }.buttonStyle(Press()).accessibilityHidden(true)
            }
            // small sizes get more of the slider than large ones
            Slider(value: Binding(get: { ((value - range.lowerBound) / (range.upperBound - range.lowerBound)).squareRoot() }, set: { set(range.lowerBound + $0 * $0 * (range.upperBound - range.lowerBound)) }), in: 0...1).tint(Theme.ink)
                .accessibilityLabel(name).accessibilityValue(whole ? shown : unit.full(value))
        }
        .onChange(of: field.wrappedValue) { was, now in
            if was == me, now != me, let t = typed { if let v = whole ? Double(t) : unit.read(t) { value = clamp(v, range.lowerBound, range.upperBound) }; typed = nil }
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
                        Image(systemName: "checkmark").font(.system(size: 16, weight: .bold)).foregroundStyle(Theme.cut).opacity(on ? 1 : 0)
                    }
                    .frame(minHeight: 60).contentShape(Rectangle())
                    .overlay(alignment: .top) { Rectangle().fill(Theme.line).frame(height: 1) }
                }
                .buttonStyle(Press()).accessibilityAddTraits(on ? .isSelected : [])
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
            papers(bench.art.paper) { bench.art.paper = $0; if bench.art.ink == $0 { bench.art.ink = $0 == .white ? .rose : .white } }
            Head(loc("look.motif")).padding(.top, 10)
            LazyVGrid(columns: four, spacing: 10) {
                ForEach(Motif.allCases, id: \.self) { m in
                    let on = bench.art.motif == m
                    Button { Haptic.tick(); bench.art.motif = m } label: {
                        Swatch(art: Art(bench.art.paper, m, bench.art.ink)).frame(height: 58).clipShape(RoundedRectangle(cornerRadius: 6)).overlay { Ring(on: on) }
                    }
                    .buttonStyle(Press()).accessibilityLabel(loc("motif." + m.rawValue)).accessibilityAddTraits(on ? .isSelected : [])
                }
            }
            if bench.art.motif != .none {
                Head(loc("look.ink")).padding(.top, 10)
                papers(bench.art.ink) { bench.art.ink = $0 }
            }
            Text(loc("look.note")).font(.footnote).foregroundStyle(Theme.soft).fixedSize(horizontal: false, vertical: true).padding(.top, 6)
        }
    }
    private func papers(_ now: Paper, _ set: @escaping (Paper) -> Void) -> some View {
        LazyVGrid(columns: six, spacing: 10) {
            ForEach(Paper.allCases, id: \.self) { p in
                Button { Haptic.tick(); set(p) } label: { RoundedRectangle(cornerRadius: 6).fill(Color(rgb: p.rgb)).frame(height: 46).overlay { Ring(on: now == p) } }
                    .buttonStyle(Press()).accessibilityLabel(loc("paper." + p.rawValue)).accessibilityAddTraits(now == p ? .isSelected : [])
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
