import SwiftUI

struct StudioView: View {
    @State private var bench: Bench
    @State private var flat = false
    @State private var tab = Tab.size
    @State private var export = false
    @State private var along = false
    @Environment(Library.self) private var library
    @Environment(\.horizontalSizeClass) private var width
    enum Tab: Hashable, CaseIterable { case size, stock, look }

    init(_ p: Project) { _bench = State(initialValue: Bench(p)) }

    var body: some View {
        GeometryReader { g in
            if width == .regular && g.size.width > 700 {
                HStack(spacing: 0) {
                    stage(g.safeAreaInsets.top, under: 380)
                    panel.frame(width: 380).background(Color.white, ignoresSafeAreaEdges: .bottom).clipShape(UnevenRoundedRectangle(topLeadingRadius: 24)).background(alignment: .bottom) { Color.white.frame(height: 60).offset(y: 40) }
                }
            } else {
                let tall: CGFloat = min(470, g.size.height * 0.58)
                VStack(spacing: 0) {
                    stage(g.safeAreaInsets.top)
                    panel
                        .frame(height: tall)
                        .background(Color.white, in: UnevenRoundedRectangle(topLeadingRadius: 24, topTrailingRadius: 24))
                        .background(alignment: .bottom) { Color.white.frame(height: 60).offset(y: 40) }
                }
            }
        }
        .background { Theme.mat.ignoresSafeArea() }
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .principal) { Text(bench.spec.style.title).font(.ruler(22, .semi, .headline)).foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.7) }
            ToolbarItem(placement: .topBarTrailing) {
                let kept = library.has(bench.project)
                Button { keep(!kept) } label: { Image(systemName: kept ? "bookmark.fill" : "bookmark").foregroundStyle(.white) }
                    .accessibilityLabel(loc(kept ? "studio.kept" : "studio.keep"))
            }
        }
        .sheet(isPresented: $export) { ExportView(bench: bench) }
        .fullScreenCover(isPresented: $along) { FoldAlongView(bench: bench) }
    }

    private func keep(_ on: Bool) {
        Haptic.done()
        let id = bench.project.id
        if on { library.save(bench.project) } else { library.boxes.removeAll { $0.id == id } }
    }
    private var sides: [(Bool, String)] { [(false, loc("studio.box")), (true, loc("studio.flat"))] }

    private func stage(_ bar: CGFloat, under: CGFloat = 0) -> some View {
        VStack(spacing: 0) {
            ZStack {
                if flat { Color.clear }
                else { Turntable(bench: bench) }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .overlay(alignment: .topTrailing) {
                Choice(items: sides, value: $flat, onMat: true).fixedSize().padding(.trailing, 14)
            }
            FoldBar(bench: bench, start: { along = true }).padding(.horizontal, Theme.side).padding(.bottom, 12)
                .opacity(flat ? 0 : 1).disabled(flat)
                .overlay { if flat { Legend().padding(.horizontal, Theme.side).padding(.bottom, 12) } }
        }
        .background {
            // the mat goes on under the bar above and the page below
            if flat { template(bar) } else { photo(Double(bar), Double(under)) }
        }
    }
    private func photo(_ bar: Double, _ under: Double) -> some View {
        let cell: Double = library.unit == .inch ? 25.4 : 10, side: Double = under > 0 ? 44 : 4
        return BoxPhoto(project: bench.project, fold: bench.fold, camera: bench.camera, ground: Ground.mat(cell: cell), top: bar + 40, side: side, bottom: 98, right: under, margin: 0.03)
            .padding(.bottom, -30).padding(.trailing, CGFloat(-under)).ignoresSafeArea(edges: .top).transition(.opacity)
    }
    private func template(_ bar: CGFloat) -> some View {
        let room = EdgeInsets(top: bar + 62, leading: 36, bottom: 64, trailing: 24)
        return NetPicture(pieces: bench.rig.pieces, paper: bench.art.paper, unit: library.unit, insets: room)
            .background(Theme.mat, ignoresSafeAreaEdges: []).ignoresSafeArea(edges: .top)
    }
    private func title(_ t: Tab) -> String {
        switch t { case .size: loc("tab.size"); case .stock: loc("tab.stock"); case .look: loc("tab.look") }
    }
    private func word(_ t: Tab) -> some View {
        let on = t == tab, ink: Color = on ? Theme.ink : Theme.soft.opacity(0.75)
        return Text(title(t)).font(.ruler(22)).lineLimit(1).minimumScaleFactor(0.7)
            .foregroundStyle(ink)
            .padding(.vertical, 6)
            .overlay(alignment: .bottom) { if on { Rectangle().fill(Theme.cut).frame(height: 2.5) } }
            .padding(.trailing, 10).frame(minHeight: 44)
            .contentShape(Rectangle())
    }

    private var panel: some View {
        VStack(spacing: 0) {
            HStack(spacing: 14) {
                ForEach(Tab.allCases, id: \.self) { t in
                    Button { Haptic.tick(); withAnimation(Theme.spring) { tab = t } } label: { word(t) }
                        .buttonStyle(.plain).chosen(t == tab)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, Theme.side).padding(.top, 8)
            ScrollView {
                Group {
                    switch tab {
                    case .size: SizeTab(bench: bench)
                    case .stock: StockTab(bench: bench)
                    case .look: LookTab(bench: bench)
                    }
                }
                .padding(.horizontal, Theme.side).padding(.top, 10).padding(.bottom, 16)
            }
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.interactively)
            Button { export = true } label: { Text(loc("studio.export")) }.buttonStyle(Solid())
                .padding(.horizontal, Theme.side).padding(.top, 8).padding(.bottom, 6)
        }
    }
}

extension Camera {
    /// Half a degree for every point the finger moves.
    func turned(_ by: CGSize, zoom z: Double) -> Camera {
        var c = self
        let x = Double(by.width), y = Double(by.height)
        c.yaw = yaw - x * 0.5
        c.pitch = clamp(pitch + y * 0.35, 8, 84)
        c.zoom = z
        return c
    }
}

/// The box, turned with one finger and brought closer with two.
struct Turntable: View {
    var bench: Bench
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
        bench.camera = c.turned(by, zoom: bench.camera.zoom)
    }
    private func zoom(_ k: Double) {
        let c: Camera = from ?? bench.camera
        from = c
        bench.camera.zoom = clamp(c.zoom * k, 0.7, 5)
    }
}

/// Folds and unfolds the box. The marks are the steps of the instructions.
struct FoldBar: View {
    var bench: Bench
    var start: () -> Void
    @Environment(\.accessibilityReduceMotion) private var still
    var body: some View {
        HStack(spacing: 12) {
            Button { play() } label: {
                Image(systemName: "play.fill").font(.system(size: 17, weight: .semibold)).foregroundStyle(Theme.mat).frame(width: 44, height: 44).background(.white, in: Circle())
            }
            .buttonStyle(Press()).accessibilityLabel(loc(bench.fold > 0.5 ? "studio.unfold" : "studio.fold"))
            FoldTrack(value: bench.fold, marks: bench.info.steps.map(\.until)) { bench.fold = $0 }
            Button { start() } label: {
                Image(systemName: "list.number").font(.system(size: 18, weight: .medium)).foregroundStyle(.white).frame(width: 44, height: 44).background(Theme.matDeep, in: Circle())
            }
            .buttonStyle(Press()).accessibilityLabel(loc("along.title"))
        }
    }
    private func play() {
        Haptic.tick()
        let to: Double = bench.fold > 0.5 ? 0 : 1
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
        .font(.ruler(17, .medium, .subheadline)).foregroundStyle(.white).lineLimit(1)
        .padding(.horizontal, 14).frame(minHeight: 36).background(Theme.matDeep, in: RoundedRectangle(cornerRadius: 9))
    }
    private var dashes: Path {
        var p = Path()
        p.move(to: CGPoint(x: 0, y: 1)); p.addLine(to: CGPoint(x: 22, y: 1))
        return p
    }
}
