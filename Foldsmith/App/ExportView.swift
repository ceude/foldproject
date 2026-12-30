import SwiftUI

struct ExportView: View {
    var bench: Bench
    @Environment(Library.self) private var library
    @Environment(Shop.self) private var shop
    @Environment(\.dismiss) private var dismiss
    @State private var cutter = false
    @State private var outside = false
    @State private var colour = false
    @State private var perforate = false
    @State private var format = Format.svg
    @State private var pay = false
    @State private var file: SharedFile?
    enum Format: String, CaseIterable {
        case svg, dxf
        var name: String { rawValue.uppercased() }
    }
    private var formats: [(Format, String)] { Format.allCases.map { (f: Format) -> (Format, String) in (f, f.name) } }

    private var options: PageOptions {
        let art: Art? = colour ? bench.art : nil
        return PageOptions(sheet: library.sheet, outside: outside || colour, art: art)
    }
    private var ways: [(Bool, String)] { [(false, loc("export.print")), (true, loc("export.cut"))] }
    private var open: Bool { cutter ? shop.unlocked : shop.can(bench.spec.style) }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Choice(items: ways, value: $cutter)
                Button { dismiss() } label: { Image(systemName: "xmark").font(.system(size: 16, weight: .semibold)).foregroundStyle(Theme.ink).frame(width: 44, height: 44).contentShape(Rectangle()) }.buttonStyle(Press()).accessibilityLabel(loc("close"))
            }
            .padding(.leading, Theme.side).padding(.trailing, 10).padding(.top, 16).padding(.bottom, 12)
            ScrollView {
                if cutter { machine } else { printer }
            }
            .scrollIndicators(.hidden)
            foot
        }
        .background(Color.white)
        .sheet(isPresented: $pay) { PaywallView() }
        .cued { cutter = $0.cutter }
        .sheet(item: $file) { ShareSheet(file: $0) }
    }

    // MARK: on paper

    private var printer: some View {
        let plan = Printer.plan(bench.rig.pieces, options), n = plan.pages.count, sheet = library.sheet.name
        let pages: String = n == 1 ? loc("export.page", sheet) : loc("export.pages", "\(n)", sheet)
        return VStack(alignment: .leading, spacing: 0) {
            ScrollView(.horizontal) {
                HStack(alignment: .center, spacing: 14) {
                    ForEach(plan.pages.indices, id: \.self) { i in PagePicture(page: plan.pages[i], veiled: !shop.can(bench.spec.style)).frame(height: 208).shadow(color: .black.opacity(0.28), radius: 6, y: 3) }
                }
                .padding(.horizontal, Theme.side).padding(.vertical, 22)
            }
            .scrollIndicators(.hidden)
            .background { Mat3() }
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    Head(pages)
                    Text(loc(plan.taped ? "export.taped" : "export.scale")).font(.subheadline).foregroundStyle(Theme.soft).fixedSize(horizontal: false, vertical: true)
                }
                ScrollView(.horizontal) {
                    HStack(spacing: 8) {
                        ForEach(Sheet.allCases, id: \.self) { s in
                            Button { Haptic.tick(); library.sheet = s } label: { Chip(text: s.name, on: library.sheet == s) }
                                .buttonStyle(Press()).chosen(library.sheet == s)
                        }
                    }
                    .padding(.horizontal, Theme.side)
                }
                .scrollIndicators(.hidden).padding(.horizontal, -Theme.side)
                Option(title: loc("export.colour"), note: loc(bench.rig.pieces.allSatisfy(\.both) ? "export.colour.both" : "export.colour.note"), on: $colour)
                if !colour { Option(title: loc("export.outside"), note: loc("export.outside.note"), on: $outside) }
            }
            .padding(.horizontal, Theme.side).padding(.top, 18).padding(.bottom, 20)
        }
    }

    // MARK: on a machine

    private var machine: some View {
        let size = bench.flat, first = Files.mats(bench.rig.pieces).first
        let mat: String = loc(first.map { "mat." + $0.rawValue } ?? "mat.none")
        return VStack(alignment: .leading, spacing: 0) {
            NetPicture(pieces: bench.rig.pieces, paper: bench.art.paper, unit: library.unit, perforate: perforate, veiled: !shop.can(bench.spec.style)).frame(height: 252).background(Theme.mat, ignoresSafeAreaEdges: []).clipped()
            VStack(alignment: .leading, spacing: 16) {
                Choice(items: formats, value: $format)
                Text(loc(format == .svg ? "export.svg.note" : "export.dxf.note")).font(.subheadline).foregroundStyle(Theme.soft).fixedSize(horizontal: false, vertical: true)
                Option(title: loc("export.perforate"), note: loc("export.perforate.note"), on: $perforate)
                VStack(spacing: 0) {
                    Fact(name: loc("export.width"), value: library.unit.full(size.x, size.y))
                    Fact(name: loc("export.mat"), value: mat)
                }
            }
            .padding(.horizontal, Theme.side).padding(.top, 18).padding(.bottom, 20)
        }
    }

    // MARK: go

    private var foot: some View {
        Group {
            if !open { Button { pay = true } label: { Label(loc("export.unlock"), systemImage: "lock.fill") }.buttonStyle(Solid()) }
            else if cutter { Button { share(cutting: true) } label: { Text(loc("export.share", format.name)) }.buttonStyle(Solid()) }
            else {
                HStack(spacing: 10) {
                    Button { share(cutting: false) } label: { Text("PDF") }.buttonStyle(Outline()).frame(width: 112)
                    Button { send() } label: { Text(loc("export.go")) }.buttonStyle(Solid())
                }
            }
        }
        .padding(.horizontal, Theme.side).padding(.top, 10).padding(.bottom, 8)
        .overlay(alignment: .top) { Rectangle().fill(Theme.line).frame(height: 1) }
    }

    private var name: String { bench.spec.style.title.replacingOccurrences(of: "/", with: "-") }
    private func write(_ d: Data, _ ext: String) -> URL? {
        let u = FileManager.default.temporaryDirectory.appendingPathComponent(name + "." + ext)
        do { try d.write(to: u, options: .atomic); return u } catch { return nil }
    }
    private func pdf() -> URL? { write(Files.pdf(Printer.plan(bench.rig.pieces, options), title: "Foldsmith"), "pdf") }
    private func cuts() -> URL? {
        let p = bench.rig.pieces
        let text: String = format == .svg ? Files.svg(p, perforate: perforate) : Files.dxf(p, perforate: perforate)
        return write(Data(text.utf8), format.rawValue)
    }
    private func send() {
        guard let u = pdf() else { return }
        Device.print(u, bench.spec.style.title, library.sheet)
        shop.thank()
    }
    private func share(cutting: Bool) {
        if let u = cutting ? cuts() : pdf() { file = SharedFile(url: u) }
        shop.thank()
    }
}

struct SharedFile: Identifiable { let url: URL; var id: URL { url } }

private struct Option: View {
    var title: String, note: String
    @Binding var on: Bool
    var body: some View {
        Toggle(isOn: $on) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.body).foregroundStyle(Theme.ink)
                Text(note).font(.footnote).foregroundStyle(Theme.soft).fixedSize(horizontal: false, vertical: true)
            }
        }
        .tint(Theme.ink)
    }
}
