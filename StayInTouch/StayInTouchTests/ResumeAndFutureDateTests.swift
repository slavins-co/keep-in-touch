//
//  ResumeAndFutureDateTests.swift
//  KeepInTouchTests
//
//  #577: both resume screens record the same answer. #578: no connection is
//  dated in the future, where it would stop real ones from counting.
//

import XCTest
@testable import StayInTouch

@MainActor
final class ResumeAndFutureDateTests: XCTestCase {
    private let people = MockPersonRepository()
    private let cadences = MockCadenceRepository()
    private let touches = MockTouchEventRepository()
    private let now = Date()
    private var monthly: Cadence!

    override func setUp() async throws {
        try await super.setUp()
        monthly = TestFactory.makeCadence(name: "Monthly", frequencyDays: 30)
        cadences.cadences = [monthly]
    }

    private func days(_ count: Int) -> Date { Calendar.current.date(byAdding: .day, value: count, to: now)! }

    private func pausedPerson(customDueDate: Date? = nil) -> Person {
        let person = TestFactory.makePerson(
            cadenceId: monthly.id, lastTouchAt: days(-20), lastTouchMethod: .call,
            isPaused: true, customDueDate: customDueDate
        )
        people.people = [person]
        touches.events = []
        return person
    }

    /// Resume as each of the two screens does it.
    private func resumeOnBothScreens(
        _ date: Date?, customDueDate: Date? = nil, check: (Person, String) throws -> Void
    ) throws {
        let onPage = pausedPerson(customDueDate: customDueDate)
        PersonDetailViewModel(
            person: onPage, personRepository: people, cadenceRepository: cadences,
            groupRepository: MockGroupRepository(), touchRepository: touches
        ).resumeAndUpdateLastTouch(date: date)
        try check(try XCTUnwrap(people.fetch(id: onPage.id)), "person page")

        let inSettings = pausedPerson(customDueDate: customDueDate)
        PausedContactsViewModel(personRepository: people, touchEventRepository: touches)
            .resume([inSettings], lastTouchAt: date)
        try check(try XCTUnwrap(people.fetch(id: inSettings.id)), "Settings > Paused")
    }

    func testToday_isRecorded_andEndsAPassedReminderDate() throws {
        try resumeOnBothScreens(now, customDueDate: days(-3)) { person, screen in
            XCTAssertFalse(person.isPaused, screen)
            XCTAssertEqual(touches.events.map(\.at), [now], screen)
            XCTAssertEqual(touches.events.map(\.notes), ["Resumed tracking"], screen)
            XCTAssertEqual(person.lastTouchMethod, .other, screen)
            XCTAssertEqual(FrequencyCalculator().status(for: person, in: cadences.cadences), .onTrack, screen)
        }
    }

    func testAnOlderDate_keepsTheReminderDate() throws {
        try resumeOnBothScreens(days(-40), customDueDate: days(5)) { person, screen in
            XCTAssertEqual(person.lastTouchAt, days(-40), screen)
            XCTAssertEqual(person.customDueDate, days(5), screen)
        }
    }

    func testSkip_recordsNothing() throws {
        try resumeOnBothScreens(nil) { person, screen in
            XCTAssertFalse(person.isPaused, screen)
            XCTAssertTrue(touches.events.isEmpty, screen)
            XCTAssertEqual(person.lastTouchMethod, .call, screen)
        }
    }

    func testAFailedSave_leavesThePersonPaused() throws {
        touches.saveError = CocoaError(.fileWriteOutOfSpace)
        try resumeOnBothScreens(now) { person, screen in
            XCTAssertTrue(person.isPaused, screen)
            XCTAssertEqual(person.lastTouchAt, days(-20), screen)
        }
    }

    /// The connection must not stay behind, or a retry records it twice.
    func testAFailedPersonSave_leavesNoConnection() throws {
        people.saveError = CocoaError(.fileWriteOutOfSpace)
        try resumeOnBothScreens(now) { person, screen in
            XCTAssertTrue(person.isPaused, screen)
            XCTAssertTrue(touches.events.isEmpty, screen)
        }
    }

    // MARK: - Future dates

    func testAFutureResumeDate_isToday() throws {
        try resumeOnBothScreens(days(30)) { person, screen in
            XCTAssertLessThanOrEqual(try XCTUnwrap(person.lastTouchAt), Date(), screen)
            XCTAssertTrue(touches.events.allSatisfy { $0.at <= Date() }, screen)
        }
    }

    private func runShortcut(date: Date) async throws -> [TouchEvent] {
        let mom = TestFactory.makePerson(name: "Mom")
        let harness = IntentTestHarness(people: [mom])
        defer { harness.tearDown() }
        let intent = LogTouchIntent()
        intent.person = PersonAppEntity(person: mom)
        intent.method = .call
        intent.notes = nil
        intent.date = date
        do { _ = try await intent.perform() } catch {
            XCTAssertTrue(harness.touchRepo.savedEvents.isEmpty)
            throw error
        }
        return harness.touchRepo.savedEvents
    }

    func testShortcut_refusesALaterDay() async {
        do {
            _ = try await runShortcut(date: days(1))
            XCTFail("A connection tomorrow was logged")
        } catch {}
    }

    func testShortcut_takesALaterTimeTodayAsNow() async throws {
        let endOfToday = Calendar.current.startOfDay(for: days(1)).addingTimeInterval(-1)
        let saved = try await runShortcut(date: endOfToday)
        XCTAssertEqual(saved.count, 1)
        XCTAssertLessThanOrEqual(try XCTUnwrap(saved.first).at, Date())
    }

    func testShortcut_keepsAPastDate() async throws {
        let saved = try await runShortcut(date: days(-2))
        XCTAssertEqual(saved.map(\.at), [days(-2)])
    }
}
