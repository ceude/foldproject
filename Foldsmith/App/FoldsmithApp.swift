import SwiftUI

@main struct FoldsmithApp: App {
    @State private var library = Library()
    @State private var shop = Shop()
    var body: some Scene {
        WindowGroup {
            root.environment(library).environment(shop)
        }
    }
    @ViewBuilder private var root: some View {
        #if DEBUG
        if let s = Demo.screen { Demo.view(s) } else { HomeView() }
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
    static var style: StyleID { UserDefaults.standard.string(forKey: "style").flatMap(StyleID.init(rawValue:)) ?? .gift }
    @ViewBuilder static func view(_ s: String) -> some View {
        switch s {
        case "studio", "export", "along": page(s, style)
        case "tour": Tour()
        case "pay": PaywallView()
        case "settings": SettingsView()
        default: HomeView()
        }
    }
    @ViewBuilder static func page(_ s: String, _ id: StyleID) -> some View {
        switch s {
        case "studio": NavigationStack { StudioView(Catalog.fresh(id)) }
        case "export": ExportView(bench: Bench(Catalog.fresh(id)))
        default: FoldAlongView(bench: Bench(Catalog.fresh(id)))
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
            if at < all { Demo.page(Tour.pages[at % 3], Catalog.all[at / 3].id).id(at) }
            else { VStack { Text(verbatim: "Tour done, \(all) pages").font(.ruler(28)); StillPhoto(stands: Still.window, paper: Shade.table) } }
        }
        .task {
            while at < all { try? await Task.sleep(for: .milliseconds(500)); at += 1 }
        }
    }
}
#endif
