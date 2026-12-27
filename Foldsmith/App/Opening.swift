import SwiftUI

/// When something happened, for the log of a test.
func mark(_ what: String) {
    #if DEBUG
    print(String(format: "MARK %.3f ", Date().timeIntervalSince1970) + what); fflush(stdout)
    Stage.heard(what)
    #endif
}

/// When what is seen. A film runs: the template of the icon folds into a box, others come down around it, the name folds up
/// and the page slides over the table. After the first time it runs faster. A tap ends it.
@MainActor @Observable final class Curtain {
    /// The template of the launch screen has the size it has in the film. It grows, not the film: a film that is smaller than the screen shows its edges.
    private(set) var grown = false
    /// The first picture of the film has come up under the one of the launch screen, which is the same.
    private(set) var lit = false
    /// The film runs.
    private(set) var rolling = false
    /// It has left the place it had on the launch screen.
    private(set) var moving = false
    /// The film is over; the last picture has taken its place.
    private(set) var landed = false
    private(set) var named = false
    private(set) var up = false
    /// Everything stands still.
    private(set) var over = false
    let film = !Preview.on
    let speed: Double
    @ObservationIgnored private var run: Task<Void, Never>?
    @ObservationIgnored private var began = Date.distantPast

    init() {
        speed = UserDefaults.standard.bool(forKey: "opened") ? 1.5 : 1
        if Preview.on { rest() }
    }
    private func rest() { moving = true; landed = true; named = true; up = true; over = true }

    /// The page is there. `calm` leaves out everything that moves.
    func begin(calm: Bool) {
        guard run == nil, !over else { return }
        mark("page there, speed: \(speed)")
        if calm { UserDefaults.standard.set(true, forKey: "opened"); rest(); return }
        began = Date()
        Task { _ = await pause(20); withAnimation(.easeInOut(duration: 0.28)) { grown = true } }
        // a film that does not start must not keep anybody waiting
        run = Task { if await pause(2500 / speed) { finish() } }
    }
    /// The first picture of the film is on the screen.
    func ready() {
        guard !landed, !lit else { return }
        run?.cancel()
        run = Task {
            guard await pause(max(0, 340 - Date().timeIntervalSince(began) * 1000)) else { return }
            withAnimation(.easeOut(duration: 0.2)) { lit = true }
            guard await pause(220) else { return }
            rolling = true
            withAnimation(.easeInOut(duration: 1.3 / speed).delay(0.25 / speed)) { moving = true }
            guard await pause(1950 / speed) else { return }
            named = true
            guard await pause(300 / speed) else { return }
            rise()
            guard await pause(720 / speed) else { return }
            mark("film over")
            withAnimation(.easeOut(duration: 0.25)) { landed = true }
            guard await pause(300) else { return }
            over = true
        }
    }
    func skip() { if !up { run?.cancel(); run = Task { finish() } } }

    private func finish() {
        mark("finish without the film")
        withAnimation(.easeOut(duration: 0.35)) { landed = true }
        named = true
        Task { _ = await pause(120); rise(); _ = await pause(1000); over = true }
    }
    private func rise() {
        UserDefaults.standard.set(true, forKey: "opened")
        withAnimation(.timingCurve(0.16, 0.84, 0.24, 1, duration: 0.95)) { up = true }
    }
    /// False when it was cut short.
    private func pause(_ ms: Double) async -> Bool { (try? await Task.sleep(for: .milliseconds(ms))) != nil }
}

/// The table with the boxes at the top of the first page, and the film that ends in exactly this picture.
struct TableView: View {
    var curtain: Curtain
    /// The whole screen.
    var screen: CGSize

    /// How a film is cut, in points: its size, how much of it lies above the screen and where the template lies at the start.
    private struct Cut { var name: String, w: CGFloat, h: CGFloat, head: CGFloat, start: CGFloat, k: CGFloat }
    private var cut: Cut {
        // a point more than the screen on both sides: the very edge of a film can have another colour
        let wide: CGFloat = screen.width + 2
        if screen.width > 560 { let k: CGFloat = max(1, wide / 1376); return Cut(name: "opening-wide", w: 1376 * k, h: 1500 * k, head: 110 * k, start: 700 * k, k: k) }
        let k: CGFloat = wide / 390
        return Cut(name: "opening-tall", w: 390 * k, h: 850 * k, head: 0, start: 425 * k, k: k)
    }
    var body: some View {
        let c = cut
        // begins where the launch screen shows the template, in the middle of the screen, and covers the whole screen from the start
        let down: CGFloat = curtain.moving ? 0 : screen.height / 2 - (c.start - c.head)
        ZStack {
            // not quite invisible while it loads: a layer that is not drawn may never get its first picture
            if curtain.film && !curtain.over {
                FilmView(name: c.name, speed: curtain.speed, rolling: curtain.rolling) { curtain.ready() }.frame(width: c.w, height: c.h).opacity(curtain.lit ? 1 : 0.02).offset(y: down)
            }
            Album.picture(c.name).resizable().interpolation(.high).frame(width: c.w, height: c.h).opacity(curtain.landed ? 1 : 0)
        }
        .frame(width: c.w, height: c.h)
        .overlay(alignment: .top) {
            if !Preview.on, !curtain.over {
                Image("Start").scaleEffect(curtain.grown ? c.k : 1).frame(width: 1, height: 1).offset(y: c.head + screen.height / 2 - 0.5).opacity(curtain.rolling || curtain.landed ? 0 : 1)
            }
        }
        .offset(y: -c.head)
        .accessibilityHidden(true)
    }
}

/// The name of the app. Its letters are folded up from the table one after the other, like the walls of a box.
struct NameView: View {
    var shown: Bool
    private static let letters: [String] = "Foldsmith".map { String($0) }
    var body: some View {
        HStack(spacing: -1.5) {
            ForEach(Self.letters.indices, id: \.self) { i in
                FoldedLetter(letter: Self.letters[i], part: shown ? 1 : 0)
                    .animation(.timingCurve(0.3, 0.1, 0.25, 1, duration: 0.64).delay(Double(i) * 0.048), value: shown)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Foldsmith").accessibilityAddTraits(.isHeader)
    }
}

private struct FoldedLetter: View, Animatable {
    var letter: String
    var part: Double
    var animatableData: Double { get { part } set { part = newValue } }
    /// Goes a little too far and comes back.
    private var angle: Double { part < 0.68 ? -96 + 110 * part / 0.68 : 14 * (1 - (part - 0.68) / 0.32) }
    var body: some View {
        let light: Double = min(1, part / 0.68), ink = RGB(0x0D3A33).mixed(RGB(1, 1, 1), light)
        Text(verbatim: letter).font(.funnel(43, .largeTitle)).foregroundStyle(Color(rgb: ink)).fixedSize()
            .rotation3DEffect(.degrees(angle), axis: (x: 1, y: 0, z: 0), anchor: UnitPoint(x: 0.5, y: 0.8), perspective: 0.3)
            .opacity(min(1, part / 0.12))
    }
}
