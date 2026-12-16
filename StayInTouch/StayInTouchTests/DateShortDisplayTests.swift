//
//  DateShortDisplayTests.swift
//  KeepInTouchTests
//
//  Dates read "Jan 13", with the year only when it isn't this year (P3).
//

import XCTest
@testable import StayInTouch

final class DateShortDisplayTests: XCTestCase {
    private let calendar = Calendar.current

    private func date(_ year: Int, _ month: Int, _ day: Int) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12))!
    }

    func test_sameYear_omitsYear() {
        let text = date(2026, 1, 13).shortDisplay(relativeTo: date(2026, 6, 15))
        XCTAssertEqual(text, date(2026, 1, 13).formatted(.dateTime.month(.abbreviated).day()))
        XCTAssertFalse(text.contains("2026"))
    }

    func test_otherYear_showsYear() {
        let text = date(2025, 12, 30).shortDisplay(relativeTo: date(2026, 1, 2))
        XCTAssertTrue(text.contains("2025"), text)
    }
}
