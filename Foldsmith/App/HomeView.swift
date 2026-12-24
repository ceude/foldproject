import SwiftUI

struct HomeView: View {
    @Environment(Library.self) private var library
    @Environment(Shop.self) private var shop
    @State private var path: [Project] = []
    @State private var settings = false
    @State private var pay = false
    /// The opening picture has left the top of the screen.
    @State private var past = false

    var body: some View {
        NavigationStack(path: $path) {
            GeometryReader { g in
                let wide = g.size.width > 700
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        opening(g, wide)
                        if !library.boxes.isEmpty { mine }
                        ForEach(Shelf.allCases, id: \.self) { ShelfView(shelf: $0, wide: wide) { open(Catalog.fresh($0)) } }
                        if !shop.unlocked { offer(wide).padding(.top, 40) }
                    }
                    .background(Color.white)
                }
                .scrollIndicators(.hidden)
                .ignoresSafeArea(edges: .top)
                // what shows when the page is pulled further than it goes
                .background { beyond.ignoresSafeArea() }
            }
            // keeps the clock readable while the boxes pass under it
            .overlay(alignment: .top) { Color.clear.frame(height: 0).background(Color(rgb: Shade.table)).opacity(past ? 1 : 0) }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: Project.self) { StudioView($0) }
        }
        .tint(Theme.ink)
        .sheet(isPresented: $settings) { SettingsView() }
        .sheet(isPresented: $pay) { PaywallView() }
    }

    private func open(_ p: Project) { Haptic.tick(); path.append(p) }
    private func open(_ f: Fit) { open(Project(spec: f.spec, art: Catalog.art(f.style))) }
    private func drop(_ b: Project) { withAnimation(Theme.spring) { library.boxes.removeAll { $0.id == b.id } } }
    private var beyond: some View {
        let foot: Color = shop.unlocked ? Color.white : Color(rgb: Shade.table)
        return VStack(spacing: 0) { Color(rgb: Shade.table); foot }
    }

    private func opening(_ g: GeometryProxy, _ wide: Bool) -> some View {
        let bar: CGFloat = g.safeAreaInsets.top, most: CGFloat = wide ? 560 : 520, part: CGFloat = g.size.height * 0.66
        let tall: CGFloat = max(400, min(most, part)), side: Double = wide ? 120 : 6, top: Double = Double(bar) + 56
        return VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center) {
                Text(verbatim: "Foldsmith").font(.ruler(34, .semi, .largeTitle)).foregroundStyle(.white).accessibilityAddTraits(.isHeader)
                Spacer(minLength: 12)
                Button { settings = true } label: {
                    Image(systemName: "gearshape").font(.system(size: 20, weight: .medium)).foregroundStyle(.white).frame(width: 44, height: 44).contentShape(Rectangle())
                }
                .buttonStyle(Press()).accessibilityLabel(loc("settings.title"))
            }
            .padding(.leading, Theme.side).padding(.trailing, 10).padding(.top, bar + 4)
            Spacer(minLength: 0)
            FitRow { (f: Fit) in open(f) }.padding(.bottom, 22)
        }
        .frame(maxWidth: .infinity).frame(height: tall + bar)
        .background {
            StillPhoto(stands: Still.window, camera: Camera(yaw: 18, pitch: 17), paper: Shade.table, top: top, side: side, bottom: 120, margin: 0.035)
        }
        .background {
            GeometryReader { q in Color.clear.onChange(of: q.frame(in: .global).maxY < bar + 10) { _, gone in withAnimation(.easeOut(duration: 0.2)) { past = gone } } }
        }
    }

    private var mine: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(loc("home.mine")).font(.ruler(28, .semi, .title)).foregroundStyle(Theme.ink).padding(.horizontal, Theme.side).accessibilityAddTraits(.isHeader)
            ScrollView(.horizontal) {
                HStack(alignment: .top, spacing: 0) {
                    ForEach(library.boxes) { b in
                        Button { open(b) } label: { Tile(project: b, paper: Shade.behind(b.art.paper), locked: false).frame(width: 168, height: 200) }
                            .buttonStyle(Press())
                            .contextMenu { Button(loc("home.delete"), role: .destructive) { drop(b) } }
                    }
                }
            }
            .scrollIndicators(.hidden)
        }
        .padding(.top, 34)
    }

    private func offer(_ wide: Bool) -> some View {
        let side: Double = wide ? 120 : 0, tall: CGFloat = wide ? 480 : 400
        return VStack(alignment: .leading, spacing: 16) {
            Spacer(minLength: 0)
            Button { pay = true } label: { Text(loc("home.unlock", "\(Catalog.all.count)")) }.buttonStyle(Solid(fill: .white, text: Theme.ink)).frame(maxWidth: 460)
        }
        .frame(maxWidth: .infinity).frame(height: tall)
        .padding(.horizontal, Theme.side).padding(.bottom, 34)
        .background { StillPhoto(stands: Still.paid, camera: Camera(yaw: 24, pitch: 21), paper: Shade.table, side: side, bottom: 96, margin: 0.05).ignoresSafeArea(edges: .bottom) }
    }
}

/// "What goes in?" is how most people think of a box, so it comes before the shapes.
struct FitRow: View {
    var pick: (Fit) -> Void
    static let first = ["poker", "soap", "candle", "jewellery", "macarons", "tshirt", "book", "mug", "babyshoes", "a6", "wine", "giftcard", "cupcake", "sleeved60"]
    private static let fits: [Fit] = first.compactMap { (n: String) -> Fit? in Fits.all.first { $0.name == n } }
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(loc("home.fits")).font(.ruler(26, .semi, .title)).foregroundStyle(.white).padding(.horizontal, Theme.side).accessibilityAddTraits(.isHeader)
            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    ForEach(Self.fits, id: \.self) { f in
                        Button { pick(f) } label: {
                            Text(loc("fit." + f.name)).font(.ruler(17, .medium, .subheadline)).foregroundStyle(Theme.ink).lineLimit(1)
                                .padding(.horizontal, 14).frame(minHeight: 40)
                                .background(.white, in: RoundedRectangle(cornerRadius: 10))
                                .frame(minHeight: 44)
                        }
                        .buttonStyle(Press())
                    }
                }
                .padding(.horizontal, Theme.side)
            }
            .scrollIndicators(.hidden)
        }
    }
}

/// One part of the catalogue: photographs edge to edge, large and small in turn.
struct ShelfView: View {
    var shelf: Shelf
    var wide: Bool
    var pick: (StyleID) -> Void
    @Environment(Shop.self) private var shop

    /// How many stand next to each other, row by row.
    static func rows(_ n: Int, _ wide: Bool) -> [Int] {
        if wide { return n == 6 ? [2, 4] : n == 4 ? [1, 3] : [n] }
        var left = n, out: [Int] = [], one = n % 2 == 1 || n > 4
        while left > 0 { let k = min(left, one ? 1 : 2); out.append(k); left -= k; one = left % 2 == 1 }
        return out
    }
    var body: some View {
        let all = Catalog.all.filter { $0.shelf == shelf }, rows = Self.rows(all.count, wide)
        VStack(alignment: .leading, spacing: 0) {
            Text(loc("shelf." + shelf.rawValue)).font(.ruler(28, .semi, .title)).foregroundStyle(Theme.ink).accessibilityAddTraits(.isHeader)
                .padding(.horizontal, Theme.side).padding(.top, 34).padding(.bottom, 14)
            LazyVStack(spacing: 0) {
                ForEach(rows.indices, id: \.self) { r in row(all, rows, r) }
            }
        }
    }
    private func row(_ all: [StyleInfo], _ rows: [Int], _ r: Int) -> some View {
        let from: Int = rows[..<r].reduce(0, +), count: Int = rows[r], these: [StyleID] = all[from..<(from + count)].map(\.id)
        let big: Bool = wide ? count < 3 : count == 1
        let single: CGFloat = wide ? 420 : 320, several: CGFloat = wide ? 320 : 236, tall: CGFloat = count == 1 ? single : several
        return HStack(spacing: 0) {
            ForEach(these, id: \.self) { i in
                Button { pick(i) } label: { Tile(project: Catalog.fresh(i), paper: Shade.of(i), locked: !shop.can(i), big: big) }.buttonStyle(Press())
            }
        }
        .background(Color(rgb: Shade.of(these[count - 1])))
        .frame(height: tall)
    }
}

/// A box in front of paper of its own colour, with its name in the corner.
struct Tile: View {
    var project: Project
    var paper: RGB
    var locked: Bool
    var big = false
    @Environment(Library.self) private var library

    var body: some View {
        picture
            .overlay(alignment: .bottomLeading) { label }
            .contentShape(Rectangle())
            .accessibilityElement(children: .combine)
    }
    private var picture: StillPhoto {
        let info = Catalog.info(project.spec.style), stand = Stand(project.spec, project.art, fold: info.show)
        let top: Double = big ? 14 : 8, bottom: Double = big ? 58 : 54, margin: Double = big ? 0.07 : 0.085
        return StillPhoto(stands: [stand], camera: Camera(yaw: info.yaw, pitch: 24), paper: paper, top: top, bottom: bottom, margin: margin)
    }
    private var label: some View {
        let name: CGFloat = big ? 23 : 19, lock: CGFloat = big ? 12 : 11, left: CGFloat = big ? Theme.side : 14, below: CGFloat = big ? 16 : 12
        let size: String = library.unit.full(Rigs.outside(project.spec))
        return VStack(alignment: .leading, spacing: 1) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(project.spec.style.title).font(.ruler(name, .semi, .headline)).lineLimit(1).minimumScaleFactor(0.7)
                if locked { Image(systemName: "lock.fill").font(.system(size: lock)).accessibilityLabel(loc("home.locked")) }
            }
            Text(size).font(.ruler(15, .medium, .footnote)).lineLimit(1).minimumScaleFactor(0.7)
        }
        .foregroundStyle(Color(rgb: Shade.ink(on: paper)))
        .padding(.leading, left).padding(.trailing, 8).padding(.bottom, below)
    }
}

/// The papers behind the boxes.
enum Shade {
    static let table = RGB(0x1B5A50)
    static func of(_ s: StyleID) -> RGB {
        switch s {
        case .gift: RGB(0xE79C92); case .drawer: RGB(0x3F5492); case .pillow: RGB(0xC4365A); case .bag: RGB(0x7DBE9F); case .hex: RGB(0xA18BD2); case .round: RGB(0xEDB02A)
        case .tuck: RGB(0xAEBE9C); case .mailer: RGB(0xC98A4E); case .tray: RGB(0x6E8A66); case .divider: RGB(0x7A4F33)
        case .card: RGB(0x5FA3D6); case .pyramid: RGB(0xF0AEB8); case .slice: RGB(0xC2375A); case .explosion: RGB(0x46464F); case .popcorn: RGB(0xF2C230); case .cone: RGB(0xE8748C)
        case .envelope: RGB(0x1B5A50)
        }
    }
    /// For a box of the user's own colours.
    static func behind(_ p: Paper) -> RGB {
        switch p {
        case .kraft: RGB(0xC98A4E); case .white: RGB(0xB9C4C0); case .cream: RGB(0xDDBE85); case .blush: RGB(0xE79C92); case .rose: RGB(0xF0AEB8); case .sun: RGB(0xEDB02A)
        case .mint: RGB(0x7DBE9F); case .sky: RGB(0x5FA3D6); case .lilac: RGB(0xA18BD2); case .sage: RGB(0x6E8A66); case .navy: RGB(0x3F5492); case .black: RGB(0x46464F)
        }
    }
    /// White on dark paper, a deep shade of the same colour on light paper.
    static func ink(on p: RGB) -> RGB {
        let r: Double = pow(p.r, 2.2), g: Double = pow(p.g, 2.2), b: Double = pow(p.b, 2.2)
        let light: Double = 0.2126 * r + 0.7152 * g + 0.0722 * b
        let white: Double = 1.05 / (light * 1.1 + 0.05)
        return white >= 3.7 ? RGB(1, 1, 1) : p.lit(0.16).mixed(RGB(0x15201E), 0.35)
    }
}

extension Fit { var spec: BoxSpec {
    var s = Catalog.info(style).start
    s.w = w; s.h = h; if d > 0 { s.d = d }
    if style == .gift { s.lid = min(h * 0.6, 40) }
    return Limits.fix(s)
} }
