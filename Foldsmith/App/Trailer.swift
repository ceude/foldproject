import SwiftUI

/// What is on the screen at one moment of the film for the App Store. The app plays it by itself and the simulator records it: -film studio.
/// None of it is in the app that people get.
struct Cue: Equatable {
    enum Page { case studio, print, along }
    var page = Page.studio, tab = StudioView.Tab.size
    var spec: BoxSpec, art = Art(.sun, .none, .white), fold = 1.0, camera = Camera()
    /// The measure on the ruler, the machine instead of the printer, the step of the instructions.
    var dim: Dim?, cutter = false, step = 0
    @MainActor func show(on b: Bench) {
        if b.spec != spec { b.spec = spec }
        if b.art != art { b.art = art }
        if b.fold != fold { b.fold = fold }
        if b.camera != camera { b.camera = camera }
    }
}

#if DEBUG && canImport(UIKit)
import UIKit

extension Cue {
    static let long = 17.5
    /// How far something is that begins and ends slowly, or that is pushed and runs out.
    private static func ease(_ t: Double, _ a: Double, _ b: Double) -> Double { let k = clamp((t - a) / (b - a), 0, 1); return k * k * (3 - 2 * k) }
    private static func glide(_ t: Double, _ a: Double, _ b: Double) -> Double { 1 - pow(1 - clamp((t - a) / (b - a), 0, 1), 3) }
    private static let papers: [Art] = [Art(.sun, .none, .white), Art(.blush, .dots, .white), Art(.navy, .stars, .cream), Art(.mint, .gingham, .white), Art(.rose, .hearts, .white), Art(.lilac, .terrazzo, .cream), Art(.sky, .stripes, .white), Art(.cream, .waves, .rose)]

    /// The film at so many seconds.
    static func at(_ t: Double, inch: Bool) -> Cue {
        // a box that is too large, and the one that fits
        let one: Double = inch ? 25.4 : 1
        let big = V3(inch ? 6 : 150, inch ? 4.5 : 115, inch ? 2.5 : 62) * one, small = V3(inch ? 3.25 : 83, inch ? 2.25 : 57, inch ? 1.25 : 32) * one
        let w = big.x + (small.x - big.x) * glide(t, 2.9, 3.95), d = big.y + (small.y - big.y) * glide(t, 4.15, 5.05), h = big.z + (small.z - big.z) * glide(t, 5.25, 6.05)
        var c = Cue(spec: BoxSpec(.gift, w, d, h, lid: inch ? 25.4 : 25))
        let info = Catalog.info(.gift), yaw = info.yaw
        switch t {
        case ..<7.5:
            // it stays on the same mat: what shrinks is the box
            let size: Double = (w * w + d * d + h * h).squareRoot(), full: Double = (big.x * big.x + big.y * big.y + big.z * big.z).squareRoot()
            let near: Double = max(0.7, 1.12 * size / full)
            c.camera = Camera(yaw: yaw - 13 + t * 3.4, pitch: 28 + 5 * ease(t, 0, 2.5) - 4 * ease(t, 6.1, 7.4), zoom: near + 0.26 * ease(t, 6.1, 7.4))
            c.fold = info.show + (0.96 - info.show) * (1 - ease(t, 0, 1.3)) + (1 - info.show) * ease(t, 6.15, 6.95)
            c.dim = t < 4.05 ? .w : t < 5.15 ? .d : .h
        case ..<10:
            c.page = .print; c.cutter = t >= 8.75; c.dim = .h
        case ..<15:
            let steps = info.steps, one: Double = 5 / Double(steps.count), i = min(steps.count - 1, Int((t - 10) / one)), a: Double = 10 + Double(i) * one
            let from: Double = i > 0 ? steps[i - 1].until : 0
            c.page = .along; c.step = i; c.dim = .h
            c.fold = from + (steps[i].until - from) * ease(t, a + 0.06, a + one - 0.2)
            c.camera = Camera(yaw: yaw - 12 + (t - 10) * 4, pitch: 40 - (t - 10) * 1.6)
        default:
            c.tab = .look; c.dim = .h
            c.art = papers[min(papers.count - 1, Int((t - 15) / 0.3125))]
            c.camera = Camera(yaw: yaw - 24 + (t - 15) * 19, pitch: 27, zoom: 0.92)
        }
        return c
    }
}

/// Plays the film. A row of black and white fields at the foot of the screen says which picture of it is there.
@MainActor @Observable final class Stage: NSObject {
    static let shared = Stage(), film: String? = UserDefaults.standard.string(forKey: "film")
    private(set) var cue: Cue?
    @ObservationIgnored private var strip: UIWindow?
    @ObservationIgnored private var fields: [CALayer] = []
    @ObservationIgnored private var link: CADisplayLink?
    @ObservationIgnored private var began = 0.0

    /// Frame by frame, each as long as it takes to be drawn and seen.
    func roll() async {
        let n = Int((Cue.long * 30).rounded()), inch = Locale.current.measurementSystem == .us
        func wait(_ ms: Int) async { try? await Task.sleep(for: .milliseconds(ms)) }
        cue = Cue.at(0, inch: inch); await wait(9000) // the simulator takes its time before it records
        for i in 0..<n {
            let c = Cue.at(Double(i) / 30, inch: inch)
            show(0); await wait(20)
            if c.page != cue?.page {
                // one page goes before the next one comes
                if cue?.page != .studio { var b = c; b.page = .studio; cue = b; await wait(1300) }
                cue = c; await wait(1600)
            }
            cue = c; await wait(24); await wait(18)
            show(i + 1); await wait(54)
        }
        show(8190); await wait(1500); mark("film done")
    }
    /// The other parts play as they are: from here on the fields count sixtieths of a second.
    nonisolated static func heard(_ what: String) { if what.hasPrefix("page there") { Task { @MainActor in if film == "home" || film == "open" { shared.count() } } } }
    private func count() {
        guard link == nil else { return }
        began = CACurrentMediaTime(); link = CADisplayLink(target: self, selector: #selector(tick)); link?.add(to: .main, forMode: .common)
    }
    @objc private func tick() { show(min(8190, Int((CACurrentMediaTime() - began) * 60) + 1)) }

    private func show(_ n: Int) {
        if strip == nil, let s = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first {
            let w = UIWindow(windowScene: s), all = s.screen.bounds
            w.frame = CGRect(x: (all.width - 320) / 2, y: all.height - 66, width: 320, height: 24); w.windowLevel = .alert + 1; w.isUserInteractionEnabled = false; w.backgroundColor = .black
            for i in 0..<16 { let l = CALayer(); l.frame = CGRect(x: i * 20, y: 0, width: 20, height: 24); w.layer.addSublayer(l); fields.append(l) }
            w.isHidden = false; strip = w
        }
        // white, black, thirteen places of the number, and whether there is an odd number of them
        let bits = [true, false] + (0..<13).map { n >> (12 - $0) & 1 == 1 } + [n.nonzeroBitCount % 2 == 1]
        CATransaction.begin(); CATransaction.setDisableActions(true)
        for (l, b) in zip(fields, bits) { l.backgroundColor = b ? UIColor.white.cgColor : UIColor.black.cgColor }
        CATransaction.commit()
    }
}

struct Trailer: View {
    @State private var path = [Project(spec: Cue.at(0, inch: false).spec, art: Art(.sun, .none, .white))]
    var body: some View {
        NavigationStack(path: $path) {
            Theme.mat.ignoresSafeArea().toolbar(.hidden, for: .navigationBar).navigationDestination(for: Project.self) { StudioView($0) }
        }
        .tint(Theme.ink).task { await Stage.shared.roll() }
    }
}

extension Cue { @MainActor static var rolling: Bool { Stage.film == "studio" } }
extension View {
    func cued(_ f: @escaping @MainActor (Cue) -> Void) -> some View { onChange(of: Stage.shared.cue, initial: true) { _, c in if let c { f(c) } } }
}
#else
extension Cue { static let rolling = false }
extension View { func cued(_ f: @escaping @MainActor (Cue) -> Void) -> some View { self } }
#endif
