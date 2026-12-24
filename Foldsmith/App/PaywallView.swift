import SwiftUI

struct PaywallView: View {
    @Environment(Shop.self) private var shop
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        VStack(spacing: 0) {
            PlateView(name: "offer", middle: true).padding(.horizontal, 26).padding(.top, 30).padding(.bottom, 22)
                .overlay(alignment: .topTrailing) {
                    Button { dismiss() } label: { Image(systemName: "xmark").font(.system(size: 16, weight: .semibold)).foregroundStyle(.white).frame(width: 44, height: 44).contentShape(Rectangle()) }
                        .buttonStyle(Press()).accessibilityLabel(loc("close")).padding(.top, 8).padding(.trailing, 8)
                }
            .frame(maxWidth: .infinity, minHeight: 110, maxHeight: .infinity)
            .background(Theme.mat)
            .clipped()
            VStack(alignment: .leading, spacing: 14) {
                Text(loc("pay.title", "\(Catalog.all.count)")).font(.funnel(31, .title)).foregroundStyle(Theme.ink).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
                VStack(alignment: .leading, spacing: 11) {
                    line(loc("pay.boxes", "\(Catalog.all.count - Catalog.free)"))
                    line(loc("pay.files"))
                    line(loc("pay.updates"))
                }
                if let note = shop.note { Text(note).font(.subheadline).foregroundStyle(Theme.cut).fixedSize(horizontal: false, vertical: true) }
                Button { buy() } label: { Text(offer) }.buttonStyle(Solid()).disabled(shop.busy)
                Text(loc("pay.once")).font(.footnote).foregroundStyle(Theme.soft).multilineTextAlignment(.center).frame(maxWidth: .infinity)
                Button { restore() } label: { Text(loc("pay.restore")).font(.subheadline.weight(.medium)).foregroundStyle(Theme.ink).frame(maxWidth: .infinity, minHeight: 44).contentShape(Rectangle()) }.buttonStyle(Press()).disabled(shop.busy)
            }
            .padding(.horizontal, Theme.side).padding(.top, 20)
            // the words and buttons first, the picture takes what is left
            .layoutPriority(1)
        }
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .background(Color.white)
        .task { await shop.load() }
    }
    private var offer: String {
        if let p = shop.price { return loc("pay.buy", p) }
        return loc("pay.buy.plain")
    }
    private func buy() { Task { await shop.buy(); if shop.unlocked { dismiss() } } }
    private func restore() { Task { await shop.restore(); if shop.unlocked { dismiss() } } }
    private func line(_ t: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 11) {
            Image(systemName: "checkmark").font(.system(size: 14, weight: .bold)).foregroundStyle(Theme.cut)
            Text(t).font(.body).foregroundStyle(Theme.ink).fixedSize(horizontal: false, vertical: true)
        }
    }
}
