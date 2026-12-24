import SwiftUI

struct SettingsView: View {
    @Environment(Library.self) private var library
    @Environment(Shop.self) private var shop
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State private var pay = false
    var body: some View {
        @Bindable var library = library
        VStack(spacing: 0) {
            HStack {
                Text(loc("settings.title")).font(.ruler(28, .semi, .title)).foregroundStyle(Theme.ink).accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
                Button { dismiss() } label: { Image(systemName: "xmark").font(.system(size: 16, weight: .semibold)).foregroundStyle(Theme.ink).frame(width: 44, height: 44).contentShape(Rectangle()) }.buttonStyle(Press()).accessibilityLabel(loc("close"))
            }
            .padding(.leading, Theme.side).padding(.trailing, 10).padding(.top, 16).padding(.bottom, 8)
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Head(loc("settings.unit"))
                    Choice(items: units, value: $library.unit)
                    Head(loc("settings.sheet")).padding(.top, 14)
                    Choice(items: sheets, value: $library.sheet)
                    VStack(spacing: 0) {
                        if shop.unlocked { row(loc("settings.owned"), "checkmark") {} }
                        else { row(loc("settings.unlock"), "lock.fill") { pay = true }; row(loc("pay.restore"), "arrow.clockwise") { Task { await shop.restore() } } }
                        row(loc("settings.help"), "envelope") { open("mailto:support@cudlabs.com?subject=Foldsmith") }
                        row(loc("settings.privacy"), "hand.raised") { open(Links.privacy) }
                        row(loc("settings.terms"), "doc.text") { open(Links.terms) }
                    }
                    .padding(.top, 22)
                    if let n = shop.note { Text(n).font(.subheadline).foregroundStyle(Theme.cut) }
                    Text(verbatim: "Foldsmith " + Device.version).font(.footnote).foregroundStyle(Theme.soft).padding(.top, 6)
                }
                .padding(.horizontal, Theme.side).padding(.bottom, 24)
            }
        }
        .background(Color.white)
        .sheet(isPresented: $pay) { PaywallView() }
    }
    private var units: [(Unit, String)] { Unit.allCases.map { (u: Unit) -> (Unit, String) in (u, loc("unit." + u.rawValue)) } }
    private var sheets: [(Sheet, String)] { [Sheet.a4, Sheet.letter, Sheet.a3, Sheet.tabloid].map { (s: Sheet) -> (Sheet, String) in (s, s.name) } }
    private func open(_ s: String) { if let u = URL(string: s) { openURL(u) } }
    private func row(_ t: String, _ icon: String, _ f: @escaping () -> Void) -> some View {
        Button(action: f) {
            HStack(spacing: 14) {
                Image(systemName: icon).font(.system(size: 17, weight: .medium)).foregroundStyle(Theme.ink).frame(width: 26)
                Text(t).font(.body).foregroundStyle(Theme.ink)
                Spacer(minLength: 0)
            }
            .frame(minHeight: 52).contentShape(Rectangle())
            .overlay(alignment: .top) { Rectangle().fill(Theme.line).frame(height: 1) }
        }
        .buttonStyle(Press())
    }
}

enum Links {
    static let privacy = "https://cudlabs.com/foldsmith/privacy"
    static let terms = "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/"
}
