//
//  DeepLinkRouterTabTests.swift
//  KeepInTouchTests
//
//  The 27 SDK can crash a TabView whose selection is set to a tab that
//  does not exist, so DeepLinkRouter clamps selectedTab to the three tabs.
//

import XCTest
@testable import StayInTouch

@MainActor
final class DeepLinkRouterTabTests: XCTestCase {

    func test_selectedTab_acceptsValidTabs() {
        let router = DeepLinkRouter()
        for tab in DeepLinkRouter.validTabs {
            router.selectedTab = tab
            XCTAssertEqual(router.selectedTab, tab)
        }
    }

    func test_selectedTab_clampsAboveRange() {
        let router = DeepLinkRouter()
        router.selectedTab = 7
        XCTAssertEqual(router.selectedTab, 2)
    }

    func test_selectedTab_clampsBelowRange() {
        let router = DeepLinkRouter()
        router.selectedTab = 1
        router.selectedTab = -3
        XCTAssertEqual(router.selectedTab, 0)
    }
}
