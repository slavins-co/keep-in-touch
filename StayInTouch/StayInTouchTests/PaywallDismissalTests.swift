//
//  PaywallDismissalTests.swift
//  KeepInTouchTests
//
//  #604: every way out of the paywall counts as closing it, a swipe included.
//

import SwiftUI
import UIKit
import XCTest
@testable import StayInTouch

@MainActor
final class PaywallDismissalTests: XCTestCase {
    private struct EmptyGateway: StoreKitGateway {
        let owned: Set<String>
        func loadProducts(ids: [String]) async throws -> [ProProduct] { [] }
        func ownedProductIDs() async -> Set<String> { owned }
        func purchase(productID: String) async throws -> PurchaseOutcome { .cancelled }
        func sync() async throws {}
        func transactionUpdates() -> AsyncStream<Void> { AsyncStream { $0.finish() } }
    }

    override func tearDown() async throws {
        AnalyticsService.resetForTesting()
        try await super.tearDown()
    }

    /// Dismissed from outside, as a swipe does: the close button is never used.
    func testClosingWithoutTheButton_countsOnce() async throws {
        let signals = try await signalsAfterShowingAndDismissing(owned: [])
        XCTAssertEqual(signals, ["pro.paywall_shown", "pro.paywall_dismissed"])
    }

    func testClosingBecauseProUnlocked_isNotADismissal() async throws {
        let signals = try await signalsAfterShowingAndDismissing(owned: [ProConfig.proProductID])
        XCTAssertEqual(signals, ["pro.paywall_shown"])
    }

    private func signalsAfterShowingAndDismissing(owned: Set<String>) async throws -> [String] {
        let spy = SpyAnalyticsClient()
        AnalyticsService.configureForTesting(client: spy, storedEnabled: { true }, allowed: true)
        AnalyticsService.initialize()
        let stack = CoreDataStack.make(inMemory: true, shouldSeedDefaults: true)
        let manager = PurchaseManager(
            gateway: EmptyGateway(owned: owned),
            settingsRepository: CoreDataAppSettingsRepository(context: stack.viewContext),
            writeCache: { _ in },
            reloadWidgets: {},
            grantsProForTesting: false
        )
        await manager.refreshEntitlements()

        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        let root = UIViewController()
        window.rootViewController = root
        window.makeKeyAndVisible()
        defer { window.isHidden = true }

        let paywall = UIHostingController(rootView: PaywallView(source: "test").environmentObject(manager))
        await withCheckedContinuation { done in root.present(paywall, animated: false) { done.resume() } }
        try await Task.sleep(for: .milliseconds(300))
        if root.presentedViewController != nil {
            await withCheckedContinuation { done in root.dismiss(animated: false) { done.resume() } }
        }
        try await Task.sleep(for: .milliseconds(300))
        return spy.signals.filter { $0.hasPrefix("pro.paywall") }
    }
}
