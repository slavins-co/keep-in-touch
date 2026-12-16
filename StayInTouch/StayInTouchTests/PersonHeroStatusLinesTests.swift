//
//  PersonHeroStatusLinesTests.swift
//  KeepInTouchTests
//
//  The hero's two status lines (#407): "Last in touch ..." (or "Not logged
//  yet") and "Next due ..." (or "N days past due"). A person with no
//  logged touch never reads "All good" (#395).
//

import XCTest
@testable import StayInTouch

final class PersonHeroStatusLinesTests: XCTestCase {
    private let calendar = Calendar.current
    private var reference: Date!
    private var weekly: Cadence!

    override func setUp() {
        super.setUp()
        // Mon Jun 15 2026, noon local.
        reference = calendar.date(from: DateComponents(year: 2026, month: 6, day: 15, hour: 12))
        weekly = Cadence(
            id: UUID(), name: "Weekly", frequencyDays: 7, warningDays: 2,
            colorHex: nil, isDefault: true, sortOrder: 0,
            createdAt: Date(), modifiedAt: Date()
        )
    }

    // MARK: - Overdue

    func test_overdue_showsOverdueByDaysAndFlagsOverdue() {
        let person = makePerson(lastTouchAt: daysAgo(10))

        let lines = PersonHeroSection.statusLines(for: person, cadence: weekly, referenceDate: reference)

        XCTAssertEqual(lines.lastInTouch, "Last in touch 10 days ago")
        XCTAssertEqual(lines.nextDue, "3 days past due")
        XCTAssertTrue(lines.isOverdue)
    }

    func test_lastInTouch_namesTheMethod() {
        var person = makePerson(lastTouchAt: daysAgo(21))
        let expected: [(TouchMethod, String)] = [
            (.text, "Last in touch 3 weeks ago, by text"),
            (.call, "Last in touch 3 weeks ago, by phone"),
            (.irl, "Last in touch 3 weeks ago, in person"),
            (.email, "Last in touch 3 weeks ago, by email"),
            (.facetime, "Last in touch 3 weeks ago, on FaceTime"),
            (.other, "Last in touch 3 weeks ago"),
        ]
        for (method, text) in expected {
            person.lastTouchMethod = method
            let lines = PersonHeroSection.statusLines(for: person, cadence: weekly, referenceDate: reference)
            XCTAssertEqual(lines.lastInTouch, text)
        }
    }

    func test_overdueByOneDay_isSingular() {
        let person = makePerson(lastTouchAt: daysAgo(8))

        let lines = PersonHeroSection.statusLines(for: person, cadence: weekly, referenceDate: reference)

        XCTAssertEqual(lines.nextDue, "1 day past due")
        XCTAssertTrue(lines.isOverdue)
    }

    func test_dueToday_readsDueToday() {
        let person = makePerson(lastTouchAt: daysAgo(7))

        let lines = PersonHeroSection.statusLines(for: person, cadence: weekly, referenceDate: reference)

        XCTAssertEqual(lines.nextDue, "Due today")
        XCTAssertTrue(lines.isOverdue)
    }

    // MARK: - Due soon / later

    func test_dueSoon_showsNextDueDate() {
        let person = makePerson(lastTouchAt: daysAgo(6))

        let lines = PersonHeroSection.statusLines(for: person, cadence: weekly, referenceDate: reference)

        XCTAssertEqual(lines.lastInTouch, "Last in touch 6 days ago")
        XCTAssertEqual(lines.nextDue, "Next due Jun 16")
        XCTAssertFalse(lines.isOverdue)
    }

    func test_dueLater_showsNextDueDate() {
        let person = makePerson(lastTouchAt: daysAgo(1))

        let lines = PersonHeroSection.statusLines(for: person, cadence: weekly, referenceDate: reference)

        XCTAssertEqual(lines.lastInTouch, "Last in touch yesterday")
        XCTAssertEqual(lines.nextDue, "Next due Jun 21")
        XCTAssertFalse(lines.isOverdue)
    }

    // MARK: - Never logged

    func test_neverLogged_readsNotLoggedYetWithDueDate() {
        let person = makePerson(lastTouchAt: nil, cadenceAddedAt: daysAgo(2))

        let lines = PersonHeroSection.statusLines(for: person, cadence: weekly, referenceDate: reference)

        XCTAssertEqual(lines.lastInTouch, "Not logged yet")
        XCTAssertEqual(lines.nextDue, "Next due Jun 20")
        XCTAssertFalse(lines.isOverdue)
        XCTAssertFalse(lines.accessibilityText.contains("All good"))
    }

    func test_neverLogged_withNoAnchor_hasNoDueLine() {
        let person = makePerson(lastTouchAt: nil, cadenceAddedAt: nil)

        let lines = PersonHeroSection.statusLines(for: person, cadence: weekly, referenceDate: reference)

        XCTAssertEqual(lines.lastInTouch, "Not logged yet")
        XCTAssertNil(lines.nextDue)
        XCTAssertFalse(lines.isOverdue)
    }

    // MARK: - Relative wording

    func test_lastInTouch_today() {
        let lines = PersonHeroSection.statusLines(
            for: makePerson(lastTouchAt: reference), cadence: weekly, referenceDate: reference
        )
        XCTAssertEqual(lines.lastInTouch, "Last in touch today")
    }

    func test_lastInTouch_weeksAndMonths() {
        let monthly = Cadence(
            id: UUID(), name: "Monthly", frequencyDays: 30, warningDays: 5,
            colorHex: nil, isDefault: false, sortOrder: 1,
            createdAt: Date(), modifiedAt: Date()
        )
        let threeWeeks = PersonHeroSection.statusLines(
            for: makePerson(lastTouchAt: daysAgo(21)), cadence: monthly, referenceDate: reference
        )
        XCTAssertEqual(threeWeeks.lastInTouch, "Last in touch 3 weeks ago")

        let threeMonths = PersonHeroSection.statusLines(
            for: makePerson(lastTouchAt: daysAgo(95)), cadence: monthly, referenceDate: reference
        )
        XCTAssertEqual(threeMonths.lastInTouch, "Last in touch 3 months ago")
    }

    // MARK: - Paused / snoozed

    func test_paused_readsPausedAndIsNotOverdue() {
        let person = makePerson(lastTouchAt: daysAgo(30), isPaused: true)

        let lines = PersonHeroSection.statusLines(for: person, cadence: weekly, referenceDate: reference)

        XCTAssertEqual(lines.nextDue, "Paused")
        XCTAssertFalse(lines.isOverdue)
    }

    func test_snoozed_readsSnoozedUntil() {
        let person = makePerson(lastTouchAt: daysAgo(30), snoozedUntil: daysAgo(-5))

        let lines = PersonHeroSection.statusLines(for: person, cadence: weekly, referenceDate: reference)

        XCTAssertEqual(lines.nextDue, "Snoozed until Jun 20")
        XCTAssertFalse(lines.isOverdue)
    }

    func test_accessibilityText_readsBothLines() {
        let person = makePerson(lastTouchAt: daysAgo(10))

        let lines = PersonHeroSection.statusLines(for: person, cadence: weekly, referenceDate: reference)

        XCTAssertEqual(lines.accessibilityText, "Last in touch 10 days ago. 3 days past due")
    }

    // MARK: - Helpers

    private func daysAgo(_ days: Int) -> Date {
        calendar.date(byAdding: .day, value: -days, to: reference)!
    }

    private func makePerson(
        lastTouchAt: Date?,
        cadenceAddedAt: Date? = nil,
        isPaused: Bool = false,
        snoozedUntil: Date? = nil
    ) -> Person {
        Person(
            identity: Person.Identity(id: UUID(), displayName: "Sample Person", initials: "SP", avatarColor: "#FF6B6B"),
            cadenceId: weekly.id,
            groupIds: [],
            isPaused: isPaused,
            isTracked: true,
            touchState: Person.TouchState(
                lastTouchAt: lastTouchAt,
                snoozedUntil: snoozedUntil,
                cadenceAddedAt: cadenceAddedAt ?? lastTouchAt.map { _ in reference.addingTimeInterval(-86_400 * 400) }
            ),
            notifications: Person.NotificationConfig(notificationsMuted: false, birthdayNotificationsEnabled: true),
            metadata: Person.Metadata(contactUnavailable: false, isDemoData: false, createdAt: Date(), modifiedAt: Date(), sortOrder: 0)
        )
    }
}
