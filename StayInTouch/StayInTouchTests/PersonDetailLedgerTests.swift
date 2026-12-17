//
//  PersonDetailLedgerTests.swift
//  KeepInTouchTests
//
//  The ledger on person detail (P19, #462): a year heading only where the
//  year changes, dates without the year, the order kept as given (I3), and
//  the quick actions' one line saying why they are off (P18).
//

import XCTest
@testable import StayInTouch

final class PersonDetailLedgerTests: XCTestCase {
    private let calendar = Calendar.current
    private var now: Date!

    override func setUp() {
        super.setUp()
        now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 16, hour: 12))
    }

    // MARK: - Year headings

    func test_rows_thisYearOnly_haveNoYearHeading() {
        let events = [event(2026, 12, 11), event(2026, 11, 30)]

        let rows = LedgerRow.rows(for: events, now: now, calendar: calendar)

        XCTAssertEqual(rows.map(\.yearHeading), [nil, nil])
        XCTAssertEqual(rows.map(\.event.id), events.map(\.id))
    }

    func test_rows_yearHeadingWhereTheYearChanges() {
        let events = [event(2026, 12, 11), event(2025, 11, 30), event(2025, 3, 2), event(2024, 6, 1)]

        let rows = LedgerRow.rows(for: events, now: now, calendar: calendar)

        XCTAssertEqual(rows.map(\.yearHeading), [nil, 2025, nil, 2024])
    }

    func test_rows_newestFromAnEarlierYear_getsAHeadingFirst() {
        let events = [event(2025, 11, 30)]

        let rows = LedgerRow.rows(for: events, now: now, calendar: calendar)

        XCTAssertEqual(rows.map(\.yearHeading), [2025])
    }

    func test_rows_empty() {
        XCTAssertTrue(LedgerRow.rows(for: [], now: now, calendar: calendar).isEmpty)
    }

    // MARK: - Line text

    func test_dateText_isMonthAndDayWithoutYear() {
        let locale = Locale(identifier: "en_US")
        XCTAssertEqual(LedgerRow.dateText(date(2025, 11, 21), calendar: calendar, locale: locale), "Nov 21")
        XCTAssertEqual(LedgerRow.dateText(date(2026, 1, 3), calendar: calendar, locale: locale), "Jan 3")
    }

    func test_methodText_addsTimeOfDayInLowercase() {
        XCTAssertEqual(LedgerRow.methodText(method: .text, timeOfDay: .evening), "Text, evening")
        XCTAssertEqual(LedgerRow.methodText(method: .irl, timeOfDay: nil), "In person")
    }

    // MARK: - Quick actions: why they are off (P18)

    func test_unavailableReason() {
        typealias Bar = PersonQuickActionsBar
        XCTAssertNil(Bar.unavailableReason(hasPhone: true, hasEmail: true, contactUnavailable: false))
        XCTAssertEqual(Bar.unavailableReason(hasPhone: false, hasEmail: false, contactUnavailable: false),
                       "No phone number or email in Contacts.")
        XCTAssertEqual(Bar.unavailableReason(hasPhone: false, hasEmail: true, contactUnavailable: false),
                       "No phone number in Contacts.")
        XCTAssertEqual(Bar.unavailableReason(hasPhone: true, hasEmail: false, contactUnavailable: false),
                       "No email in Contacts.")
        // Unavailable: the block above already says so.
        XCTAssertNil(Bar.unavailableReason(hasPhone: false, hasEmail: false, contactUnavailable: true))
    }

    /// Phone and email arrive by an async Contacts fetch. Until it succeeds
    /// nothing is known to be missing, so no reason shows (no false line,
    /// no jump when it lands; also covers denied access).
    func test_unavailableReason_waitsForTheContactsFetch() {
        typealias Bar = PersonQuickActionsBar
        XCTAssertNil(Bar.unavailableReason(hasPhone: false, hasEmail: false, contactUnavailable: false,
                                           contactInfoLoaded: false))
        XCTAssertEqual(Bar.unavailableReason(hasPhone: false, hasEmail: false, contactUnavailable: false,
                                             contactInfoLoaded: true),
                       "No phone number or email in Contacts.")
    }

    // MARK: - Helpers

    private func date(_ year: Int, _ month: Int, _ day: Int) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12))!
    }

    private func event(_ year: Int, _ month: Int, _ day: Int) -> TouchEvent {
        let at = date(year, month, day)
        return TouchEvent(id: UUID(), personId: UUID(), at: at, method: .text, notes: nil,
                          timeOfDay: nil, createdAt: at, modifiedAt: at)
    }
}
