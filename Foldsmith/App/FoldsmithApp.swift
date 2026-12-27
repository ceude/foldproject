import SwiftUI

@main struct FoldsmithApp: App {
    @State private var library = Library()
    @State private var shop = Shop()
    init() { mark("app starts"); Album.warm() }
    var body: some Scene {
        WindowGroup {
            root.environment(library).environment(shop)
        }
    }
    @ViewBuilder private var root: some View {
        #if DEBUG
        if Cue.rolling { Trailer() } else if let s = Demo.screen { Demo.view(s) } else { HomeView() }
        #else
        HomeView()
        #endif
    }
}

#if DEBUG
/// Opens one screen directly, for the pictures: -screen studio -style round
@MainActor enum Demo {
    static var screen: String? { UserDefaults.standard.string(forKey: "screen") }
    static var owner: Bool { UserDefaults.standard.bool(forKey: "owner") }
    /// So many boxes have been kept, for the pictures: -kept 100
    static var kept: Int { UserDefaults.standard.integer(forKey: "kept") }
    static var style: StyleID { UserDefaults.standard.string(forKey: "style").flatMap(StyleID.init(rawValue:)) ?? .gift }
    @ViewBuilder static func view(_ s: String) -> some View {
        switch s {
        case "studio", "export", "along": page(s, box)
        case "tour": Tour()
        case "pull": Pulled()
        case "pay": PaywallView()
        case "settings": SettingsView()
        // as a sheet over the page of the box, the way it opens in the app
        case "print": page("studio", box).sheet(isPresented: .constant(true)) { ExportView(bench: Bench(box)) }
        case "offer": page("studio", box).sheet(isPresented: .constant(true)) { PaywallView() }
        default: HomeView()
        }
    }
    /// The box to show, in one of the ready-made sizes if asked for: -fit tshirt
    private static var box: Project {
        let name = UserDefaults.standard.string(forKey: "fit")
        if let f = Fits.all.first(where: { (f: Fit) -> Bool in f.name == name }) { return Project(spec: f.spec, art: Catalog.art(f.style)) }
        return Catalog.fresh(style)
    }
    @ViewBuilder static func page(_ s: String, _ p: Project) -> some View {
        switch s {
        case "studio": NavigationStack { StudioView(p) }
        case "export": ExportView(bench: Bench(p))
        default: FoldAlongView(bench: Bench(p))
        }
    }
}

/// Opens every page of every box by itself, to see that none of them stops the app: -screen tour
private struct Tour: View {
    @State private var at = 0
    private static let pages = ["studio", "export", "along"]
    var body: some View {
        let all = Catalog.all.count * Tour.pages.count
        Group {
            if at < all { Demo.page(Tour.pages[at % 3], Catalog.fresh(Catalog.all[at / 3].id)).id(at) }
            else { VStack { Text(verbatim: "Tour done, \(all) pages").font(.funnel(28)); PlateView(name: "offer") } }
        }
        .task {
            while at < all { try? await Task.sleep(for: .milliseconds(500)); at += 1 }
        }
    }
}

/// The page with the offer, always changing its height, as when a finger pulls it: -screen pull
private struct Pulled: View {
    var body: some View {
        TimelineView(.animation) { t in PaywallView().padding(.top, low(t.date)) }
    }
    private func low(_ d: Date) -> CGFloat {
        let t: Double = d.timeIntervalSinceReferenceDate * 5
        return CGFloat(40 + 40 * sin(t))
    }
}
#endif
