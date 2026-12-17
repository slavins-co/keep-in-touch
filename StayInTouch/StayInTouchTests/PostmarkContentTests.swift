//
//  PostmarkContentTests.swift
//  StayInTouchTests
//
//  The postmark on person detail (#454, P5): it shows the newest
//  `TouchEvent` (Q1), "Nov 21" this year and "Nov 2025" for an earlier one,
//  nothing when no touch is logged, and it follows the newest remaining
//  event after a delete (I3). A fresh start writes no event (I19), so the
//  postmark keeps the newest real touch.
//

import XCTest
@testable import StayInTouch

final class PostmarkContentTests: XCTestCase {
    private var calendar: Calendar!
    private var now: Date!

    override func setUp() {
        super.setUp()
        calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/New_York")!
        now = date(2026, 12, 16)
    }

    private func date(_ year: Int, _ month: Int, _ day: Int, hour: Int = 9) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour))!
    }

    private func event(_ at: Date, _ method: TouchMethod, createdAt: Date? = nil) -> TouchEvent {
        TouchEvent(id: UUID(), personId: UUID(), at: at, method: method, notes: nil, timeOfDay: nil,
                   createdAt: createdAt ?? at, modifiedAt: createdAt ?? at)
    }

    private func content(_ events: [TouchEvent]) -> PostmarkContent? {
        PostmarkContent.newest(in: events, now: now, calendar: calendar, locale: Locale(identifier: "en_US"))
    }

    func test_noEvents_givesNoPostmark() {
        XCTAssertNil(content([]))
    }

    func test_picksTheNewestEvent_inAnyOrder() {
        let events = [
            event(date(2026, 10, 2), .call),
            event(date(2026, 11, 21), .text),
            event(date(2026, 3, 14), .email),
        ]
        XCTAssertEqual(content(events), PostmarkContent(method: "TEXT", date: "NOV 21"))
    }

    func test_earlierYear_showsMonthAndYear() {
        XCTAssertEqual(content([event(date(2025, 11, 21), .email)]),
                       PostmarkContent(method: "EMAIL", date: "NOV 2025"))
    }

    func test_methodWords_useTheDisplayName() {
        XCTAssertEqual(content([event(date(2026, 12, 1), .irl)])?.method, "IN PERSON")
        XCTAssertEqual(content([event(date(2026, 12, 1), .facetime)])?.method, "FACETIME")
    }

    func test_sameDay_laterCreatedWins() {
        let day = date(2026, 12, 10)
        let events = [
            event(day, .call, createdAt: day),
            event(day, .text, createdAt: day.addingTimeInterval(60)),
        ]
        XCTAssertEqual(content(events)?.method, "TEXT")
    }

    func test_afterDeletingTheNewest_followsTheNextNewest() {
        let newest = event(date(2026, 12, 10), .text)
        let older = event(date(2025, 8, 3), .call)
        var events = [older, newest]
        events.removeAll { $0.id == newest.id }
        XCTAssertEqual(content(events), PostmarkContent(method: "CALL", date: "AUG 2025"))
    }
}

/// The detail view model hands the postmark to the hero from its own events,
/// never from the headline fields (Q1, I19, I27).
@MainActor
final class PersonDetailPostmarkTests: XCTestCase {
    private var person: Person!
    private var touchRepo: MockTouchEventRepository!
    private var sut: PersonDetailViewModel!

    override func setUp() async throws {
        try await super.setUp()
        let cadence = TestFactory.makeCadence()
        person = TestFactory.makePerson(cadenceId: cadence.id)
        let personRepo = MockPersonRepository()
        personRepo.people = [person]
        let cadenceRepo = MockCadenceRepository()
        cadenceRepo.cadences = [cadence]
        touchRepo = MockTouchEventRepository()
        sut = PersonDetailViewModel(person: person, personRepository: personRepo, cadenceRepository: cadenceRepo,
                                    groupRepository: MockGroupRepository(), touchRepository: touchRepo)
    }

    func test_neverLogged_hasNoPostmark() {
        sut.load()
        XCTAssertNil(sut.postmark)
    }

    func test_deletingTheNewestTouch_movesThePostmarkToTheNextOne() {
        let now = Date()
        let older = TestFactory.makeTouchEvent(personId: person.id, at: now.addingTimeInterval(-86_400 * 3), method: .call)
        let newer = TestFactory.makeTouchEvent(personId: person.id, at: now, method: .text)
        touchRepo.events = [older, newer]
        sut.load()
        XCTAssertEqual(sut.postmark?.method, "TEXT")

        sut.deleteTouch(newer)

        XCTAssertEqual(sut.postmark?.method, "CALL")
    }

    /// Fresh start moves `lastTouchAt` and writes no event (I19): the
    /// postmark stays on the newest real touch.
    func test_freshStartHeadline_doesNotMoveThePostmark() throws {
        let old = TestFactory.makeTouchEvent(personId: person.id, at: Date().addingTimeInterval(-86_400 * 40), method: .email)
        touchRepo.events = [old]
        var freshStarted = person!
        freshStarted.lastTouchAt = Date()
        freshStarted.lastTouchMethod = .text
        let personRepo = MockPersonRepository()
        personRepo.people = [freshStarted]
        let cadenceRepo = MockCadenceRepository()
        cadenceRepo.cadences = [TestFactory.makeCadence(id: person.cadenceId)]
        sut = PersonDetailViewModel(person: freshStarted, personRepository: personRepo, cadenceRepository: cadenceRepo,
                                    groupRepository: MockGroupRepository(), touchRepository: touchRepo)
        sut.load()

        XCTAssertEqual(sut.postmark?.method, "EMAIL")
    }
}
