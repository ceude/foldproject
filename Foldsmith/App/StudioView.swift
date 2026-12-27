import SwiftUI

struct StudioView: View {
    @State private var bench: Bench
    @State private var flat = false
    @State private var tab = Tab.size
    @State private var export = false
    @State private var along = false
    @State private var pay = false
    @Environment(Library.self) private var library
    @Environment(Shop.self) private var shop
    @Environment(\.horizontalSizeClass) private var width
    enum Tab: Hashable, CaseIterable { case size, stock, look }

    init(_ p: Project) {
        _bench = State(initialValue: Bench(p))
        #if DEBUG
        if UserDefaults.standard.bool(forKey: "flat") { _flat = State(initialValue: true) }
        #endif
    }

    var body: some View {
        GeometryReader { g in
            if width == .regular && g.size.width > 700 {
                HStack(spacing: 0) {
                    stage(g.safeAreaInsets.top, under: Self.side)
                    panel.padding(.top, 14).frame(width: Self.side)
                }
            } else {
                let tall: CGFloat = min(456, g.size.height * 0.6)
                VStack(spacing: 0) {
                    stage(g.safeAreaInsets.top)
                    panel.frame(height: tall)
                }
            }
        }
        .background { Theme.mat.ignoresSafeArea() }
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .principal) { Text(bench.spec.style.title).font(.funnel(21, .headline)).foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.7) }
            ToolbarItem(placement: .topBarTrailing) {
                let kept = library.has(bench.project)
                Button { keep(!kept) } label: { Image(systemName: kept ? "bookmark.fill" : "bookmark").foregroundStyle(.white) }
                    .accessibilityLabel(loc(kept ? "studio.kept" : "studio.keep"))
            }
        }
        .sheet(isPresented: $export) { ExportView(bench: bench) }
        .fullScreenCover(isPresented: $along) { FoldAlongView(bench: bench) }
        .sheet(isPresented: $pay) { PaywallView() }
        .cued { c in c.show(on: bench); tab = c.tab; export = c.page == .print; along = c.page == .along }
    }
    /// Not paid for yet: the box can be turned and folded, but its template is not laid open.
    private var locked: Bool { !shop.can(bench.spec.style) }

    private func keep(_ on: Bool) {
        Haptic.done()
        let id = bench.project.id
        if on { library.save(bench.project) } else { library.boxes.removeAll { $0.id == id } }
    }
    /// How wide the panel is when it stands next to the box.
    private static let side: CGFloat = 392

    private func stage(_ bar: CGFloat, under: CGFloat = 0) -> some View {
        VStack(spacing: 0) {
            ZStack {
                if flat { if locked { offer } else { Color.clear } }
                else { Turntable(bench: bench, near: locked) }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            HStack(spacing: 10) {
                if flat { if !locked { Legend() }; Spacer(minLength: 0) }
                else { FoldBar(bench: bench, least: locked ? bench.info.peek : 0, start: { if locked { pay = true } else { along = true } }) }
                Button { Haptic.tick(); withAnimation(.easeInOut(duration: 0.25)) { flat.toggle() } } label: {
                    Text(loc(flat ? "studio.box" : "studio.flat")).font(.funnel(16, .subheadline)).foregroundStyle(.white).lineLimit(1)
                        .padding(.horizontal, 15).frame(minHeight: 44).background(Theme.matDeep, in: RoundedRectangle(cornerRadius: 22))
                }
                .buttonStyle(Press())
            }
            .padding(.horizontal, 18).padding(.bottom, 14)
        }
        .background {
            // the mat goes on under the bar above and the page below
            if flat { template(bar) } else { photo(Double(bar), Double(under)) }
        }
    }
    private var offer: some View {
        VStack(spacing: 14) {
            Text(loc("studio.locked")).font(.funnel(20, .headline)).foregroundStyle(Theme.ink).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            Button { pay = true } label: { Label(loc("export.unlock"), systemImage: "lock.fill") }.buttonStyle(Solid())
        }
        .padding(18).frame(maxWidth: 310).background(Color.white, in: RoundedRectangle(cornerRadius: 22)).padding(.horizontal, 24)
    }
    private func photo(_ bar: Double, _ under: Double) -> some View {
        let cell: Double = library.unit == .inch ? 25.4 : 10, side: Double = under > 0 ? 44 : 4, low: Double = under > 0 ? 0 : 60
        return BoxPhoto(project: bench.project, fold: bench.fold, camera: bench.camera, ground: Ground.mat(cell: cell), top: bar + 6, side: side, bottom: 72 + low, right: under, margin: 0.03)
            .padding(.bottom, CGFloat(-low)).padding(.trailing, CGFloat(-under)).ignoresSafeArea(edges: .top).transition(.opacity)
    }
    private func template(_ bar: CGFloat) -> some View {
        let room = EdgeInsets(top: bar + 22, leading: 36, bottom: 134, trailing: 24)
        return NetPicture(pieces: bench.rig.pieces, paper: bench.art.paper, unit: library.unit, insets: room, veiled: locked)
            .background(Theme.mat, ignoresSafeAreaEdges: []).padding(.bottom, -60).ignoresSafeArea(edges: .top)
    }
    private func title(_ t: Tab) -> String {
        switch t { case .size: loc("tab.size"); case .stock: loc("tab.stock"); case .look: loc("tab.look") }
    }

    private var panel: some View {
        VStack(spacing: -1) {
            Flaps(items: Tab.allCases.map { (t: Tab) -> (Tab, String) in (t, title(t)) }, value: $tab)
            VStack(spacing: 0) {
                ScrollView {
                    Group {
                        switch tab {
                        case .size: SizeTab(bench: bench)
                        case .stock: StockTab(bench: bench).padding(.horizontal, Theme.side)
                        case .look: LookTab(bench: bench).padding(.horizontal, Theme.side)
                        }
                    }
                    .padding(.top, 16).padding(.bottom, 16)
                }
                .scrollIndicators(.hidden)
                .scrollDismissesKeyboard(.interactively)
                Button { export = true } label: { Text(loc("studio.export")) }.buttonStyle(Solid())
                    .padding(.horizontal, Theme.side).padding(.top, 8).padding(.bottom, 8)
            }
            .background(Color.white, ignoresSafeAreaEdges: .bottom)
        }
    }
}

/// The three sheets of card of the panel, one behind the other: only their tabs show.
private struct Flaps<T: Hashable>: View {
    var items: [(T, String)]
    @Binding var value: T
    var body: some View {
        let on: Int = items.firstIndex { $0.0 == value } ?? 0, back: [Int] = items.indices.sorted { abs($0 - on) > abs($1 - on) }
        GeometryReader { g in
            let step: CGFloat = (g.size.width - 44) / CGFloat(items.count)
            ZStack(alignment: .bottomLeading) {
                CardEdge().frame(maxWidth: .infinity)
                // the one in front is drawn last
                ForEach(back, id: \.self) { i in
                    Button { Haptic.tick(); value = items[i].0 } label: { flap(items[i].1, abs(i - on)).frame(width: step + 16) }
                        .buttonStyle(.plain).chosen(i == on).offset(x: 14 + step * CGFloat(i)).accessibilitySortPriority(Double(items.count - i))
                }
            }
            .frame(width: g.size.width, height: g.size.height, alignment: .bottomLeading)
        }
        .frame(height: 46)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }
    private func flap(_ t: String, _ far: Int) -> some View {
        let card: Color = far == 0 ? Color.white : far == 1 ? Color(rgb: RGB(0xB9D0C9)) : Color(rgb: RGB(0xA5C1B8)), ink: Color = far == 0 ? Theme.ink : Color(rgb: RGB(0x26433D))
        return Text(t).font(.funnel(18, .headline)).lineLimit(1).minimumScaleFactor(0.65).foregroundStyle(ink)
            .padding(.horizontal, 22).padding(.top, 4).frame(maxWidth: .infinity).frame(height: 46)
            .background { Flap().fill(card).shadow(color: Color.black.opacity(0.18), radius: 4, y: -2) }
            .contentShape(Rectangle())
    }
}

extension Camera {
    /// Half a degree for every point the finger moves.
    func turned(_ by: CGSize, zoom z: Double, top: Double = 84) -> Camera {
        var c = self
        let x = Double(by.width), y = Double(by.height)
        c.yaw = yaw - x * 0.5
        c.pitch = clamp(pitch + y * 0.35, 8, top)
        c.zoom = z
        return c
    }
}

/// The box, turned with one finger and brought closer with two.
struct Turntable: View {
    var bench: Bench
    /// Neither straight from above nor very close.
    var near = false
    @State private var from: Camera?
    var body: some View {
        Color.clear.contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 4).onChanged { v in turn(v.translation) }.onEnded { _ in from = nil })
            .simultaneousGesture(MagnifyGesture().onChanged { v in zoom(Double(v.magnification)) }.onEnded { _ in from = nil })
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(loc("studio.picture", bench.spec.style.title))
    }
    private func turn(_ by: CGSize) {
        let c: Camera = from ?? bench.camera
        from = c
        bench.camera = c.turned(by, zoom: bench.camera.zoom, top: near ? 50 : 84)
    }
    private func zoom(_ k: Double) {
        let c: Camera = from ?? bench.camera
        from = c
        bench.camera.zoom = clamp(c.zoom * k, 0.7, near ? 2.4 : 5)
    }
}

/// Folds and unfolds the box. The marks are the steps of the instructions.
struct FoldBar: View {
    var bench: Bench
    /// It can't be opened further than this.
    var least = 0.0
    var start: () -> Void
    @Environment(\.accessibilityReduceMotion) private var still
    var body: some View {
        HStack(spacing: 12) {
            Button { play() } label: {
                Image(systemName: "play.fill").font(.system(size: 17, weight: .semibold)).foregroundStyle(Theme.mat).frame(width: 44, height: 44).background(.white, in: Circle())
            }
            .buttonStyle(Press()).accessibilityLabel(loc(open ? "studio.fold" : "studio.unfold"))
            FoldTrack(value: part(bench.fold), marks: bench.info.steps.map(\.until).filter { $0 >= least }.map(part)) { bench.fold = least + $0 * (1 - least) }
            Button { start() } label: {
                Image(systemName: "list.number").font(.system(size: 18, weight: .medium)).foregroundStyle(.white).frame(width: 44, height: 44).background(Theme.matDeep, in: Circle())
            }
            .buttonStyle(Press()).accessibilityLabel(loc("along.title"))
        }
    }
    private func part(_ f: Double) -> Double { (f - least) / (1 - least) }
    private var open: Bool { part(bench.fold) <= 0.5 }
    private func play() {
        Haptic.tick()
        let to: Double = open ? 1 : least
        if still { bench.fold = to } else { withAnimation(.easeInOut(duration: 2.6)) { bench.fold = to } }
    }
}

struct FoldTrack: View, Animatable {
    var value: Double
    var marks: [Double]
    var set: (Double) -> Void
    var animatableData: Double { get { value } set { value = newValue } }
    var body: some View {
        GeometryReader { g in
            let w: CGFloat = g.size.width - 26, x: CGFloat = w * CGFloat(value), y: CGFloat = g.size.height / 2
            ZStack(alignment: .topLeading) {
                rail(w, y).stroke(Theme.onMat.opacity(0.8), style: StrokeStyle(lineWidth: 2, dash: [7, 5]))
                rail(x, y).stroke(Color.white, lineWidth: 3)
                ForEach(marks, id: \.self) { m in mark(m, w, y) }
                Circle().fill(Color.white).frame(width: 26, height: 26).shadow(color: Color.black.opacity(0.3), radius: 3, y: 1).offset(x: x, y: y - 13)
            }
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).onChanged { v in slide(to: v.location.x, w) })
        }
        .frame(height: 44)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(loc("studio.slider")).accessibilityValue(percent)
        .accessibilityAdjustableAction { way in nudge(way == .increment ? 0.1 : -0.1) }
    }
    private var percent: String { "\(Int(value * 100)) %" }
    private func rail(_ long: CGFloat, _ y: CGFloat) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: 13, y: y)); p.addLine(to: CGPoint(x: 13 + long, y: y))
        return p
    }
    private func mark(_ m: Double, _ w: CGFloat, _ y: CGFloat) -> some View {
        let ink: Color = m <= value + 0.001 ? Color.white : Theme.onMat, x: CGFloat = 12 + w * CGFloat(m)
        return Rectangle().fill(ink).frame(width: 2, height: 11).offset(x: x, y: y - 5.5)
    }
    private func slide(to x: CGFloat, _ w: CGFloat) {
        let k = Double((x - 13) / max(1, w))
        set(clamp(k, 0, 1))
    }
    private func nudge(_ by: Double) { set(clamp(value + by, 0, 1)) }
}

struct Legend: View {
    var body: some View {
        HStack(spacing: 22) {
            HStack(spacing: 8) { Rectangle().fill(Theme.cut).frame(width: 22, height: 2.5); Text(loc("net.cut")) }
            HStack(spacing: 8) { dashes.stroke(Theme.crease, style: StrokeStyle(lineWidth: 2.5, dash: [6, 4])).frame(width: 22, height: 2.5); Text(loc("net.fold")) }
        }
        .font(.funnel(16, .subheadline)).foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.7)
        .padding(.horizontal, 15).frame(minHeight: 44).background(Theme.matDeep, in: RoundedRectangle(cornerRadius: 22))
    }
    private var dashes: Path {
        var p = Path()
        p.move(to: CGPoint(x: 0, y: 1)); p.addLine(to: CGPoint(x: 22, y: 1))
        return p
    }
}
