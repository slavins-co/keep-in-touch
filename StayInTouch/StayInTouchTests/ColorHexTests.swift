//
//  ColorHexTests.swift
//  KeepInTouchTests
//
//  #590: group colors are saved as hex, whatever color space they were
//  picked in.
//

import SwiftUI
import XCTest
@testable import StayInTouch

@MainActor
final class ColorHexTests: XCTestCase {
    /// Display P3 red has a negative green in sRGB, which was saved as
    /// "#116FFFFFFC7FFFFFFDA" and read back as black.
    func testAVividColor_isSavedAsTheNearestOneHexCanHold() {
        XCTAssertEqual(Color(.displayP3, red: 1, green: 0, blue: 0).toHex(), "#FF0000")
        XCTAssertEqual(Color(.displayP3, red: 0, green: 1, blue: 0).toHex(), "#00FF00")
    }

    /// Opening and saving a group must not shift its color.
    func testStarterGroupColors_surviveReadingAndSaving() throws {
        let stack = CoreDataStack.make(inMemory: true, shouldSeedDefaults: true)
        let saved = CoreDataGroupRepository(context: stack.viewContext).fetchAll().map(\.colorHex)
        XCTAssertEqual(saved.count, 4)
        XCTAssertEqual(saved.map { Color(hex: $0).toHex() }, saved)
    }
}
