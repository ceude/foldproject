import AVFoundation
import SwiftUI
import UIKit

// Everything that needs UIKit. The preview on Linux has its own version of this file.

/// Text in the user's language, with arguments filled in.
func loc(_ key: String, _ args: String...) -> String { fill(Bundle.main.localizedString(forKey: key, value: nil, table: nil), args) }

@MainActor enum Haptic {
    private static let light = UISelectionFeedbackGenerator(), note = UINotificationFeedbackGenerator()
    static func tick() { light.selectionChanged() }
    static func done() { note.notificationOccurred(.success) }
}

@MainActor enum Device {
    static var version: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "" }
    /// Keeps the screen on while both hands are busy.
    static func awake(_ on: Bool) { UIApplication.shared.isIdleTimerDisabled = on }

    /// Prints the pages as they are. AirPrint offers the sizes the printer has; the one chosen in the app comes first.
    static func print(_ url: URL, _ name: String, _ sheet: Sheet) {
        let info = UIPrintInfo(dictionary: nil)
        info.jobName = "Foldsmith " + name
        info.outputType = .general
        let c = UIPrintInteractionController.shared
        c.printInfo = info
        c.printingItem = url
        let choose = PaperChoice(sheet)
        c.delegate = choose
        PaperChoice.now = choose
        guard var top = UIApplication.shared.connectedScenes.compactMap({ ($0 as? UIWindowScene)?.keyWindow?.rootViewController }).first else { return }
        while let next = top.presentedViewController { top = next }
        if UIDevice.current.userInterfaceIdiom == .pad, let v = top.view { c.present(from: CGRect(x: v.bounds.midX, y: v.bounds.maxY - 90, width: 1, height: 1), in: v, animated: true) }
        else { c.present(animated: true) }
    }
}

private final class PaperChoice: NSObject, UIPrintInteractionControllerDelegate {
    /// The controller does not keep its delegate.
    @MainActor static var now: PaperChoice?
    private let size: CGSize
    init(_ s: Sheet) { size = CGSize(width: s.size.x * 72 / 25.4, height: s.size.y * 72 / 25.4) }
    func printInteractionController(_ c: UIPrintInteractionController, choosePaper list: [UIPrintPaper]) -> UIPrintPaper { UIPrintPaper.bestPaper(forPageSize: size, withPapersFrom: list) }
}

/// Pictures for the preview on Linux are made at once; here they may take their time.
enum Preview { static let on = false }

extension Image {
    init(raster r: Raster) {
        let info = CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue)
        guard let data = CGDataProvider(data: Data(r.px) as CFData), let space = CGColorSpace(name: CGColorSpace.sRGB),
              let i = CGImage(width: r.w, height: r.h, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: r.w * 4, space: space, bitmapInfo: info, provider: data, decode: nil, shouldInterpolate: true, intent: .defaultIntent)
        else { self.init(uiImage: UIImage()); return }
        self.init(decorative: i, scale: 1)
    }
}

/// The system's share page: save to Files, AirDrop to the computer, open in the cutting app.
struct ShareSheet: UIViewControllerRepresentable {
    var file: SharedFile
    func makeUIViewController(context: Context) -> UIActivityViewController { UIActivityViewController(activityItems: [file.url], applicationActivities: nil) }
    func updateUIViewController(_ c: UIActivityViewController, context: Context) {}
}

/// Rows that something lies on: closed, only the upper `peek` points are left of them. They stay where they are while it moves away.
struct Drape<C: View>: View {
    var open: Bool
    var peek: CGFloat
    @ViewBuilder var content: C
    var body: some View { Cover(open: open ? 1 : 0, peek: peek) { content }.clipped() }
}
private struct Cover: Layout {
    var open: Double
    var peek: CGFloat
    var animatableData: Double { get { open } set { open = newValue } }
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let all: CGSize = subviews.first?.sizeThatFits(ProposedViewSize(width: proposal.width, height: nil)) ?? .zero
        return CGSize(width: proposal.width ?? all.width, height: max(0, peek + (all.height - peek) * CGFloat(open)))
    }
    func placeSubviews(in b: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: b.origin, anchor: .topLeading, proposal: ProposedViewSize(width: b.width, height: nil))
    }
}

/// The finished pictures of the app, unpacked before they are needed.
enum Album {
    private static let lock = NSCondition()
    nonisolated(unsafe) private static var open: [String: UIImage] = [:]
    /// What another thread is unpacking just now.
    nonisolated(unsafe) private static var busy: Set<String> = []

    private static func load(_ name: String) -> UIImage {
        lock.lock()
        while busy.contains(name) { lock.wait() }
        if let have = open[name] { lock.unlock(); return have }
        busy.insert(name); lock.unlock()
        let packed: UIImage? = Bundle.main.url(forResource: name, withExtension: "webp").flatMap { UIImage(contentsOfFile: $0.path) }
        let i: UIImage = packed?.preparingForDisplay() ?? packed ?? UIImage()
        lock.lock(); open[name] = i; busy.remove(name); lock.broadcast(); lock.unlock()
        return i
    }
    static func picture(_ name: String) -> Image { Image(uiImage: load(name)) }
    /// Away from the main thread, several at a time, in the order of the first page.
    static func warm() {
        let names: [String] = Catalog.all.map { "box-" + $0.id.rawValue } + ["box-offer"]
        DispatchQueue.global(qos: .userInitiated).async {
            DispatchQueue.concurrentPerform(iterations: names.count) { _ = load(names[$0]) }
            mark("pictures unpacked")
        }
    }
}

/// Plays a film of the app once, without a sound. Says when its first picture is there and waits with it.
struct FilmView: UIViewRepresentable {
    var name: String
    var speed: Double
    var rolling: Bool
    var ready: @MainActor () -> Void
    func makeUIView(context: Context) -> Projector { Projector(name, ready) }
    func updateUIView(_ v: Projector, context: Context) { if rolling { v.roll(speed) } }
}

final class Projector: UIView {
    override class var layerClass: AnyClass { AVPlayerLayer.self }
    private let player = AVPlayer()
    private var watch: NSKeyValueObservation?
    private var ready: (@MainActor () -> Void)?
    private var rolls = false
    init(_ name: String, _ ready: @escaping @MainActor () -> Void) {
        super.init(frame: .zero)
        isUserInteractionEnabled = false
        // music from another app goes on
        try? AVAudioSession.sharedInstance().setCategory(.ambient)
        guard let screen = layer as? AVPlayerLayer, let u = Bundle.main.url(forResource: name, withExtension: "mp4") else { return }
        player.isMuted = true; player.automaticallyWaitsToMinimizeStalling = false; player.allowsExternalPlayback = false; player.preventsDisplaySleepDuringVideoPlayback = false
        screen.videoGravity = .resize; screen.player = player
        player.replaceCurrentItem(with: AVPlayerItem(url: u))
        self.ready = ready
        watch = screen.observe(\.isReadyForDisplay, options: [.initial, .new]) { [weak self] _, _ in DispatchQueue.main.async { self?.look() } }
    }
    private func look() {
        guard let say = ready, let screen = layer as? AVPlayerLayer, screen.isReadyForDisplay else { return }
        ready = nil; watch = nil
        mark("film ready")
        say()
    }
    required init?(coder: NSCoder) { fatalError() }
    func roll(_ speed: Double) { if !rolls { rolls = true; mark("film rolls"); player.playImmediately(atRate: Float(speed)) } }
}

/// Where the sheets on the home screen begin. SwiftUI's own way of scrolling to a view finds none of them there, so the page is moved by its scroll view.
@MainActor final class Posts: NSObject {
    private struct Held { weak var view: UIView? }
    /// By shelf; what somebody has kept has none.
    private var held: [Shelf?: Held] = [:]
    private weak var post: UIView?
    private weak var page: UIScrollView?
    private var link: CADisplayLink?
    /// How far below the top of the screen a sheet begins that has opened: its tab stands right under the clock.
    var high: CGFloat = 0
    private var from: CGFloat = 0, last: CGFloat = 0, began = 0.0, still = 0, calm = false
    func set(_ v: UIView, _ s: Shelf?) { held[s] = Held(view: v) }
    /// Brings a sheet up there, as fast as the sheets slide.
    func raise(_ s: Shelf?, calm: Bool) {
        stop(); post = held[s]?.view
        var up = post?.superview
        while let u = up, !(u is UIScrollView) { up = u.superview }
        page = up as? UIScrollView
        guard let page else { return }
        self.calm = calm; from = page.contentOffset.y; last = .infinity; began = CACurrentMediaTime(); still = 0
        let l = CADisplayLink(target: self, selector: #selector(step)); l.add(to: .main, forMode: .common); link = l
    }
    private func stop() { link?.invalidate(); link = nil }
    /// The sheet may be on its way itself, because one above it opens or the page has only just come up. So its place is looked up for every picture, until it rests.
    @objc private func step(_ l: CADisplayLink) {
        guard let post, let page, post.window != nil, !page.isTracking else { stop(); return }
        let t: Double = l.targetTimestamp - began, p: Double = calm ? 1 : Theme.slider.value(target: 1.0, time: max(0, t))
        let end: CGFloat = max(0, page.contentSize.height + page.adjustedContentInset.bottom - page.bounds.height)
        let to: CGFloat = min(end, max(0, post.convert(CGPoint.zero, to: page).y - high))
        still = abs(to - last) < 0.5 ? still + 1 : 0; last = to
        let done: Bool = (t > 0.7 && still > 5) || t > 3
        page.contentOffset.y = done ? to : from + (to - from) * CGFloat(p)
        if done { stop(); mark("sheet at \(Int(post.convert(CGPoint.zero, to: nil).y.rounded())), wanted \(Int(high))") }
    }
}
struct Post: UIViewRepresentable {
    var posts: Posts, shelf: Shelf?
    func makeUIView(context: Context) -> UIView { let v = UIView(); v.isUserInteractionEnabled = false; posts.set(v, shelf); return v }
    func updateUIView(_ v: UIView, context: Context) { posts.set(v, shelf) }
}

/// The feel of a ruler that is pushed along with a finger: the system's own scrolling, which always comes to rest on a mark. It draws nothing itself.
struct Glide: UIViewRepresentable {
    /// The mark it stands on, and the first and the last one.
    var mark: Int, first: Int, last: Int
    /// Points from one mark to the next.
    var pitch: CGFloat
    /// Where it is, between the marks too.
    var moved: @MainActor (Double) -> Void
    /// A new mark was chosen with the finger.
    var picked: @MainActor (Int) -> Void

    func makeUIView(context: Context) -> Rail { Rail() }
    func updateUIView(_ v: Rail, context: Context) { v.set(self) }
}

final class Rail: UIScrollView, UIScrollViewDelegate {
    private var now: Glide?
    private var laid = CGSize.zero, at = 0, quiet = false
    override init(frame: CGRect) {
        super.init(frame: frame)
        showsHorizontalScrollIndicator = false; showsVerticalScrollIndicator = false
        alwaysBounceHorizontal = true; contentInsetAdjustmentBehavior = .never
        delegate = self
        addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(tapped)))
    }
    required init?(coder: NSCoder) { fatalError() }

    private func place(_ m: Double) -> CGFloat { guard let g = now else { return 0 }; return CGFloat(m - Double(g.first)) * g.pitch - contentInset.left }
    private func reading(_ x: CGFloat) -> Double { guard let g = now else { return 0 }; return Double(g.first) + Double((x + contentInset.left) / g.pitch) }
    private func nearest(_ m: Double) -> Int { guard let g = now else { return 0 }; return min(g.last, max(g.first, Int(m.rounded()))) }
    private var held: Bool { isTracking || isDragging || isDecelerating }

    func set(_ g: Glide) {
        let fresh = now == nil || now?.first != g.first || now?.last != g.last || now?.pitch != g.pitch
        now = g
        if fresh { laid = .zero; at = g.mark; setNeedsLayout(); return }
        guard g.mark != at, !held else { return }
        at = g.mark
        if laid.width > 0 { setContentOffset(CGPoint(x: place(Double(at)), y: 0), animated: window != nil) }
    }
    override func layoutSubviews() {
        super.layoutSubviews()
        guard let g = now, bounds.width > 0, laid != bounds.size else { return }
        laid = bounds.size; quiet = true
        contentInset = UIEdgeInsets(top: 0, left: bounds.width / 2, bottom: 0, right: bounds.width / 2)
        contentSize = CGSize(width: CGFloat(g.last - g.first) * g.pitch, height: bounds.height)
        contentOffset = CGPoint(x: place(Double(at)), y: 0)
        quiet = false
    }

    func scrollViewDidScroll(_ s: UIScrollView) {
        guard !quiet, let g = now, laid.width > 0 else { return }
        let m = reading(contentOffset.x)
        g.moved(m)
        guard held else { return }
        let n = nearest(m)
        if n != at { at = n; Haptic.tick(); g.picked(n) }
    }
    func scrollViewWillEndDragging(_ s: UIScrollView, withVelocity v: CGPoint, targetContentOffset t: UnsafeMutablePointer<CGPoint>) { t.pointee.x = place(Double(nearest(reading(t.pointee.x)))) }
    func scrollViewDidEndDragging(_ s: UIScrollView, willDecelerate on: Bool) { if !on { rest() } }
    func scrollViewDidEndDecelerating(_ s: UIScrollView) { rest() }
    /// A box cannot have every size: a lid is never higher than its box. Then the ruler goes back to what the box really has.
    private func rest() {
        guard let g = now, g.mark != at else { return }
        at = g.mark
        setContentOffset(CGPoint(x: place(Double(at)), y: 0), animated: true)
    }
    @objc private func tapped(_ t: UITapGestureRecognizer) {
        guard let g = now else { return }
        let n = nearest(reading(t.location(in: self).x - bounds.width / 2))
        Haptic.tick(); g.picked(n)
    }
}
