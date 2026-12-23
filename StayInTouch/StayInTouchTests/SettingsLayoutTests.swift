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
        XCTAssertEqual(SettingsSection.allCases, [.people, .reset, .general, .help, .pro, .about])
    }

    /// #536: the dialog says what goes, that it is final, and what stays.
    func test_eraseConfirmation_saysWhatGoesAndWhatStays() {
        for isPro in [true, false] {
            let message = SettingsEraseRow.confirmMessage(isPro: isPro)
            // First, so it shows above the keyboard at the largest text size.
            XCTAssertTrue(message.hasPrefix("Type \"goodbye\""))
            for words in ["everyone", "history", "notes", "groups", "settings", "can't be undone", "Contacts"] {
                XCTAssertTrue(message.contains(words), words)
            }
            XCTAssertEqual(message.contains("Pro"), isPro, "Pro is named only to people who have it")
        }
    }

    /// #536: the word has to be typed. Case and stray spaces are forgiven,
    /// since the keyboard adds both.
    func test_eraseConfirmation_needsTheWord() {
        for typed in ["goodbye", "Goodbye", "GOODBYE", " goodbye "] {
            XCTAssertTrue(SettingsEraseRow.isConfirmed(typed), typed)
        }
        for typed in ["", " ", "good", "goodby", "goodbyes", "good bye", "erase"] {
            XCTAssertFalse(SettingsEraseRow.isConfirmed(typed), typed)
        }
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

    func test_resetSection_footerSaysWhatItDoes() {
        XCTAssertEqual(SettingsResetRow.footer, "Everyone starts fresh from today. History is kept.")
    }

    func test_snoozedUntil_omitsThisYear_keepsAnotherYear() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        let now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 16))!
        let thisYear = calendar.date(from: DateComponents(year: 2026, month: 12, day: 20, hour: 12))!
        let nextYear = calendar.date(from: DateComponents(year: 2027, month: 1, day: 4, hour: 12))!
        XCTAssertEqual(ManageListText.snoozedUntil(thisYear, relativeTo: now, calendar: calendar), "until Dec 20")
        XCTAssertEqual(ManageListText.snoozedUntil(nextYear, relativeTo: now, calendar: calendar), "until Jan 4, 2027")
    }

    func test_rowSymbols_areOutline() {
        for name in SettingsSymbol.all {
            XCTAssertFalse(name.hasSuffix(".fill"), "\(name) should be an outline symbol")
        }
    }
}
