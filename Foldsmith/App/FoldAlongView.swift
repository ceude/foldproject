import SwiftUI

/// The instructions, one step at a time, for a phone that lies on the table while both hands fold.
struct FoldAlongView: View {
    var bench: Bench
    @State private var at = 0
    @State private var fold = 0.0
    @State private var camera: Camera
    @State private var from: Camera?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var still

    /// `step`: the one it begins with, for the pictures; it stands still at its end.
    init(bench: Bench, step: Int = 0) {
        self.bench = bench; _camera = State(initialValue: Camera(yaw: bench.info.yaw, pitch: max(38, 28 + bench.info.tilt)))
        let steps = bench.steps
        if step > 0, steps.indices.contains(step) { _at = State(initialValue: step); _fold = State(initialValue: steps[step].until) }
        #if DEBUG
        // -step 3
        let n = UserDefaults.standard.integer(forKey: "step") - 1
        if steps.indices.contains(n) { _at = State(initialValue: n); _fold = State(initialValue: steps[n].until) }
        // or one that keeps playing: -from 3
        let k = UserDefaults.standard.integer(forKey: "from") - 1
        if steps.indices.contains(k) { _at = State(initialValue: k) }
        #endif
    }

    var body: some View {
        let steps = bench.steps, first = at == 0, last = at == steps.count - 1
        GeometryReader { g in
            let bar = Double(g.safeAreaInsets.top) + 56
            VStack(spacing: 0) {
                Color.clear.contentShape(Rectangle())
                    .gesture(DragGesture(minimumDistance: 4).onChanged { v in turn(v.translation) }.onEnded { _ in from = nil })
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .overlay(alignment: .top) {
                        HStack {
                            Text(loc("along.step", "\(at + 1)", "\(steps.count)")).font(.funnel(22, .headline)).foregroundStyle(.white)
                            Spacer(minLength: 0)
                            Button { dismiss() } label: { Image(systemName: "xmark").font(.system(size: 17, weight: .semibold)).foregroundStyle(.white).frame(width: 44, height: 44).background(Theme.matDeep, in: Circle()) }
                                .buttonStyle(Press()).accessibilityLabel(loc("close"))
                        }
                        .padding(.horizontal, Theme.side).padding(.top, 8)
                    }
                    .background {
                        BoxPhoto(project: bench.project, fold: fold, camera: camera, top: bar, side: 6, bottom: 44, margin: 0.05, guide: true)
                            .padding(.bottom, -30).ignoresSafeArea(edges: .top)
                    }
                VStack(spacing: 0) {
                    Text(loc("step." + steps[at].key)).font(.funnel(27, .title)).foregroundStyle(Theme.ink).lineSpacing(2)
                        .frame(maxWidth: 560, minHeight: 116, alignment: .topLeading)
                        .fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: 10) {
                        Button { go(-1) } label: { Text(loc("along.back")) }.buttonStyle(Outline()).disabled(first).opacity(first ? 0.4 : 1)
                        Button { if last { dismiss() } else { go(1) } } label: { Text(loc(last ? "done" : "along.next")) }.buttonStyle(Solid())
                    }
                    .frame(maxWidth: 560).padding(.top, 14).padding(.bottom, 8)
                }
                .padding(.horizontal, Theme.side).padding(.top, 24).frame(maxWidth: .infinity)
                .background(Color.white, in: UnevenRoundedRectangle(topLeadingRadius: 24, topTrailingRadius: 24))
                .background(alignment: .bottom) { Color.white.frame(height: 60).offset(y: 40) }
            }
        }
        .background { Theme.mat.ignoresSafeArea() }
        .task(id: at) { await show() }
        .cued { at = $0.step; fold = $0.fold; camera = $0.camera }
        .onAppear { Device.awake(true) }
        .onDisappear { Device.awake(false) }
    }

    private func turn(_ by: CGSize) {
        let c: Camera = from ?? camera
        from = c
        camera = c.turned(by, zoom: camera.zoom)
    }
    private func go(_ k: Int) {
        Haptic.tick()
        at = min(bench.steps.count - 1, max(0, at + k))
        if Preview.on { fold = bench.steps[at].until }
    }
    /// Shows the step over and over until the next one is wanted: both hands are busy.
    private func show() async {
        let steps = bench.steps, to = steps[at].until, from = at > 0 ? steps[at - 1].until : to
        #if DEBUG
        if UserDefaults.standard.integer(forKey: "step") > 0 { return }
        #endif
        guard !Preview.on, !Cue.rolling else { return }
        guard !still else { fold = to; return }
        let long = max(1.5, (to - from) * 7)
        func move(_ v: Double, _ s: Double, rest: Double) async -> Bool {
            withAnimation(.easeInOut(duration: s)) { fold = v }
            return (try? await Task.sleep(for: .seconds(s + rest))) != nil
        }
        if abs(fold - from) > 0.001 { guard await move(from, 0.6, rest: 0.2) else { return } }
        guard to > from else { return }
        while await move(to, long, rest: 2.2), await move(from, 0.7, rest: 0.6) {}
    }
}
