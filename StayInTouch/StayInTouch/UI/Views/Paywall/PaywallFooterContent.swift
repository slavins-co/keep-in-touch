//
//  PaywallFooterContent.swift
//  KeepInTouch
//
//  What the paywall's pinned purchase block shows (#466, P24): the one status
//  slot above the price, the primary button, and whether Restore is available.
//  A pure mapping of `PurchaseManager`'s states; the manager owns every state,
//  message and action (I54).
//

import Foundation

struct PaywallFooterContent: Equatable {
    enum Primary: Equatable {
        /// The ink buy button at the StoreKit price.
        case buy(title: String)
        /// Ask to Buy is waiting: the price stays in view but buying is blocked.
        case waiting(title: String)
        /// Something is in flight: a spinner beside these words.
        case busy(String)
        /// The price couldn't be loaded: "Try again".
        case retry
    }

    /// The license statement and terms link under the buy button, required
    /// before a purchase (Cal. B&P 17500.6). KIT has no terms of its own, so
    /// Apple's standard license governs.
    static let licenseStatement = "Buying Pro gives you a license to use it."
    static let licenseLinkTitle = "License terms"
    static let restoreTitle = "Restore purchases"
    static let licenseTermsURL = URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!

    /// Shown in the status slot when the price couldn't be loaded.
    static let loadFailedMessage = "Couldn't reach the App Store."

    /// The one status line above the price, announced to VoiceOver.
    let status: String?
    let primary: Primary
    let restoreEnabled: Bool

    /// The message sends the person to Restore, so the button must be beside
    /// it at every text size.
    var statusAsksForRestore: Bool { status?.contains(Self.restoreTitle) == true }

    init(
        productState: PurchaseManager.ProductState,
        purchaseState: PurchaseManager.PurchaseState,
        statusMessage: String?
    ) {
        // The manager's message (failure, pending, restored nothing) wins:
        // a pending Ask to Buy note must stay in view (I54).
        if let statusMessage {
            status = statusMessage
        } else if productState == .failed {
            status = Self.loadFailedMessage
        } else {
            status = nil
        }

        primary = Self.primary(productState: productState, purchaseState: purchaseState)
        restoreEnabled = !(purchaseState == .purchasing || purchaseState == .restoring || purchaseState == .unlocking)
    }

    private static func primary(
        productState: PurchaseManager.ProductState,
        purchaseState: PurchaseManager.PurchaseState
    ) -> Primary {
        switch purchaseState {
        case .purchasing: return .busy("Purchasing")
        case .unlocking: return .busy("Unlocking Pro")
        case .restoring: return .busy("Restoring purchases")
        case .idle, .pending, .purchased: break
        }

        switch productState {
        case .loading:
            return .busy("Loading price")
        case .failed:
            return .retry
        case .loaded(let product):
            let title = "Unlock Pro for \(product.displayPrice)"
            return purchaseState == .pending ? .waiting(title: title) : .buy(title: title)
        }
    }
}
