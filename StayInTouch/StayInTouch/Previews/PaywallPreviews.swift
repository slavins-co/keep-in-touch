//
//  PaywallPreviews.swift
//  KeepInTouch
//
//  Design-audit previews for the Pro paywall (inventory PW1-PW11). One preview
//  per renderable state, named "Paywall, PW<n> <state>", in inventory order.
//
//  Coverage notes:
//  - PW2 also covers PW9 (copy blocks) and PW8 (the iOS 26+ close role; the
//    pre-26 xmark label cannot render on this SDK).
//  - PW4 and PW5 are split by sub-state: each variant has its own preview.
//  - PW5 also renders at AX 5 (#466): the pinned purchase block keeps the
//    status line above the price in view.
//  - Skipped: PW6 (auto-dismiss on unlock leaves no frame), PW10 (presenter
//    sources, not a paywall render), PW11 (Beta archive never shows it).
//

#if DEBUG
import SwiftUI

// MARK: - Scripted gateway

/// A StoreKit stand-in whose purchase and restore outcomes can be scripted,
/// including never finishing (spinner states).
private struct ScriptedGateway: StoreKitGateway {
    enum Purchase: Sendable { case cancelled, success, pending, fails, hangs }
    enum Sync: Sendable { case succeeds, fails, hangs }

    var products: PreviewStoreKitGateway.Mode = .loaded
    var purchaseOutcome: Purchase = .cancelled
    var syncOutcome: Sync = .succeeds

    func loadProducts(ids: [String]) async throws -> [ProProduct] {
        try await PreviewStoreKitGateway(mode: products).loadProducts(ids: ids)
    }
    func ownedProductIDs() async -> Set<String> { [] }
    func purchase(productID: String) async throws -> PurchaseOutcome {
        switch purchaseOutcome {
        case .cancelled: return .cancelled
        case .success: return .success
        case .pending: return .pending
        case .fails: throw CancellationError()
        case .hangs:
            try await Task.sleep(for: .seconds(3600))
            return .cancelled
        }
    }
    func sync() async throws {
        switch syncOutcome {
        case .succeeds: return
        case .fails: throw CancellationError()
        case .hangs: try await Task.sleep(for: .seconds(3600))
        }
    }
    func transactionUpdates() -> AsyncStream<Void> { AsyncStream { $0.finish() } }
}

// MARK: - Stage

private enum PaywallAction { case none, buy, restore }

/// The real PaywallView with a scripted PurchaseManager. `action` runs as the view appears.
@MainActor
private struct PaywallStage: View {
    @StateObject private var manager: PurchaseManager
    private let action: PaywallAction

    init(gateway: ScriptedGateway = ScriptedGateway(), action: PaywallAction = .none, recheckDelay: Duration = .seconds(3600)) {
        let stack = PreviewStore.make(specs: [])
        _manager = StateObject(wrappedValue: PurchaseManager(
            gateway: gateway,
            settingsRepository: CoreDataAppSettingsRepository(context: stack.viewContext),
            writeCache: { _ in },
            reloadWidgets: {},
            grantsProForTesting: false,
            entitlementRecheckDelay: recheckDelay
        ))
        self.action = action
    }

    var body: some View {
        PaywallView(source: "settings_upgrade")
            .environmentObject(manager)
            .task {
                guard action != .none else { return }
                switch action {
                case .buy: await manager.purchase()
                case .restore: await manager.restore()
                case .none: break
                }
            }
    }
}

// MARK: - Previews

#Preview("Paywall, PW1 loading price") {
    PaywallStage(gateway: ScriptedGateway(products: .hang))
}

#Preview("Paywall, PW2 price loaded (also PW8, PW9)") {
    PaywallStage()
}

#Preview("Paywall, PW3 App Store unreachable, Try Again") {
    PaywallStage(gateway: ScriptedGateway(products: .failed))
}

#Preview("Paywall, PW4 purchasing spinner") {
    PaywallStage(gateway: ScriptedGateway(purchaseOutcome: .hangs), action: .buy)
}

#Preview("Paywall, PW4 unlocking Pro") {
    PaywallStage(gateway: ScriptedGateway(purchaseOutcome: .success), action: .buy)
}

#Preview("Paywall, PW4 waiting for approval (also PW5 message)") {
    PaywallStage(gateway: ScriptedGateway(purchaseOutcome: .pending), action: .buy)
}

#Preview("Paywall, PW4 restoring spinner") {
    PaywallStage(gateway: ScriptedGateway(syncOutcome: .hangs), action: .restore)
}

#Preview("Paywall, PW5 purchase went through, not unlocked") {
    PaywallStage(gateway: ScriptedGateway(purchaseOutcome: .success), action: .buy, recheckDelay: .milliseconds(10))
}

#Preview("Paywall, PW5 purchase could not be completed") {
    PaywallStage(gateway: ScriptedGateway(purchaseOutcome: .fails), action: .buy)
}

#Preview("Paywall, PW5 no previous purchase found") {
    PaywallStage(action: .restore)
}

#Preview("Paywall, PW7 accessibility size") {
    PaywallStage()
        .dynamicTypeSize(.accessibility3)
}

#Preview("Paywall, Bold Text, price loaded") {
    PaywallStage()
        .previewBoldText()
}

// P24 (#466): the purchase block stays pinned at accessibility sizes, so the
// status line, the price and Restore are in view without scrolling.
#Preview("Paywall, PW5 waiting for approval at AX 5") {
    PaywallStage(gateway: ScriptedGateway(purchaseOutcome: .pending), action: .buy)
        .dynamicTypeSize(.accessibility5)
}

#Preview("Paywall, PW5 purchase could not be completed at AX 5") {
    PaywallStage(gateway: ScriptedGateway(purchaseOutcome: .fails), action: .buy)
        .dynamicTypeSize(.accessibility5)
}
#endif
