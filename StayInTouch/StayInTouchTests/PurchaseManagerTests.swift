//
//  PurchaseManagerTests.swift
//  KeepInTouchTests
//
//  Drives PurchaseManager through a fake StoreKitGateway (#351, PR2): isPro
//  computation (grandfather || owned), authoritative cache writes (incl. clear),
//  purchase outcomes, and restore.
//

import XCTest
@testable import StayInTouch

@MainActor
final class PurchaseManagerTests: XCTestCase {

    // MARK: - Fakes / helpers

    private final class FakeGateway: StoreKitGateway, @unchecked Sendable {
        var owned: Set<String> = []
        var products: [ProProduct] = [
            ProProduct(id: ProConfig.proProductID, displayName: "Pro", displayPrice: "$7.99")
        ]
        var nextOutcome: PurchaseOutcome = .success
        var grantOnSuccess = true
        var purchaseError: Error?
        var loadError: Error?
        /// Makes `loadProducts` hang (until cancelled) to exercise the load timeout.
        var hangLoad = false
        var loadCalls = 0
        var lagEntitlementReads = 0
        /// Per-scan (delay, owned) answers, consumed in call order.
        var scanScript: [(Duration, Set<String>)] = []
        /// Slows every entitlement scan. Like the real `currentEntitlements`, a
        /// scan cancelled part way through reports less than the user owns.
        var scanDelay: Duration?
        /// Runs inside `purchase` before it returns, so a test can observe the
        /// manager's in-flight state (#410).
        var duringPurchase: (@MainActor @Sendable () -> Void)?
        private(set) var syncCalled = false

        func loadProducts(ids: [String]) async throws -> [ProProduct] {
            loadCalls += 1
            if hangLoad { try await Task.sleep(for: .seconds(30)) }
            if let loadError { throw loadError }
            return products
        }
        func ownedProductIDs() async -> Set<String> {
            if !scanScript.isEmpty {
                let (delay, result) = scanScript.removeFirst()
                try? await Task.sleep(for: delay)
                return result
            }
            if let scanDelay {
                do { try await Task.sleep(for: scanDelay) } catch { return [] }
            }
            if lagEntitlementReads > 0 { lagEntitlementReads -= 1; return [] }
            return owned
        }
        func purchase(productID: String) async throws -> PurchaseOutcome {
            if let duringPurchase { await duringPurchase() }
            if let purchaseError { throw purchaseError }
            if nextOutcome == .success && grantOnSuccess { owned.insert(productID) }
            return nextOutcome
        }
        var syncError: Error?
        func sync() async throws {
            syncCalled = true
            if let syncError { throw syncError }
        }
        func transactionUpdates() -> AsyncStream<Void> { AsyncStream { $0.finish() } }
    }

    private final class StubSettingsRepository: AppSettingsRepository, @unchecked Sendable {
        var grandfathered: Bool
        init(grandfathered: Bool) { self.grandfathered = grandfathered }
        func fetch() -> AppSettings? { Self.make(grandfathered: grandfathered) }
        func save(_ settings: AppSettings) throws {}

        static func make(grandfathered: Bool) -> AppSettings {
            AppSettings(
                id: AppSettings.singletonId,
                theme: .system,
                notificationsEnabled: false,
                breachTimeOfDay: LocalTime(hour: 18, minute: 0),
                digestEnabled: false,
                digestDay: .friday,
                digestTime: LocalTime(hour: 18, minute: 0),
                notificationGrouping: .perType,
                badgeCountShowDueSoon: false,
                dueSoonWindowDays: 3,
                demoModeEnabled: false,
                analyticsEnabled: true,
                hideContactNamesInNotifications: false,
                birthdayNotificationsEnabled: false,
                birthdayNotificationTime: LocalTime(hour: 9, minute: 0),
                birthdayIgnoreSnoozePause: true,
                lastContactsSyncAt: nil,
                onboardingCompleted: true,
                appVersion: "1.0",
                isGrandfathered: grandfathered,
                proStatusEvaluated: true
            )
        }
    }

    private final class CacheRecorder {
        var values: [Bool] = []
        var last: Bool? { values.last }
    }

    @MainActor
    private final class StateRecorder {
        var purchaseState: PurchaseManager.PurchaseState?
        var isProcessing: Bool?
    }

    private final class ReloadRecorder {
        var count = 0
    }

    private func makeManager(
        gateway: FakeGateway,
        grandfathered: Bool,
        recorder: CacheRecorder,
        reloadRecorder: ReloadRecorder? = nil,
        grantsProForTesting: Bool = false,
        loadTimeout: Duration = .seconds(15)
    ) -> PurchaseManager {
        PurchaseManager(
            gateway: gateway,
            settingsRepository: StubSettingsRepository(grandfathered: grandfathered),
            writeCache: { recorder.values.append($0) },
            // Always stub the widget reload so tests never touch WidgetCenter;
            // pass a recorder to assert on it.
            reloadWidgets: { reloadRecorder?.count += 1 },
            // Explicit default keeps every existing test hermetic (independent of the
            // real bundle / #362 override); the override tests pass true.
            grantsProForTesting: grantsProForTesting,
            loadTimeout: loadTimeout,
            entitlementRecheckDelay: .milliseconds(1)
        )
    }

    // MARK: - init seeding

    func testInit_grandfathered_seedsProTrue() {
        let manager = makeManager(gateway: FakeGateway(), grandfathered: true, recorder: CacheRecorder())
        XCTAssertTrue(manager.isPro)
    }

    func testInit_notGrandfathered_seedsProFalse() {
        let manager = makeManager(gateway: FakeGateway(), grandfathered: false, recorder: CacheRecorder())
        XCTAssertFalse(manager.isPro)
    }

    // MARK: - refreshEntitlements

    func testRefresh_ownsProduct_isProAndCachesTrue() async {
        let gateway = FakeGateway()
        gateway.owned = [ProConfig.proProductID]
        let recorder = CacheRecorder()
        let manager = makeManager(gateway: gateway, grandfathered: false, recorder: recorder)

        await manager.refreshEntitlements()

        XCTAssertTrue(manager.isPro)
        XCTAssertEqual(recorder.last, true)
    }

    func testRefresh_freeAndNotOwned_clearsProAndCachesFalse() async {
        let recorder = CacheRecorder()
        let manager = makeManager(gateway: FakeGateway(), grandfathered: false, recorder: recorder)

        await manager.refreshEntitlements()

        XCTAssertFalse(manager.isPro)
        // Authoritative writer: PurchaseManager may CLEAR the cache (unlike the bootstrap).
        XCTAssertEqual(recorder.last, false)
    }

    func testRefresh_grandfatheredWithoutPurchase_isProAndCachesTrue() async {
        let recorder = CacheRecorder()
        let manager = makeManager(gateway: FakeGateway(), grandfathered: true, recorder: recorder)

        await manager.refreshEntitlements()

        XCTAssertTrue(manager.isPro)
        XCTAssertEqual(recorder.last, true)
    }

    // MARK: - widget reload on entitlement change (#351 PR6)

    func testRefresh_entitlementBecomesPro_reloadsWidgets() async {
        let gateway = FakeGateway()
        gateway.owned = [ProConfig.proProductID]
        let reload = ReloadRecorder()
        // Seeded isPro = false (not grandfathered); refresh flips it to true.
        let manager = makeManager(gateway: gateway, grandfathered: false, recorder: CacheRecorder(), reloadRecorder: reload)

        await manager.refreshEntitlements()

        XCTAssertTrue(manager.isPro)
        XCTAssertEqual(reload.count, 1, "Flipping to Pro must reload widget timelines once")
    }

    func testRefresh_entitlementUnchangedFree_doesNotReloadWidgets() async {
        let reload = ReloadRecorder()
        // Not grandfathered, owns nothing → stays false. No change, no reload.
        let manager = makeManager(gateway: FakeGateway(), grandfathered: false, recorder: CacheRecorder(), reloadRecorder: reload)

        await manager.refreshEntitlements()

        XCTAssertFalse(manager.isPro)
        XCTAssertEqual(reload.count, 0)
    }

    func testRefresh_grandfatheredAlreadyPro_doesNotReloadWidgets() async {
        let reload = ReloadRecorder()
        // Seeded isPro = true; refresh recomputes true → no change, no thrash.
        let manager = makeManager(gateway: FakeGateway(), grandfathered: true, recorder: CacheRecorder(), reloadRecorder: reload)

        await manager.refreshEntitlements()

        XCTAssertTrue(manager.isPro)
        XCTAssertEqual(reload.count, 0, "An already-Pro user must not reload widgets on every launch refresh")
    }

    // MARK: - testing override (#362)

    func testInit_grantsProForTesting_seedsProTrue() {
        // Not grandfathered, no purchase - the beta override seeds Pro at init so the
        // first-frame UI is correct before entitlements load.
        let manager = makeManager(
            gateway: FakeGateway(),
            grandfathered: false,
            recorder: CacheRecorder(),
            grantsProForTesting: true
        )
        XCTAssertTrue(manager.isPro)
    }

    func testRefresh_grantsProForTesting_isProAndCachesTrue() async {
        // Not grandfathered, owns nothing - refresh still computes Pro and writes the
        // authoritative cache true because of the override.
        let recorder = CacheRecorder()
        let manager = makeManager(
            gateway: FakeGateway(),
            grandfathered: false,
            recorder: recorder,
            grantsProForTesting: true
        )

        await manager.refreshEntitlements()

        XCTAssertTrue(manager.isPro)
        XCTAssertEqual(recorder.last, true)
    }

    // MARK: - purchase

    func testPurchase_success_grantsPro() async {
        let gateway = FakeGateway()
        gateway.nextOutcome = .success
        let manager = makeManager(gateway: gateway, grandfathered: false, recorder: CacheRecorder())

        await manager.purchase()

        XCTAssertTrue(manager.isPro)
        XCTAssertFalse(manager.isProcessing)
    }

    func testPurchase_cancelled_staysFree() async {
        let gateway = FakeGateway()
        gateway.nextOutcome = .cancelled
        let manager = makeManager(gateway: gateway, grandfathered: false, recorder: CacheRecorder())

        await manager.purchase()

        XCTAssertFalse(manager.isPro)
        XCTAssertNil(manager.statusMessage)
    }

    func testPurchase_pending_setsStatusMessage() async {
        let gateway = FakeGateway()
        gateway.nextOutcome = .pending
        let manager = makeManager(gateway: gateway, grandfathered: false, recorder: CacheRecorder())

        await manager.purchase()

        XCTAssertFalse(manager.isPro)
        XCTAssertNotNil(manager.statusMessage)
    }

    func testPurchase_error_setsStatusMessageAndStaysFree() async {
        let gateway = FakeGateway()
        gateway.purchaseError = PurchaseError.verificationFailed
        let manager = makeManager(gateway: gateway, grandfathered: false, recorder: CacheRecorder())

        await manager.purchase()

        XCTAssertFalse(manager.isPro)
        XCTAssertNotNil(manager.statusMessage)
    }

    // MARK: - restore

    func testRestore_withPriorPurchase_grantsPro() async {
        let gateway = FakeGateway()
        gateway.owned = [ProConfig.proProductID]
        let manager = makeManager(gateway: gateway, grandfathered: false, recorder: CacheRecorder())

        await manager.restore()

        XCTAssertTrue(gateway.syncCalled)
        XCTAssertTrue(manager.isPro)
    }

    func testRestore_withNothing_setsStatusMessage() async {
        let gateway = FakeGateway()
        let manager = makeManager(gateway: gateway, grandfathered: false, recorder: CacheRecorder())

        await manager.restore()

        XCTAssertTrue(gateway.syncCalled)
        XCTAssertFalse(manager.isPro)
        XCTAssertEqual(manager.statusMessage, "No previous purchase found.")
    }

    // MARK: - product loading

    func testLoadProduct_populatesProProduct() async {
        let gateway = FakeGateway()
        let manager = makeManager(gateway: gateway, grandfathered: false, recorder: CacheRecorder())

        await manager.loadProductAndRefresh()

        XCTAssertEqual(manager.proProduct?.id, ProConfig.proProductID)
        XCTAssertEqual(manager.proProduct?.displayPrice, "$7.99")
    }

    func testLoadProduct_failureLeavesProductNil() async {
        let gateway = FakeGateway()
        gateway.loadError = PurchaseError.productNotFound
        let manager = makeManager(gateway: gateway, grandfathered: false, recorder: CacheRecorder())

        await manager.loadProductAndRefresh()

        XCTAssertNil(manager.proProduct)
    }

    // MARK: - paywall state surface (#410)

    func testProductState_beforeLoad_isLoading() {
        let manager = makeManager(gateway: FakeGateway(), grandfathered: false, recorder: CacheRecorder())
        XCTAssertEqual(manager.productState, .loading)
    }

    func testProductState_afterLoad_isLoadedWithProduct() async {
        let manager = makeManager(gateway: FakeGateway(), grandfathered: false, recorder: CacheRecorder())

        await manager.loadProductAndRefresh()

        XCTAssertEqual(
            manager.productState,
            .loaded(ProProduct(id: ProConfig.proProductID, displayName: "Pro", displayPrice: "$7.99"))
        )
    }

    func testProductState_loadFailure_isFailed() async {
        let gateway = FakeGateway()
        gateway.loadError = PurchaseError.productNotFound
        let manager = makeManager(gateway: gateway, grandfathered: false, recorder: CacheRecorder())

        await manager.loadProductAndRefresh()

        XCTAssertEqual(manager.productState, .failed)
    }

    func testProductState_emptyProductList_isFailed() async {
        let gateway = FakeGateway()
        gateway.products = []
        let manager = makeManager(gateway: gateway, grandfathered: false, recorder: CacheRecorder())

        await manager.loadProductAndRefresh()

        XCTAssertEqual(manager.productState, .failed)
    }

    func testRetryProductLoad_afterFailure_loadsAndClearsStaleMessage() async {
        let gateway = FakeGateway()
        gateway.loadError = PurchaseError.productNotFound
        let manager = makeManager(gateway: gateway, grandfathered: false, recorder: CacheRecorder())
        await manager.loadProductAndRefresh()
        await manager.restore() // leaves "No previous purchase found."
        XCTAssertNotNil(manager.statusMessage)

        gateway.loadError = nil
        await manager.retryProductLoad()

        XCTAssertNil(manager.statusMessage)
        XCTAssertEqual(manager.productState.product?.displayPrice, "$7.99")
    }

    func testRetryProductLoad_stillFailing_staysFailed() async {
        let gateway = FakeGateway()
        gateway.loadError = PurchaseError.productNotFound
        let manager = makeManager(gateway: gateway, grandfathered: false, recorder: CacheRecorder())

        await manager.retryProductLoad()

        XCTAssertEqual(manager.productState, .failed)
    }

    func testPaywallAppeared_clearsStaleStatusMessage() async {
        let manager = makeManager(gateway: FakeGateway(), grandfathered: false, recorder: CacheRecorder())
        await manager.restore()
        XCTAssertNotNil(manager.statusMessage)

        manager.paywallAppeared()

        XCTAssertNil(manager.statusMessage)
    }

    func testPaywallAppeared_keepsPendingStateAndMessage() async {
        let gateway = FakeGateway()
        gateway.nextOutcome = .pending
        let manager = makeManager(gateway: gateway, grandfathered: false, recorder: CacheRecorder())
        await manager.purchase()
        XCTAssertEqual(manager.purchaseState, .pending)

        manager.paywallAppeared()

        XCTAssertEqual(manager.purchaseState, .pending)
        XCTAssertNotNil(manager.statusMessage)
        XCTAssertTrue(manager.isPurchasePending)
    }

    func testPurchase_whilePending_isIgnored() async {
        let gateway = FakeGateway()
        gateway.nextOutcome = .pending
        let manager = makeManager(gateway: gateway, grandfathered: false, recorder: CacheRecorder())
        await manager.purchase()
        gateway.nextOutcome = .success

        await manager.purchase()

        XCTAssertEqual(manager.purchaseState, .pending)
        XCTAssertFalse(manager.isPro)
    }

    func testLoad_timesOut_movesToFailed() async {
        let gateway = FakeGateway()
        gateway.hangLoad = true
        let manager = makeManager(
            gateway: gateway, grandfathered: false, recorder: CacheRecorder(),
            loadTimeout: .milliseconds(50)
        )

        await manager.loadProductAndRefresh()

        XCTAssertEqual(manager.productState, .failed)
        gateway.hangLoad = false
        await manager.retryProductLoad()
        XCTAssertEqual(manager.productState.product?.displayPrice, "$7.99")
    }

    func testPaywallAppeared_whileLoadingAndNoLoadRunning_startsLoad() async {
        let gateway = FakeGateway()
        let manager = makeManager(gateway: gateway, grandfathered: false, recorder: CacheRecorder())
        XCTAssertEqual(manager.productState, .loading)

        manager.paywallAppeared()
        for _ in 0..<200 where manager.productState == .loading {
            try? await Task.sleep(for: .milliseconds(10))
        }

        XCTAssertEqual(manager.productState.product?.displayPrice, "$7.99")
        XCTAssertEqual(gateway.loadCalls, 1)
    }

    func testProductState_wrongProductOnly_isFailedNotFallback() async {
        let gateway = FakeGateway()
        gateway.products = [ProProduct(id: "some.other.product", displayName: "Other", displayPrice: "$1.99")]
        let manager = makeManager(gateway: gateway, grandfathered: false, recorder: CacheRecorder())

        await manager.loadProductAndRefresh()

        XCTAssertEqual(manager.productState, .failed)
    }

    func testPurchase_success_laggingEntitlement_recheckUnlocks() async {
        let gateway = FakeGateway()
        gateway.lagEntitlementReads = 1
        let manager = makeManager(gateway: gateway, grandfathered: false, recorder: CacheRecorder())

        await manager.purchase()

        XCTAssertTrue(manager.isPro)
        XCTAssertEqual(manager.purchaseState, .purchased)
    }

    func testPurchase_success_entitlementNeverArrives_suggestsRestore() async {
        let gateway = FakeGateway()
        gateway.grantOnSuccess = false
        let manager = makeManager(gateway: gateway, grandfathered: false, recorder: CacheRecorder())

        await manager.purchase()

        XCTAssertFalse(manager.isPro)
        XCTAssertEqual(manager.purchaseState, .idle)
        XCTAssertTrue(manager.statusMessage?.contains("Restore") == true)
    }

    func testPurchase_inFlight_isPurchasing() async {
        let gateway = FakeGateway()
        let manager = makeManager(gateway: gateway, grandfathered: false, recorder: CacheRecorder())
        let seen = StateRecorder()
        gateway.duringPurchase = { @MainActor in
            seen.purchaseState = manager.purchaseState
            seen.isProcessing = manager.isProcessing
        }

        await manager.purchase()

        XCTAssertEqual(seen.purchaseState, .purchasing)
        XCTAssertEqual(seen.isProcessing, true)
    }

    func testPurchase_success_isPurchased() async {
        let manager = makeManager(gateway: FakeGateway(), grandfathered: false, recorder: CacheRecorder())

        await manager.purchase()

        XCTAssertEqual(manager.purchaseState, .purchased)
    }

    func testPurchase_pending_isPendingAndNotProcessing() async {
        let gateway = FakeGateway()
        gateway.nextOutcome = .pending
        let manager = makeManager(gateway: gateway, grandfathered: false, recorder: CacheRecorder())

        await manager.purchase()

        XCTAssertEqual(manager.purchaseState, .pending)
        XCTAssertFalse(manager.isProcessing)
        XCTAssertEqual(manager.statusMessage, "Waiting for approval. Pro unlocks once it's approved.")
    }

    func testPurchase_cancelled_returnsToIdle() async {
        let gateway = FakeGateway()
        gateway.nextOutcome = .cancelled
        let manager = makeManager(gateway: gateway, grandfathered: false, recorder: CacheRecorder())

        await manager.purchase()

        XCTAssertEqual(manager.purchaseState, .idle)
    }

    func testPurchase_error_returnsToIdle() async {
        let gateway = FakeGateway()
        gateway.purchaseError = PurchaseError.verificationFailed
        let manager = makeManager(gateway: gateway, grandfathered: false, recorder: CacheRecorder())

        await manager.purchase()

        XCTAssertEqual(manager.purchaseState, .idle)
    }

    func testRestore_withNothing_returnsToIdle() async {
        let manager = makeManager(gateway: FakeGateway(), grandfathered: false, recorder: CacheRecorder())

        await manager.restore()

        XCTAssertEqual(manager.purchaseState, .idle)
        XCTAssertFalse(manager.isProcessing)
    }

    func testRestore_withPriorPurchase_isPurchased() async {
        let gateway = FakeGateway()
        gateway.owned = [ProConfig.proProductID]
        let manager = makeManager(gateway: gateway, grandfathered: false, recorder: CacheRecorder())

        await manager.restore()

        XCTAssertEqual(manager.purchaseState, .purchased)
    }

    // MARK: - never lose Pro

    func testLoadTimeout_slowEntitlementScan_neverClearsPro() async {
        let gateway = FakeGateway()
        gateway.owned = [ProConfig.proProductID]
        gateway.scanDelay = .milliseconds(200)
        gateway.hangLoad = true
        let recorder = CacheRecorder()
        let manager = makeManager(
            gateway: gateway, grandfathered: false, recorder: recorder,
            loadTimeout: .milliseconds(50)
        )

        await manager.loadProductAndRefresh()

        XCTAssertEqual(manager.productState, .failed)
        XCTAssertTrue(manager.isPro)
        XCTAssertEqual(recorder.values, [true])
    }

    func testRefresh_cancelledScan_doesNotWriteFree() async {
        let gateway = FakeGateway()
        gateway.owned = [ProConfig.proProductID]
        gateway.scanDelay = .seconds(5)
        let recorder = CacheRecorder()
        let manager = makeManager(gateway: gateway, grandfathered: false, recorder: recorder)

        let task = Task { await manager.refreshEntitlements() }
        task.cancel()
        await task.value

        XCTAssertTrue(recorder.values.isEmpty)
    }

    func testRefresh_olderScanFinishingLast_doesNotOverwriteNewerResult() async {
        let gateway = FakeGateway()
        gateway.scanScript = [
            (.milliseconds(200), []),
            (.milliseconds(1), [ProConfig.proProductID]),
        ]
        let recorder = CacheRecorder()
        let manager = makeManager(gateway: gateway, grandfathered: false, recorder: recorder)

        let older = Task { await manager.refreshEntitlements() }
        while gateway.scanScript.count == 2 { await Task.yield() }
        await manager.refreshEntitlements()
        await older.value

        XCTAssertTrue(manager.isPro)
        XCTAssertEqual(recorder.values, [true])
    }

    // MARK: - Ask to Buy

    func testForeground_afterPending_letsUserBuyAgain() async {
        // A declined Ask to Buy sends no transaction, so pending must not stick.
        let gateway = FakeGateway()
        gateway.nextOutcome = .pending
        let manager = makeManager(gateway: gateway, grandfathered: false, recorder: CacheRecorder())
        await manager.purchase()

        manager.appWillEnterForeground()

        XCTAssertEqual(manager.purchaseState, .idle)
        XCTAssertNotNil(manager.statusMessage, "The request may still be approved; keep the note")
        manager.paywallAppeared()
        XCTAssertNil(manager.statusMessage)
        gateway.nextOutcome = .success
        await manager.purchase()
        XCTAssertTrue(manager.isPro)
    }

    func testForeground_notPending_keepsStatusMessage() async {
        let manager = makeManager(gateway: FakeGateway(), grandfathered: false, recorder: CacheRecorder())
        await manager.restore()

        manager.appWillEnterForeground()

        XCTAssertEqual(manager.statusMessage, "No previous purchase found.")
    }

    func testRefresh_approvalArrivesWhilePending_clearsPending() async {
        let gateway = FakeGateway()
        gateway.nextOutcome = .pending
        let manager = makeManager(gateway: gateway, grandfathered: false, recorder: CacheRecorder())
        await manager.purchase()
        gateway.owned = [ProConfig.proProductID]

        await manager.refreshEntitlements()

        XCTAssertEqual(manager.purchaseState, .purchased)
        XCTAssertNil(manager.statusMessage)
    }

    func testRestoreFails_whilePending_keepsThePendingNote() async {
        let gateway = FakeGateway()
        gateway.nextOutcome = .pending
        let manager = makeManager(gateway: gateway, grandfathered: false, recorder: CacheRecorder())
        await manager.purchase()
        let note = manager.statusMessage
        gateway.syncError = PurchaseError.verificationFailed

        await manager.restore()

        XCTAssertEqual(manager.purchaseState, .pending)
        XCTAssertEqual(manager.statusMessage, note)
    }

    func testFailedReload_keepsThePriceAlreadyShown() async {
        let gateway = FakeGateway()
        let manager = makeManager(gateway: gateway, grandfathered: false, recorder: CacheRecorder())
        await manager.loadProductAndRefresh()
        gateway.loadError = PurchaseError.productNotFound

        await manager.loadProductAndRefresh()

        XCTAssertEqual(manager.productState.product?.displayPrice, "$7.99")
    }

    func testPaywallAppeared_afterFailedLoad_triesAgain() async {
        let gateway = FakeGateway()
        gateway.loadError = PurchaseError.productNotFound
        let manager = makeManager(gateway: gateway, grandfathered: false, recorder: CacheRecorder())
        await manager.loadProductAndRefresh()
        gateway.loadError = nil

        manager.paywallAppeared()
        for _ in 0..<200 where manager.productState.product == nil {
            try? await Task.sleep(for: .milliseconds(10))
        }

        XCTAssertEqual(manager.productState.product?.displayPrice, "$7.99")
    }
}
