import StoreKit
import SwiftUI
import UIKit

/// One purchase unlocks everything for good.
@MainActor @Observable final class Shop {
    static let id = "com.ceude.foldsmith.full"
    private(set) var product: Product?
    #if DEBUG
    private(set) var unlocked = Demo.owner || UserDefaults.standard.bool(forKey: "full")
    #else
    private(set) var unlocked = UserDefaults.standard.bool(forKey: "full")
    #endif
    private(set) var busy = false
    var note: String?
    @ObservationIgnored private var updates: Task<Void, Never>?

    init() {
        updates = Task { [weak self] in
            for await r in StoreKit.Transaction.updates { if case .verified(let t) = r { await t.finish() }; await self?.refresh() }
        }
        Task { await refresh(); await load() }
    }

    func load() async { if product == nil { product = try? await Product.products(for: [Self.id]).first } }

    func refresh() async {
        var has = false
        for await r in StoreKit.Transaction.currentEntitlements { if case .verified(let t) = r, t.productID == Self.id, t.revocationDate == nil { has = true } }
        set(has)
    }
    private func set(_ on: Bool) {
        #if DEBUG
        if Demo.owner { return }
        #endif
        UserDefaults.standard.set(on, forKey: "full")
        if on != unlocked { withAnimation(Theme.spring) { unlocked = on } }
    }

    func buy() async {
        note = nil; busy = true
        defer { busy = false }
        await load()
        guard let product else { note = loc("pay.unavailable"); return }
        do {
            switch try await product.purchase() {
            case .success(let r):
                guard case .verified(let t) = r else { note = loc("pay.failed"); return }
                await t.finish(); set(true)
            case .pending: note = loc("pay.pending")
            case .userCancelled: break
            @unknown default: break
            }
        } catch { note = loc("pay.failed") }
    }

    func restore() async {
        note = nil; busy = true
        defer { busy = false }
        try? await AppStore.sync()
        await refresh()
        if unlocked { Haptic.done() } else { note = loc("pay.nothing") }
    }

    func can(_ s: StyleID) -> Bool { unlocked || Catalog.info(s).free }
    /// Asks for a rating, once, after the third template has left the app.
    func thank() {
        let d = UserDefaults.standard, n = d.integer(forKey: "made") + 1
        d.set(n, forKey: "made")
        guard n == 3 else { return }
        Task {
            try? await Task.sleep(for: .seconds(4))
            if let s = UIApplication.shared.connectedScenes.first(where: { $0.activationState == .foregroundActive }) as? UIWindowScene { AppStore.requestReview(in: s) }
        }
    }
    /// In the money of the user's store.
    var price: String? { product?.displayPrice }
}
