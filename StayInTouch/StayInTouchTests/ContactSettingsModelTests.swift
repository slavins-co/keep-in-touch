//
//  ContactSettingsModelTests.swift
//  KeepInTouchTests
//
//  P20 (#463): the Contact Settings sheet's snooze presets, its value text,
//  the Pro gating that keeps an existing value visible and clearable for a
//  free user (I11, I13, I53), and which editors push inside the sheet.
//

import XCTest
@testable import StayInTouch

final class ContactSettingsModelTests: XCTestCase {

    // MARK: - Snooze presets (I11: 3, 7 or 14 days)

    func test_snoozePresets_areThreeSevenAndFourteenDays() {
        XCTAssertEqual(SnoozePreset.allCases.map(\.days), [3, 7, 14])
    }

    func test_snoozePresets_titlesReadInWords() {
        XCTAssertEqual(SnoozePreset.allCases.map(\.title), ["3 days", "1 week", "2 weeks"])
    }

    func test_snoozePreset_dateIsThatManyDaysFromNow() throws {
        let calendar = Calendar(identifier: .gregorian)
        let now = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 12, day: 14, hour: 9)))
        let date = SnoozePreset.oneWeek.date(from: now, calendar: calendar)
        XCTAssertEqual(calendar.dateComponents([.day], from: now, to: date).day, 7)
    }

    func test_pickADateTitle() {
        XCTAssertEqual(ContactSettingsText.pickADate, "Pick a date")
    }

    // MARK: - Value text

    func test_snoozeUntilText_thisYearOmitsTheYear() throws {
        let calendar = Calendar.current
        let now = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 12, day: 14)))
        let until = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 12, day: 21)))
        XCTAssertEqual(ContactSettingsText.snoozedUntil(until, relativeTo: now), "Until \(until.shortDisplay(relativeTo: now))")
        XCTAssertFalse(ContactSettingsText.snoozedUntil(until, relativeTo: now).contains("2026"))
    }

    func test_snoozeUntilText_nextYearKeepsTheYear() throws {
        let calendar = Calendar.current
        let now = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 12, day: 28)))
        let until = try XCTUnwrap(calendar.date(from: DateComponents(year: 2027, month: 1, day: 4)))
        XCTAssertTrue(ContactSettingsText.snoozedUntil(until, relativeTo: now).hasPrefix("Until "))
        XCTAssertTrue(ContactSettingsText.snoozedUntil(until, relativeTo: now).contains("2027"))
    }

    func test_lockedRow_showsProAndSaysProFeature() {
        XCTAssertEqual(ContactSettingsText.lockedValue, "Pro")
        XCTAssertEqual(ContactSettingsText.lockedAccessibilityValue, "Pro feature")
    }

    func test_sectionHeaders_areSentenceCase() {
        XCTAssertEqual(ContactSettingsText.detailsHeader, "Details")
        XCTAssertEqual(ContactSettingsText.trackingHeader, "Tracking and notifications")
    }

    func test_groupsSummary() {
        let names = ["Friend", "Work", "Mentor", "Family"]
        let groups = names.map { TestFactory.makeGroup(name: $0) }
        XCTAssertEqual(ContactSettingsText.groupsSummary([]), "None")
        XCTAssertEqual(ContactSettingsText.groupsSummary(Array(groups.prefix(1))), "Friend")
        XCTAssertEqual(ContactSettingsText.groupsSummary(Array(groups.prefix(2))), "Friend, Work")
        XCTAssertEqual(ContactSettingsText.groupsSummary(groups), "Friend, Work +2")
    }

    // MARK: - Gating (I52, I53)

    func test_rowMode_proSeesTheActiveRow() {
        XCTAssertEqual(ContactSettingsGate.rowMode(isPro: true, hasValue: false), .active)
        XCTAssertEqual(ContactSettingsGate.rowMode(isPro: true, hasValue: true), .active)
    }

    func test_rowMode_freeUserWithoutAValueSeesTheLock() {
        XCTAssertEqual(ContactSettingsGate.rowMode(isPro: false, hasValue: false), .locked)
    }

    func test_rowMode_freeUserWithAnExistingValueSeesAndCanClearIt() {
        XCTAssertEqual(ContactSettingsGate.rowMode(isPro: false, hasValue: true), .active)
    }

    func test_snoozeMode_freeUserWithExistingSnoozeSeesItWithRemove() {
        XCTAssertEqual(ContactSettingsGate.snoozeMode(isPro: false, isSnoozed: true), .snoozed)
    }

    func test_snoozeMode_freeUserNotSnoozedIsLocked() {
        XCTAssertEqual(ContactSettingsGate.snoozeMode(isPro: false, isSnoozed: false), .locked)
    }

    func test_snoozeMode_proNotSnoozedGetsThePresetMenu() {
        XCTAssertEqual(ContactSettingsGate.snoozeMode(isPro: true, isSnoozed: false), .presets)
        XCTAssertEqual(ContactSettingsGate.snoozeMode(isPro: true, isSnoozed: true), .snoozed)
    }

    // MARK: - Editors push inside the sheet

    func test_editorsPushInsideTheSheet() {
        XCTAssertEqual(PersonDetailSheet.changeCadence.contactSettingsRoute, .frequency)
        XCTAssertEqual(PersonDetailSheet.manageGroups.contactSettingsRoute, .groups)
        XCTAssertEqual(PersonDetailSheet.birthdayEditor.contactSettingsRoute, .birthday)
        XCTAssertEqual(PersonDetailSheet.reminderTimePicker.contactSettingsRoute, .reminderTime)
        XCTAssertEqual(PersonDetailSheet.snoozeDatePicker.contactSettingsRoute, .snoozeDate)
        XCTAssertEqual(PersonDetailSheet.customDueDatePicker.contactSettingsRoute, .customDueDate)
        XCTAssertEqual(PersonDetailSheet.resumeDatePicker.contactSettingsRoute, .resumeDate)
    }

    func test_paywallAndLogSheetsStaySheets() {
        XCTAssertNil(PersonDetailSheet.paywall(source: "snooze").contactSettingsRoute)
        XCTAssertNil(PersonDetailSheet.logTouch.contactSettingsRoute)
    }
}
