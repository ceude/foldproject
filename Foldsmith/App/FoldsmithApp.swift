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
        case "studio": NavigationStack { StudioView(Catalog.fresh(style)) }
        case "export": ExportView(bench: Bench(Catalog.fresh(style)))
        case "along": FoldAlongView(bench: Bench(Catalog.fresh(style)))
        case "pay": PaywallView()
        case "settings": SettingsView()
        default: HomeView()
        }
    }
}
#endif
