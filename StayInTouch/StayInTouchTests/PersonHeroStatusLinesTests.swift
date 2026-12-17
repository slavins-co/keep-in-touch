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

    // MARK: - Past due (DESIGN.md Person detail: "Time to reach out.")

    func test_overdue_headlineIsTimeToReachOut_bodyLeadsWithDays() {
        let person = makePerson(lastTouchAt: daysAgo(10))

        let lines = PersonHeroSection.statusLines(for: person, cadence: weekly, referenceDate: reference)

        XCTAssertEqual(lines.lastInTouch, "Last in touch 10 days ago")
        XCTAssertEqual(lines.headline, "Time to reach out.")
        XCTAssertEqual(lines.body, "3 days past due. Last in touch 10 days ago.")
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

        XCTAssertEqual(lines.body, "1 day past due. Last in touch 8 days ago.")
        XCTAssertTrue(lines.isOverdue)
    }

    func test_dueToday_isPastDueHeadline_bodyLeadsWithDueToday() {
        var person = makePerson(lastTouchAt: daysAgo(7))
        person.lastTouchMethod = .call

        let lines = PersonHeroSection.statusLines(for: person, cadence: weekly, referenceDate: reference)

        XCTAssertEqual(lines.headline, "Time to reach out.")
        XCTAssertEqual(lines.body, "Due today. Last in touch 7 days ago, by phone.")
        XCTAssertTrue(lines.isOverdue)
    }

    func test_neverLogged_pastDue_saysNotLoggedYet() {
        let person = makePerson(lastTouchAt: nil, cadenceAddedAt: daysAgo(193))

        let lines = PersonHeroSection.statusLines(for: person, cadence: weekly, referenceDate: reference)

        XCTAssertEqual(lines.headline, "Time to reach out.")
        XCTAssertEqual(lines.body, "186 days past due. Not logged yet.")
        XCTAssertTrue(lines.isOverdue)
    }

    // MARK: - Due soon / later

    func test_dueSoon_headlineIsNextDue() {
        let person = makePerson(lastTouchAt: daysAgo(6))

        let lines = PersonHeroSection.statusLines(for: person, cadence: weekly, referenceDate: reference)

        XCTAssertEqual(lines.lastInTouch, "Last in touch 6 days ago")
        XCTAssertEqual(lines.headline, "Next due Jun 16.")
        XCTAssertEqual(lines.body, "Last in touch 6 days ago.")
        XCTAssertFalse(lines.isOverdue)
    }

    func test_dueLater_headlineIsNextDue() {
        let person = makePerson(lastTouchAt: daysAgo(1))

        let lines = PersonHeroSection.statusLines(for: person, cadence: weekly, referenceDate: reference)

        XCTAssertEqual(lines.headline, "Next due Jun 21.")
        XCTAssertEqual(lines.body, "Last in touch yesterday.")
        XCTAssertFalse(lines.isOverdue)
    }

    // MARK: - Never logged

    func test_neverLogged_readsNotLoggedYetWithDueDate() {
        let person = makePerson(lastTouchAt: nil, cadenceAddedAt: daysAgo(2))

        let lines = PersonHeroSection.statusLines(for: person, cadence: weekly, referenceDate: reference)

        XCTAssertEqual(lines.lastInTouch, "Not logged yet")
        XCTAssertEqual(lines.headline, "Next due Jun 20.")
        XCTAssertEqual(lines.body, "Not logged yet.")
        XCTAssertFalse(lines.isOverdue)
        XCTAssertFalse(lines.accessibilityText.contains("All good"))
    }

    func test_neverLogged_withNoAnchor_hasNoHeadline() {
        let person = makePerson(lastTouchAt: nil, cadenceAddedAt: nil)

        let lines = PersonHeroSection.statusLines(for: person, cadence: weekly, referenceDate: reference)

        XCTAssertNil(lines.headline)
        XCTAssertEqual(lines.body, "Not logged yet.")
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

    func test_paused_readsTrackingPausedAndIsNotOverdue() {
        let person = makePerson(lastTouchAt: daysAgo(30), isPaused: true)

        let lines = PersonHeroSection.statusLines(for: person, cadence: weekly, referenceDate: reference)

        XCTAssertEqual(lines.headline, "Tracking paused.")
        XCTAssertEqual(lines.body, "Last in touch 4 weeks ago.")
        XCTAssertFalse(lines.isOverdue)
    }

    func test_snoozed_readsSnoozedUntil() {
        let person = makePerson(lastTouchAt: daysAgo(30), snoozedUntil: daysAgo(-5))

        let lines = PersonHeroSection.statusLines(for: person, cadence: weekly, referenceDate: reference)

        XCTAssertEqual(lines.headline, "Snoozed until Jun 20.")
        XCTAssertEqual(lines.body, "Last in touch 4 weeks ago.")
        XCTAssertFalse(lines.isOverdue)
    }

    func test_accessibilityText_readsHeadlineThenBody() {
        let person = makePerson(lastTouchAt: daysAgo(10))

        let lines = PersonHeroSection.statusLines(for: person, cadence: weekly, referenceDate: reference)

        XCTAssertEqual(lines.accessibilityText, "Time to reach out. 3 days past due. Last in touch 10 days ago.")
    }

    // MARK: - Title block (P17)

    func test_subtitle_groupsThenCadence() {
        XCTAssertEqual(PersonHeroSection.subtitle(groupNames: ["Friend", "Work"], cadenceName: "Bi-Weekly"),
                       "Friend, Work. Bi-Weekly.")
        XCTAssertEqual(PersonHeroSection.subtitle(groupNames: [], cadenceName: "Bi-Weekly"), "Bi-Weekly.")
        XCTAssertEqual(PersonHeroSection.subtitle(groupNames: ["Friend"], cadenceName: nil), "Friend.")
        XCTAssertNil(PersonHeroSection.subtitle(groupNames: [], cadenceName: nil))
    }

    func test_birthdayText_todayTomorrowOrDate() {
        let today = Birthday(month: 6, day: 15, year: nil)
        let tomorrow = Birthday(month: 6, day: 16, year: 1990)
        let later = Birthday(month: 1, day: 13, year: nil)
        XCTAssertEqual(PersonHeroSection.birthdayText(today, referenceDate: reference), "Birthday today")
        XCTAssertEqual(PersonHeroSection.birthdayText(tomorrow, referenceDate: reference), "Birthday tomorrow")
        XCTAssertEqual(PersonHeroSection.birthdayText(later, referenceDate: reference), "Birthday \(later.formatted)")
    }

    func test_birthdayText_feb29ObservedOnFeb28InCommonYear() {
        // 2027 is not a leap year: a Feb 29 birthday is observed on Feb 28 (I14).
        let feb28 = calendar.date(from: DateComponents(year: 2027, month: 2, day: 28, hour: 9))!
        XCTAssertEqual(PersonHeroSection.birthdayText(Birthday(month: 2, day: 29, year: nil), referenceDate: feb28),
                       "Birthday today")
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
