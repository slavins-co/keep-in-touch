//
//  SymbolsTests.swift
//  StayInTouchTests
//
//  Every catalog name must be a real SF Symbol and unique.
//

import XCTest
import UIKit
@testable import StayInTouch

final class SymbolsTests: XCTestCase {
    func test_allNames_areRealSystemSymbols() {
        for name in Symbols.all {
            XCTAssertNotNil(UIImage(systemName: name), "\(name) is not an SF Symbol")
        }
    }

    func test_allNames_areUniqueAndOutline() {
        XCTAssertEqual(Set(Symbols.all).count, Symbols.all.count)
        for name in Symbols.all {
            XCTAssertFalse(name.hasSuffix(".fill"), "\(name) must be an outline variant")
        }
    }

    // MARK: - P34

    func test_touchMethodIcons_areOutlineRealSymbols() {
        for method in TouchMethod.allCases {
            let name = DS.touchMethodIcon(method)
            XCTAssertFalse(name.hasSuffix(".fill"), "\(method) uses \(name)")
            XCTAssertNotNil(UIImage(systemName: name), "\(name) is not an SF Symbol")
        }
    }

    func test_preferredMessengerIcons_areOutlineRealSymbols() {
        for messenger in PreferredMessenger.allCases {
            let name = messenger.iconName
            XCTAssertFalse(name.hasSuffix(".fill"), "\(messenger) uses \(name)")
            XCTAssertNotNil(UIImage(systemName: name), "\(name) is not an SF Symbol")
        }
    }

    func test_catalog_namesTheSharedGlyphs() {
        XCTAssertEqual(Symbols.filter, "line.3.horizontal.decrease")
        XCTAssertEqual(Symbols.birthday, "birthday.cake")
        XCTAssertEqual(Symbols.done, "checkmark.circle")
        XCTAssertEqual(Symbols.warning, "exclamationmark.triangle")
    }

    func test_filterAccessibilityValue_countsFilters() {
        XCTAssertEqual(FilterButtonLabel.accessibilityValue(count: 0), "Off")
        XCTAssertEqual(FilterButtonLabel.accessibilityValue(count: 1), "1 filter on")
        XCTAssertEqual(FilterButtonLabel.accessibilityValue(count: 2), "2 filters on")
    }
}
