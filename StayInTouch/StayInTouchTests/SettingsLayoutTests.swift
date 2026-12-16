//
//  SettingsLayoutTests.swift
//  StayInTouchTests
//
//  Section order, Help rows (debug gating), Pro row text and row symbols for
//  the Settings screen (#408).
//

import XCTest
import UIKit
@testable import StayInTouch

final class SettingsLayoutTests: XCTestCase {
    func test_sectionOrder_putsProNearTheBottomAndAboutLast() {
        XCTAssertEqual(SettingsSection.allCases, [.people, .general, .help, .pro, .about])
    }

    func test_helpRows_withoutDebugRows_omitTestNotification() {
        XCTAssertEqual(
            SettingsHelpRow.rows(includeDebugRows: false),
            [.showMeAround, .resetTips, .sampleData]
        )
    }

    func test_helpRows_withDebugRows_appendTestNotification() {
        XCTAssertEqual(
            SettingsHelpRow.rows(includeDebugRows: true),
            [.showMeAround, .resetTips, .sampleData, .sendTestNotification]
        )
    }

    func test_helpRows_current_includesTestNotificationOnlyInDebug() {
        #if DEBUG
        XCTAssertTrue(SettingsHelpRow.current.contains(.sendTestNotification))
        #else
        XCTAssertFalse(SettingsHelpRow.current.contains(.sendTestNotification))
        #endif
    }

    func test_helpRows_sampleDataKeepsDemoModeWording() {
        XCTAssertEqual(SettingsHelpRow.sampleData.title, "Try with sample data")
    }

    func test_proRowTrailing_freeUserSeesPrice() {
        XCTAssertEqual(SettingsProRow.trailingText(isPro: false, displayPrice: "$4.99"), "$4.99")
    }

    func test_proRowTrailing_freeUserWithoutLoadedProductSeesNothing() {
        XCTAssertNil(SettingsProRow.trailingText(isPro: false, displayPrice: nil))
    }

    func test_proRowTrailing_proUserSeesActive() {
        XCTAssertEqual(SettingsProRow.trailingText(isPro: true, displayPrice: "$4.99"), "Active")
    }

    func test_lockedRowBadge_readsPro() {
        XCTAssertEqual(SettingsProRow.lockedBadge, "Pro")
    }

    func test_rowSymbols_areRealSystemSymbols() {
        for name in SettingsSymbol.all {
            XCTAssertNotNil(UIImage(systemName: name), "\(name) is not an SF Symbol")
        }
    }

    func test_groupsRow_usesPeopleGlyph() {
        XCTAssertEqual(SettingsSymbol.groups, "person.2")
    }

    func test_iconColumn_isFixedWidth() {
        XCTAssertEqual(SettingsRowLabel.iconColumnWidth, 28)
    }

    func test_rowSymbols_areOutline() {
        for name in SettingsSymbol.all {
            XCTAssertFalse(name.hasSuffix(".fill"), "\(name) should be an outline symbol")
        }
    }
}
