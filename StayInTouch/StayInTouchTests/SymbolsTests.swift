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
}
