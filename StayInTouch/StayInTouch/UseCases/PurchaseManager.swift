//
//  PurchaseManager.swift
//  KeepInTouch
//
//  App-wide source of truth for Pro entitlement (#351). Computes
//  `isPro = grandfathered || owns the non-consumable`, publishes it for the UI,
//  and is the AUTHORITATIVE writer of the App Group entitlement cache - it can
//  both grant Pro and clear it (on refund/revocation), unlike the launch
//  bootstrap which is set-only.
//
//  StoreKit access is isolated behind `StoreKitGateway` so this type's logic is
//  unit-tested with a fake. Grandfather status is read from persisted AppSettings.
//

import Combine
import Foundation

@MainActor
final class PurchaseManager: ObservableObject {
    /// Where the Pro product's display info stands (#410). Drives the paywall's
    /// buy button: a spinner while loading, the StoreKit price once loaded, and a
    /// calm "Try Again" message when the App Store can't be reached.
    enum ProductState: Equatable {
        case loading
        case loaded(ProProduct)
        case failed

        var product: ProProduct? {
            if case .loaded(let product) = self { return product }
            return nil
        }
    }

    /// The most recent purchase or restore activity (#410). `purchasing` and
    /// `restoring` are in flight; `unlocking` is a completed purchase waiting for
    /// the entitlement to appear; `pending` is Ask to Buy waiting on approval;
    /// `purchased` means the action ended with Pro unlocked.
    enum PurchaseState: Equatable {
        case idle
        case purchasing
        case restoring
        case unlocking
        case pending
        case purchased
    }

    /// Effective Pro status: grandfathered OR owns the Pro non-consumable.
    @Published private(set) var isPro: Bool
    @Published private(set) var productState: ProductState = .loading
    @Published private(set) var purchaseState: PurchaseState = .idle
    /// User-facing message for the most recent purchase/restore failure or pending
    /// state. Cleared when a new action starts, on retry, and when the paywall appears.
    @Published private(set) var statusMessage: String?

    /// Display info for the Pro product (nil until loaded, or if loading failed).
    var proProduct: ProProduct? { productState.product }
    /// True while a purchase, restore or post-purchase unlock is in flight.
    var isProcessing: Bool {
        purchaseState == .purchasing || purchaseState == .restoring || purchaseState == .unlocking
    }
    /// True while an Ask to Buy purchase awaits approval; buying again is blocked.
    var isPurchasePending: Bool { purchaseState == .pending }

    private let gateway: StoreKitGateway
    private let settingsRepository: AppSettingsRepository
    private let writeCache: (Bool) -> Void
    private let reloadWidgets: () -> Void
    /// TestFlight/sandbox beta override (#362). Defaulted from the real bundle for
    /// production; injected explicitly in tests so they never read the bundle.
    private let grantsProForTesting: Bool
    private var updatesTask: Task<Void, Never>?
    private var isLoadingProduct = false
    /// Bumped when a load starts or times out, so a stale load can't overwrite state.
    private var loadGeneration = 0
    /// Orders entitlement scans, so an older scan that finishes late can't
    /// overwrite what a newer one found.
    private var scansStarted = 0
    private var latestScanApplied = 0
    /// How long a product load may run before the paywall shows "Try Again" (#410).
    private let loadTimeout: Duration
    /// Pause before the one extra entitlement check after a purchase succeeds but
    /// Pro hasn't appeared yet (#410).
    private let entitlementRecheckDelay: Duration

    init(
        gateway: StoreKitGateway,
        settingsRepository: AppSettingsRepository,
        writeCache: @escaping (Bool) -> Void = { EntitlementCache.write(isPro: $0) },
        reloadWidgets: @escaping () -> Void = WidgetRefresher.reloadAllTimelines,
        grantsProForTesting: Bool = BuildEnvironment.grantsProForTesting,
        loadTimeout: Duration = .seconds(15),
        entitlementRecheckDelay: Duration = .seconds(2)
    ) {
        self.loadTimeout = loadTimeout
        self.entitlementRecheckDelay = entitlementRecheckDelay
        self.gateway = gateway
        self.settingsRepository = settingsRepository
        self.writeCache = writeCache
        self.reloadWidgets = reloadWidgets
        self.grantsProForTesting = grantsProForTesting
        // Seed immediately so the UI is never briefly wrong before entitlements
        // load: grandfather OR the beta override (both offline-safe; no purchase
        // state yet, so hasProPurchase is false here).
        self.isPro = Entitlements.isPro(
            isGrandfathered: settingsRepository.fetch()?.isGrandfathered ?? false,
            hasProPurchase: false,
            grantsProForTesting: grantsProForTesting
        )
    }

    deinit { updatesTask?.cancel() }

    /// Begin the entitlement listener and load product + current entitlements.
    /// Call once from the app root.
    func start() {
        guard updatesTask == nil else { return }
        updatesTask = Task { [weak self] in
            guard let self else { return }
            for await _ in self.gateway.transactionUpdates() {
                await self.refreshEntitlements()
            }
        }
        Task { await self.loadProductAndRefresh() }
    }

    /// Load the Pro product display info and refresh entitlement state. The two
    /// run on separate tasks: only the price load has a timeout, so a slow App
    /// Store can never cut an entitlement scan short.
    func loadProductAndRefresh() async {
        let entitlements = Task { await self.refreshEntitlements() }
        await loadProduct()
        await entitlements.value
    }

    /// Gives up after `loadTimeout` so a hung StoreKit call lands on `.failed`
    /// ("Try Again") instead of an endless spinner.
    private func loadProduct() async {
        guard !isLoadingProduct else { return }
        isLoadingProduct = true
        loadGeneration += 1
        let generation = loadGeneration
        if productState.product == nil { productState = .loading }

        let work = Task { await self.fetchProductState() }
        let timeout = Task { [weak self, loadTimeout] in
            try? await Task.sleep(for: loadTimeout)
            guard !Task.isCancelled else { return }
            work.cancel()
            self?.loadTimedOut(generation)
        }
        let result = await work.value
        timeout.cancel()
        // A price that arrives after the timeout is still good. A late or repeat
        // failure never takes away a price already on screen.
        guard generation == loadGeneration || result.product != nil else { return }
        if generation == loadGeneration { isLoadingProduct = false }
        if result.product != nil || productState.product == nil { productState = result }
    }

    private func fetchProductState() async -> ProductState {
        do {
            let products = try await gateway.loadProducts(ids: [ProConfig.proProductID])
            if let product = products.first(where: { $0.id == ProConfig.proProductID }) {
                return .loaded(product)
            }
        } catch {}
        return .failed
    }

    private func loadTimedOut(_ generation: Int) {
        guard generation == loadGeneration else { return }
        loadGeneration += 1
        isLoadingProduct = false
        if productState.product == nil { productState = .failed }
    }

    /// The paywall's "Try Again": drop any stale message, then reload the product.
    func retryProductLoad() async {
        statusMessage = nil
        await loadProductAndRefresh()
    }

    /// Reset leftovers from an earlier presentation so the paywall opens clean,
    /// and make sure a price load is running. An Ask to Buy `pending` state and its
    /// message survive reopening: the purchase is still waiting on approval.
    func paywallAppeared() {
        if purchaseState != .pending {
            statusMessage = nil
            if purchaseState == .purchased { purchaseState = .idle }
        }
        if productState.product == nil && !isLoadingProduct {
            Task { await loadProductAndRefresh() }
        }
    }

    /// Let the user try again after an Ask to Buy request. A declined request
    /// sends no transaction, so `pending` would otherwise last until the app is
    /// quit. An approval still unlocks Pro through `transactionUpdates`. The note
    /// stays up until the paywall is next opened.
    func appWillEnterForeground() {
        guard purchaseState == .pending else { return }
        purchaseState = .idle
    }

    /// Recompute `isPro` from grandfather status + owned products and write the
    /// authoritative entitlement cache (this is the only place that may clear Pro).
    func refreshEntitlements() async {
        scansStarted += 1
        let scan = scansStarted
        let owned = await gateway.ownedProductIDs()
        guard scan > latestScanApplied else { return }
        let isGrandfathered = settingsRepository.fetch()?.isGrandfathered ?? false
        let pro = Entitlements.isPro(
            isGrandfathered: isGrandfathered,
            hasProPurchase: owned.contains(ProConfig.proProductID),
            grantsProForTesting: grantsProForTesting
        )
        // A cancelled scan can end early and look like "owns nothing". It may
        // grant Pro, never clear it.
        if Task.isCancelled && !pro { return }
        latestScanApplied = scan
        let changed = (pro != isPro)
        isPro = pro
        if pro && purchaseState == .pending {
            purchaseState = .purchased
            statusMessage = nil
        }
        writeCache(pro)
        // A StoreKit purchase/restore writes only the App Group cache - no Core
        // Data save fires, so the repository-layer WidgetRefresher never runs.
        // Reload here so Pro-only widgets flip locked↔unlocked. Only on a real
        // change, to avoid thrashing widget timelines on every cold-launch refresh.
        if changed { reloadWidgets() }
    }

    /// Purchase the Pro unlock.
    func purchase() async {
        guard !isProcessing, !isPurchasePending else { return }
        statusMessage = nil
        purchaseState = .purchasing

        do {
            let outcome = try await gateway.purchase(productID: ProConfig.proProductID)
            switch outcome {
            case .success:
                await refreshEntitlements()
                if !isPro {
                    // The purchase went through but the entitlement hasn't shown up
                    // yet: show "Unlocking Pro..." and look once more.
                    purchaseState = .unlocking
                    try? await Task.sleep(for: entitlementRecheckDelay)
                    await refreshEntitlements()
                }
                if isPro {
                    purchaseState = .purchased
                } else {
                    purchaseState = .idle
                    statusMessage = "Your purchase went through, but Pro hasn't unlocked yet. Tap Restore Purchases in a moment."
                }
                AnalyticsService.track("pro.purchased")
            case .pending:
                purchaseState = .pending
                statusMessage = "Waiting for approval. Pro unlocks once it's approved."
            case .cancelled:
                purchaseState = .idle
            }
        } catch {
            purchaseState = .idle
            statusMessage = "Purchase couldn't be completed. Please try again."
            AnalyticsService.track("pro.purchase_failed")
        }
    }

    /// Restore a previous purchase (explicit user action).
    func restore() async {
        guard !isProcessing else { return }
        let wasPending = isPurchasePending
        let pendingMessage = statusMessage
        statusMessage = nil
        purchaseState = .restoring

        do {
            try await gateway.sync()
            await refreshEntitlements()
            AnalyticsService.track("pro.restored", parameters: ["result": isPro ? "pro" : "none"])
            if isPro {
                purchaseState = .purchased
            } else if wasPending {
                purchaseState = .pending
                statusMessage = pendingMessage
            } else {
                purchaseState = .idle
                statusMessage = "No previous purchase found."
            }
        } catch {
            purchaseState = wasPending ? .pending : .idle
            statusMessage = wasPending
                ? pendingMessage
                : "Restore couldn't be completed. Please try again."
            AnalyticsService.track("pro.restore_failed")
        }
    }
}
