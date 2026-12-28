//
//  PaywallFooterContentTests.swift
//  KeepInTouchTests
//
//  The paywall's pinned purchase block (#466, P24): which words sit in the one
//  status slot above the price, and what the primary button shows, for every
//  product and purchase state. PurchaseManager owns the states and messages;
//  this only maps them.
//

import XCTest
@testable import StayInTouch

final class PaywallFooterContentTests: XCTestCase {

    private let product = ProProduct(id: ProConfig.proProductID, displayName: "Pro", displayPrice: "$9.99")

    private func content(
        product productState: PurchaseManager.ProductState? = nil,
        purchase: PurchaseManager.PurchaseState = .idle,
        message: String? = nil
    ) -> PaywallFooterContent {
        PaywallFooterContent(
            productState: productState ?? .loaded(product),
            purchaseState: purchase,
            statusMessage: message
        )
    }

    // MARK: - Primary button

    func testLoadedIdleOffersThePriceFromStoreKit() {
        let c = content()
        XCTAssertEqual(c.primary, .buy(title: "Unlock Pro for $9.99"))
        XCTAssertNil(c.status)
        XCTAssertTrue(c.restoreEnabled)
    }

    func testLoadingShowsProgressWords() {
        XCTAssertEqual(content(product: .loading).primary, .busy("Loading price"))
    }

    func testFailedLoadOffersRetryAndSaysWhy() {
        let c = content(product: .failed)
        XCTAssertEqual(c.primary, .retry)
        XCTAssertEqual(c.status, "Couldn't reach the App Store.")
        XCTAssertTrue(c.restoreEnabled)
    }

    func testPurchasingShowsProgressWords() {
        let c = content(purchase: .purchasing)
        XCTAssertEqual(c.primary, .busy("Purchasing"))
        XCTAssertFalse(c.restoreEnabled)
    }

    func testUnlockingShowsProgressWords() {
        let c = content(purchase: .unlocking)
        XCTAssertEqual(c.primary, .busy("Unlocking Pro"))
        XCTAssertFalse(c.restoreEnabled)
    }

    func testRestoringShowsProgressWordsOnThePrimary() {
        let c = content(purchase: .restoring)
        XCTAssertEqual(c.primary, .busy("Restoring purchases"))
        XCTAssertFalse(c.restoreEnabled)
    }

    func testRestoringWinsOverAFailedLoad() {
        XCTAssertEqual(content(product: .failed, purchase: .restoring).primary, .busy("Restoring purchases"))
    }

    func testPendingKeepsThePriceButBlocksBuyingAndAllowsRestore() {
        let message = "Waiting for approval. Pro unlocks once it's approved."
        let c = content(purchase: .pending, message: message)
        XCTAssertEqual(c.primary, .waiting(title: "Unlock Pro for $9.99"))
        XCTAssertEqual(c.status, message)
        XCTAssertTrue(c.restoreEnabled)
    }

    func testPurchasedFallsBackToTheBuyButton() {
        XCTAssertEqual(content(purchase: .purchased).primary, .buy(title: "Unlock Pro for $9.99"))
    }

    // MARK: - Status slot

    func testStatusSlotCarriesTheManagersMessageUnchanged() {
        for message in [
            "Purchase couldn't be completed. Please try again.",
            "No previous purchase found.",
            "Restore couldn't be completed. Please try again.",
            "Your purchase went through, but Pro hasn't unlocked yet. Tap Restore purchases in a moment.",
        ] {
            XCTAssertEqual(content(message: message).status, message)
        }
    }

    func testManagersMessageWinsOverTheLoadFailure() {
        // A pending Ask to Buy note must stay in view (I54) even if the price
        // couldn't be fetched on reopen.
        let message = "Waiting for approval. Pro unlocks once it's approved."
        XCTAssertEqual(content(product: .failed, purchase: .pending, message: message).status, message)
    }

    func testNoStatusWhileLoading() {
        XCTAssertNil(content(product: .loading).status)
    }

    func testOnlyTheMessageThatNamesRestoreAsksForIt() {
        XCTAssertTrue(content(message: "Your purchase went through, but Pro hasn't unlocked yet. Tap Restore purchases in a moment.").statusAsksForRestore)
        XCTAssertFalse(content(message: "No previous purchase found.").statusAsksForRestore)
        XCTAssertFalse(content().statusAsksForRestore)
    }

    // MARK: - License statement (Cal. B&P 17500.6)

    func testLicenseStatementSaysBuyingIsALicense() {
        XCTAssertEqual(PaywallFooterContent.licenseStatement, "Buying Pro gives you a license to use it.")
        XCTAssertEqual(PaywallFooterContent.licenseLinkTitle, "License terms")
    }

    func testLicenseTermsLinkOpensApplesStandardLicense() {
        XCTAssertEqual(
            PaywallFooterContent.licenseTermsURL.absoluteString,
            "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/"
        )
    }
}
