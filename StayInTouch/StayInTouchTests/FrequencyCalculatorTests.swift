//
//  FrequencyCalculatorTests.swift
//  KeepInTouchTests
//
//  Created by Codex on 2/2/26.
//

import XCTest
@testable import StayInTouch

@MainActor
final class FrequencyCalculatorTests: XCTestCase {
    func testNoTouchNoGroupAddedIsUnknown() {
        let cadenceId = UUID()
        let person = Person(
            identity: Person.Identity(id: UUID(), displayName: "Joe", initials: "J", avatarColor: "#FF6B6B"),
            cadenceId: cadenceId,
            groupIds: [],
            isPaused: false,
            isTracked: true,
            notifications: Person.NotificationConfig(notificationsMuted: false, birthdayNotificationsEnabled: true),
            metadata: Person.Metadata(contactUnavailable: false, isDemoData: false, createdAt: Date(), modifiedAt: Date(), sortOrder: 0)
        )
        let cadence = Cadence(id: cadenceId, name: "Weekly", frequencyDays: 7, warningDays: 2, colorHex: nil, isDefault: true, sortOrder: 0, createdAt: Date(), modifiedAt: Date())
        let status = FrequencyCalculator(referenceDate: Date()).status(for: person, in: [cadence])
        XCTAssertEqual(status, .unknown)
    }

    func testNoTouchWithCadenceAddedDateBecomesOutOfSLAAfterSlaDays() {
        let cadenceId = UUID()
        let start = Date()
        let reference = Calendar.current.date(byAdding: .day, value: 7, to: start) ?? start
        let person = Person(
            identity: Person.Identity(id: UUID(), displayName: "Joe", initials: "J", avatarColor: "#FF6B6B"),
            cadenceId: cadenceId,
            groupIds: [],
            isPaused: false,
            isTracked: true,
            touchState: Person.TouchState(cadenceAddedAt: start),
            notifications: Person.NotificationConfig(notificationsMuted: false, birthdayNotificationsEnabled: true),
            metadata: Person.Metadata(contactUnavailable: false, isDemoData: false, createdAt: start, modifiedAt: start, sortOrder: 0)
        )
        let cadence = Cadence(id: cadenceId, name: "Weekly", frequencyDays: 7, warningDays: 2, colorHex: nil, isDefault: true, sortOrder: 0, createdAt: start, modifiedAt: start)
        let status = FrequencyCalculator(referenceDate: reference).status(for: person, in: [cadence])
        XCTAssertEqual(status, .overdue)
    }

    func testPausedIsAlwaysInSLA() {
        let cadenceId = UUID()
        let person = Person(
            identity: Person.Identity(id: UUID(), displayName: "Pat", initials: "P", avatarColor: "#FF6B6B"),
            cadenceId: cadenceId,
            groupIds: [],
            isPaused: true,
            isTracked: true,
            notifications: Person.NotificationConfig(notificationsMuted: false, birthdayNotificationsEnabled: true),
            metadata: Person.Metadata(contactUnavailable: false, isDemoData: false, createdAt: Date(), modifiedAt: Date(), sortOrder: 0)
        )
        let cadence = Cadence(id: cadenceId, name: "Weekly", frequencyDays: 7, warningDays: 2, colorHex: nil, isDefault: true, sortOrder: 0, createdAt: Date(), modifiedAt: Date())
        let status = FrequencyCalculator(referenceDate: Date()).status(for: person, in: [cadence])
        XCTAssertEqual(status, .onTrack)
    }

    func testDaysOverdueUsesCadenceAddedDateWhenNoTouches() {
        let cadenceId = UUID()
        let start = Date()
        let reference = Calendar.current.date(byAdding: .day, value: 10, to: start) ?? start
        let person = Person(
            identity: Person.Identity(id: UUID(), displayName: "Joe", initials: "J", avatarColor: "#FF6B6B"),
            cadenceId: cadenceId,
            groupIds: [],
            isPaused: false,
            isTracked: true,
            touchState: Person.TouchState(cadenceAddedAt: start),
            notifications: Person.NotificationConfig(notificationsMuted: false, birthdayNotificationsEnabled: true),
            metadata: Person.Metadata(contactUnavailable: false, isDemoData: false, createdAt: start, modifiedAt: start, sortOrder: 0)
        )
        let cadence = Cadence(id: cadenceId, name: "Weekly", frequencyDays: 7, warningDays: 2, colorHex: nil, isDefault: true, sortOrder: 0, createdAt: start, modifiedAt: start)
        let overdue = FrequencyCalculator(referenceDate: reference).daysOverdue(for: person, in: [cadence])
        XCTAssertEqual(overdue, 3)
    }

    // MARK: - Calendar Day Boundary Tests (#152)

    func testDaysSinceLastTouchUsesCalendarDaysNotHours() {
        // Touch at 11 PM yesterday, check at 8 AM today → should be 1 day, not 0
        let cal = Calendar.current
        let todayAt8AM = cal.date(bySettingHour: 8, minute: 0, second: 0, of: Date())!
        let yesterdayAt11PM = cal.date(byAdding: .hour, value: -9, to: todayAt8AM)!

        let cadenceId = UUID()
        let person = Person(
            identity: Person.Identity(id: UUID(), displayName: "Eve", initials: "E", avatarColor: "#FF6B6B"),
            cadenceId: cadenceId,
            groupIds: [],
            isPaused: false,
            isTracked: true,
            touchState: Person.TouchState(lastTouchAt: yesterdayAt11PM),
            notifications: Person.NotificationConfig(notificationsMuted: false, birthdayNotificationsEnabled: true),
            metadata: Person.Metadata(contactUnavailable: false, isDemoData: false, createdAt: Date(), modifiedAt: Date(), sortOrder: 0)
        )

        let days = FrequencyCalculator(referenceDate: todayAt8AM).daysSinceLastTouch(for: person)
        XCTAssertEqual(days, 1, "Touch yesterday at 11 PM should count as 1 calendar day ago, not 0")
    }

    func testDaysSinceLastTouchSameCalendarDayIsZero() {
        // Touch at 1 AM, check at 11 PM same day → should be 0
        let cal = Calendar.current
        let todayAt1AM = cal.date(bySettingHour: 1, minute: 0, second: 0, of: Date())!
        let todayAt11PM = cal.date(bySettingHour: 23, minute: 0, second: 0, of: Date())!

        let cadenceId = UUID()
        let person = Person(
            identity: Person.Identity(id: UUID(), displayName: "Sam", initials: "S", avatarColor: "#FF6B6B"),
            cadenceId: cadenceId,
            groupIds: [],
            isPaused: false,
            isTracked: true,
            touchState: Person.TouchState(lastTouchAt: todayAt1AM),
            notifications: Person.NotificationConfig(notificationsMuted: false, birthdayNotificationsEnabled: true),
            metadata: Person.Metadata(contactUnavailable: false, isDemoData: false, createdAt: Date(), modifiedAt: Date(), sortOrder: 0)
        )

        let days = FrequencyCalculator(referenceDate: todayAt11PM).daysSinceLastTouch(for: person)
        XCTAssertEqual(days, 0, "Touch earlier same calendar day should count as 0 days ago")
    }

    func testStatusUsesCalendarDaysForOverdueCheck() {
        // Touch at 11 PM, 7 days later at 8 AM → only ~6.4 24-hour periods
        // but 7 calendar days → should be overdue for a 7-day frequency
        let cal = Calendar.current
        let touchDate = cal.date(bySettingHour: 23, minute: 0, second: 0, of: Date())!
        let referenceDate = cal.date(byAdding: .day, value: 7, to: cal.date(bySettingHour: 8, minute: 0, second: 0, of: Date())!)!

        let cadenceId = UUID()
        let person = Person(
            identity: Person.Identity(id: UUID(), displayName: "Alex", initials: "A", avatarColor: "#FF6B6B"),
            cadenceId: cadenceId,
            groupIds: [],
            isPaused: false,
            isTracked: true,
            touchState: Person.TouchState(lastTouchAt: touchDate),
            notifications: Person.NotificationConfig(notificationsMuted: false, birthdayNotificationsEnabled: true),
            metadata: Person.Metadata(contactUnavailable: false, isDemoData: false, createdAt: Date(), modifiedAt: Date(), sortOrder: 0)
        )
        let cadence = Cadence(id: cadenceId, name: "Weekly", frequencyDays: 7, warningDays: 2, colorHex: nil, isDefault: true, sortOrder: 0, createdAt: Date(), modifiedAt: Date())

        let status = FrequencyCalculator(referenceDate: referenceDate).status(for: person, in: [cadence])
        XCTAssertEqual(status, .overdue, "7 calendar days should trigger overdue even if fewer than 7×24 hours elapsed")
    }

    // MARK: - Custom Due Date Tests (#9)

    func testCustomDueDatePastIsOverdue() {
        let now = Date()
        let cal = Calendar.current
        let cadenceId = UUID()
        let lastTouch = cal.date(byAdding: .day, value: -3, to: now)!
        let customDue = cal.date(byAdding: .day, value: -1, to: now)!

        let person = TestFactory.makePerson(cadenceId: cadenceId, lastTouchAt: lastTouch, customDueDate: customDue)
        let cadence = Cadence(id: cadenceId, name: "Monthly", frequencyDays: 30, warningDays: 5, colorHex: nil, isDefault: true, sortOrder: 0, createdAt: now, modifiedAt: now)

        let calc = FrequencyCalculator(referenceDate: now)
        XCTAssertEqual(calc.status(for: person, in: [cadence]), .overdue)
        XCTAssertEqual(calc.daysOverdue(for: person, in: [cadence]), 1)
    }

    func testCustomDueDateInWarningWindowIsDueSoon() {
        let now = Date()
        let cal = Calendar.current
        let cadenceId = UUID()
        let lastTouch = cal.date(byAdding: .day, value: -3, to: now)!
        let customDue = cal.date(byAdding: .day, value: 2, to: now)!

        let person = TestFactory.makePerson(cadenceId: cadenceId, lastTouchAt: lastTouch, customDueDate: customDue)
        let cadence = Cadence(id: cadenceId, name: "Monthly", frequencyDays: 30, warningDays: 5, colorHex: nil, isDefault: true, sortOrder: 0, createdAt: now, modifiedAt: now)

        let status = FrequencyCalculator(referenceDate: now).status(for: person, in: [cadence])
        XCTAssertEqual(status, .dueSoon)
    }

    func testCustomDueDateSoonerThanCadenceTakesPrecedence() {
        let now = Date()
        let cal = Calendar.current
        let cadenceId = UUID()
        // Last touch 3 days ago, cadence says due in 7 days (4 remaining)
        let lastTouch = cal.date(byAdding: .day, value: -3, to: now)!
        // Custom due date is tomorrow — sooner than cadence due date
        let customDue = cal.date(byAdding: .day, value: 1, to: now)!

        let person = TestFactory.makePerson(cadenceId: cadenceId, lastTouchAt: lastTouch, customDueDate: customDue)
        let cadence = Cadence(id: cadenceId, name: "Weekly", frequencyDays: 7, warningDays: 2, colorHex: nil, isDefault: true, sortOrder: 0, createdAt: now, modifiedAt: now)

        let status = FrequencyCalculator(referenceDate: now).status(for: person, in: [cadence])
        XCTAssertEqual(status, .dueSoon, "Custom due date tomorrow should override cadence due date (4 days remaining)")
    }

    func testCustomDueDateFullyOverridesGroupFrequency() {
        let now = Date()
        let cal = Calendar.current
        let cadenceId = UUID()
        // Last touch 8 days ago — would be overdue for 7-day cadence
        let lastTouch = cal.date(byAdding: .day, value: -8, to: now)!
        // Custom due date far in the future — fully replaces cadence frequency
        let customDue = cal.date(byAdding: .day, value: 30, to: now)!

        let person = TestFactory.makePerson(cadenceId: cadenceId, lastTouchAt: lastTouch, customDueDate: customDue)
        let cadence = Cadence(id: cadenceId, name: "Weekly", frequencyDays: 7, warningDays: 2, colorHex: nil, isDefault: true, sortOrder: 0, createdAt: now, modifiedAt: now)

        let status = FrequencyCalculator(referenceDate: now).status(for: person, in: [cadence])
        XCTAssertEqual(status, .onTrack, "Custom due date fully overrides cadence frequency — 30 days out means on track")
    }

    func testNoLastTouchWithCustomDueDateDerivesStatus() {
        let now = Date()
        let cal = Calendar.current
        let cadenceId = UUID()
        let customDue = cal.date(byAdding: .day, value: -2, to: now)!

        let person = TestFactory.makePerson(cadenceId: cadenceId, customDueDate: customDue)
        let cadence = Cadence(id: cadenceId, name: "Weekly", frequencyDays: 7, warningDays: 2, colorHex: nil, isDefault: true, sortOrder: 0, createdAt: now, modifiedAt: now)

        let calc = FrequencyCalculator(referenceDate: now)
        XCTAssertEqual(calc.status(for: person, in: [cadence]), .overdue)
        XCTAssertEqual(calc.daysOverdue(for: person, in: [cadence]), 2)
    }

    func testPausedWithCustomDueDateStillOnTrack() {
        let now = Date()
        let cal = Calendar.current
        let cadenceId = UUID()
        let customDue = cal.date(byAdding: .day, value: -5, to: now)!

        let person = TestFactory.makePerson(cadenceId: cadenceId, isPaused: true, customDueDate: customDue)
        let cadence = Cadence(id: cadenceId, name: "Weekly", frequencyDays: 7, warningDays: 2, colorHex: nil, isDefault: true, sortOrder: 0, createdAt: now, modifiedAt: now)

        XCTAssertEqual(FrequencyCalculator(referenceDate: now).status(for: person, in: [cadence]), .onTrack)
    }

    func testSnoozedWithCustomDueDateStillOnTrack() {
        let now = Date()
        let cal = Calendar.current
        let cadenceId = UUID()
        let customDue = cal.date(byAdding: .day, value: -5, to: now)!
        let snoozedUntil = cal.date(byAdding: .day, value: 3, to: now)!

        let person = TestFactory.makePerson(cadenceId: cadenceId, snoozedUntil: snoozedUntil, customDueDate: customDue)
        let cadence = Cadence(id: cadenceId, name: "Weekly", frequencyDays: 7, warningDays: 2, colorHex: nil, isDefault: true, sortOrder: 0, createdAt: now, modifiedAt: now)

        XCTAssertEqual(FrequencyCalculator(referenceDate: now).status(for: person, in: [cadence]), .onTrack)
    }

    func testEffectiveDueDateReturnsCustomDateWhenSet() {
        let now = Date()
        let cal = Calendar.current
        let cadenceId = UUID()
        let lastTouch = cal.date(byAdding: .day, value: -3, to: now)!
        // Custom due is later than group due — custom still wins (full override)
        let customDue = cal.date(byAdding: .day, value: 20, to: now)!

        let person = TestFactory.makePerson(cadenceId: cadenceId, lastTouchAt: lastTouch, customDueDate: customDue)
        let cadence = Cadence(id: cadenceId, name: "Weekly", frequencyDays: 7, warningDays: 2, colorHex: nil, isDefault: true, sortOrder: 0, createdAt: now, modifiedAt: now)

        let calc = FrequencyCalculator(referenceDate: now)
        let dueDate = calc.effectiveDueDate(for: person, in: [cadence])
        XCTAssertNotNil(dueDate)
        XCTAssertEqual(cal.startOfDay(for: dueDate!), cal.startOfDay(for: customDue),
                        "Custom due date should be returned regardless of cadence frequency")
    }

    func testCustomDueDateFullyOverridesFrequencyWhenOverdue() {
        let now = Date()
        let cal = Calendar.current
        let cadenceId = UUID()
        // Last touch 14 days ago — way overdue for 7-day cadence
        let lastTouch = cal.date(byAdding: .day, value: -14, to: now)!
        // Custom due date 10 days out — this IS the due date now
        let customDue = cal.date(byAdding: .day, value: 10, to: now)!

        let person = TestFactory.makePerson(cadenceId: cadenceId, lastTouchAt: lastTouch, customDueDate: customDue)
        let cadence = Cadence(id: cadenceId, name: "Weekly", frequencyDays: 7, warningDays: 2, colorHex: nil, isDefault: true, sortOrder: 0, createdAt: now, modifiedAt: now)

        let calc = FrequencyCalculator(referenceDate: now)
        XCTAssertEqual(calc.status(for: person, in: [cadence]), .onTrack,
                        "Person overdue by frequency but custom due date 10 days out should show on track")
        XCTAssertEqual(calc.daysOverdue(for: person, in: [cadence]), 0,
                        "No days overdue when custom due date is in the future")
    }

    // MARK: - #395: never-contacted copy

    private func makeNeverContactedPerson(cadenceId: UUID, cadenceAddedAt: Date?) -> Person {
        Person(
            identity: Person.Identity(id: UUID(), displayName: "Sample Person", initials: "SP", avatarColor: "#FF6B6B"),
            cadenceId: cadenceId,
            groupIds: [],
            isPaused: false,
            isTracked: true,
            touchState: Person.TouchState(cadenceAddedAt: cadenceAddedAt),
            notifications: Person.NotificationConfig(notificationsMuted: false, birthdayNotificationsEnabled: true),
            metadata: Person.Metadata(contactUnavailable: false, isDemoData: false, createdAt: Date(), modifiedAt: Date(), sortOrder: 0)
        )
    }

    func testTimeAgoText_nilLastTouchWithCadenceAddedAt_isNotLoggedYet() {
        let person = makeNeverContactedPerson(cadenceId: UUID(), cadenceAddedAt: Date())
        XCTAssertEqual(FrequencyCalculator(referenceDate: Date()).timeAgoText(for: person), "Not logged yet")
    }

    func testTimeAgoText_nilLastTouchNoCadenceAddedAt_isNotLoggedYet() {
        let person = makeNeverContactedPerson(cadenceId: UUID(), cadenceAddedAt: nil)
        XCTAssertEqual(FrequencyCalculator(referenceDate: Date()).timeAgoText(for: person), "Not logged yet")
    }

    func testTimeAgoText_withLastTouch_unchanged() {
        var person = makeNeverContactedPerson(cadenceId: UUID(), cadenceAddedAt: Date())
        let now = Date()
        person.lastTouchAt = now
        XCTAssertEqual(FrequencyCalculator(referenceDate: now).timeAgoText(for: person), "Today")
        person.lastTouchAt = Calendar.current.date(byAdding: .day, value: -3, to: now)
        XCTAssertEqual(FrequencyCalculator(referenceDate: now).timeAgoText(for: person), "3d ago")
    }

    func testTimeAgoText_nilLastTouch_stillUsesCadenceAddedAtForDueDate() {
        let cadenceId = UUID()
        let now = Date()
        let person = makeNeverContactedPerson(cadenceId: cadenceId, cadenceAddedAt: now)
        let cadence = Cadence(id: cadenceId, name: "Weekly", frequencyDays: 7, warningDays: 2, colorHex: nil, isDefault: true, sortOrder: 0, createdAt: now, modifiedAt: now)
        XCTAssertEqual(FrequencyCalculator(referenceDate: now).daysUntilDue(for: person, in: [cadence]), 7)
    }

    // MARK: - #395: hero status lines (merged with the two-line hero, #407)

    /// Mid-year, so the short date never needs a year.
    private var heroNow: Date {
        Calendar.current.date(from: DateComponents(year: 2026, month: 6, day: 15, hour: 12))!
    }

    private func heroLines(for person: Person, cadenceId: UUID) -> PersonHeroSection.StatusLines {
        let now = heroNow
        let cadence = Cadence(id: cadenceId, name: "Monthly", frequencyDays: 30, warningDays: 7, colorHex: nil, isDefault: true, sortOrder: 0, createdAt: now, modifiedAt: now)
        return PersonHeroSection.statusLines(for: person, cadence: cadence, referenceDate: now)
    }

    private func nextDueText(daysFromNow days: Int) -> String {
        let cal = Calendar.current
        let due = cal.date(byAdding: .day, value: days, to: cal.startOfDay(for: heroNow))!
        return "Next due \(due.formatted(Date.FormatStyle().month(.abbreviated).day()))."
    }

    func testHeroStatus_nilLastTouch_onTrack_isNotLoggedYetWithDueDate_neverAllGood() {
        let cadenceId = UUID()
        // Due in 20 days on a 30-day cadence: on track, never touched.
        let added = Calendar.current.date(byAdding: .day, value: -10, to: heroNow)!
        let lines = heroLines(for: makeNeverContactedPerson(cadenceId: cadenceId, cadenceAddedAt: added), cadenceId: cadenceId)
        XCTAssertEqual(lines.lastInTouch, "Not logged yet")
        XCTAssertEqual(lines.headline, nextDueText(daysFromNow: 20))
        XCTAssertFalse(lines.isOverdue)
    }

    func testHeroStatus_nilLastTouch_dueSoon_isNotLoggedYetWithDueDate() {
        let cadenceId = UUID()
        let added = Calendar.current.date(byAdding: .day, value: -29, to: heroNow)!  // due tomorrow
        let lines = heroLines(for: makeNeverContactedPerson(cadenceId: cadenceId, cadenceAddedAt: added), cadenceId: cadenceId)
        XCTAssertEqual(lines.lastInTouch, "Not logged yet")
        XCTAssertEqual(lines.headline, nextDueText(daysFromNow: 1))
        XCTAssertFalse(lines.isOverdue)
    }

    func testHeroStatus_withLastTouch_onTrack_showsLastTalkedAndNextDue() {
        let cadenceId = UUID()
        var person = makeNeverContactedPerson(cadenceId: cadenceId, cadenceAddedAt: heroNow)
        person.lastTouchAt = heroNow
        let lines = heroLines(for: person, cadenceId: cadenceId)
        XCTAssertEqual(lines.lastInTouch, "Last in touch today")
        XCTAssertEqual(lines.headline, nextDueText(daysFromNow: 30))
    }
}
