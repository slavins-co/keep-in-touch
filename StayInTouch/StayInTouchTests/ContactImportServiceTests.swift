//
//  ContactImportServiceTests.swift
//  KeepInTouchTests
//

import CoreData
import XCTest
@testable import StayInTouch

@MainActor
final class ContactImportServiceTests: XCTestCase {

    private var stack: CoreDataStack!
    private var personRepo: CoreDataPersonRepository!
    private var cadenceRepo: CoreDataCadenceRepository!
    private var touchRepo: CoreDataTouchEventRepository!
    private var sut: ContactImportService!
    private var cadenceId: UUID!

    override func setUp() async throws {
        try await super.setUp()
        stack = CoreDataStack.make(inMemory: true, shouldSeedDefaults: false)
        let context = stack.viewContext
        personRepo = CoreDataPersonRepository(context: context)
        cadenceRepo = CoreDataCadenceRepository(context: context)
        touchRepo = CoreDataTouchEventRepository(context: context)

        // Seed a default cadence so importSelectedContacts can find one
        cadenceId = UUID()
        let cadence = Cadence(
            id: cadenceId,
            name: "Monthly",
            frequencyDays: 30,
            warningDays: 7,
            colorHex: nil,
            isDefault: true,
            sortOrder: 0,
            createdAt: Date(),
            modifiedAt: Date()
        )
        try? cadenceRepo.save(cadence)

        sut = ContactImportService(
            personRepository: personRepo,
            touchEventRepository: touchRepo,
            coreDataStack: stack
        )
    }

    override func tearDown() async throws {
        sut = nil
        touchRepo = nil
        cadenceRepo = nil
        personRepo = nil
        stack = nil
        try await super.tearDown()
    }

    // MARK: - importSelectedContacts

    func testImportSelectedContacts_savesPersonsToInjectedStack() async {
        let summary = ContactSummary(identifier: "abc-123", displayName: "Alice Smith", initials: "AS")

        await sut.importSelectedContacts([summary])

        let people = personRepo.fetchAll()
        XCTAssertEqual(people.count, 1)
        XCTAssertEqual(people.first?.displayName, "Alice Smith")
        XCTAssertEqual(people.first?.cnIdentifier, "abc-123")
    }

    func testImportSelectedContacts_avatarColorIsTheStampColorThePickerShowed() async {
        let summary = ContactSummary(identifier: "abc-123", displayName: "Alice Smith", initials: "AS")

        await sut.importSelectedContacts([summary])

        XCTAssertEqual(personRepo.fetchAll().first?.avatarColor, AvatarColors.stableHex(for: "abc-123"))
    }

    // MARK: - AvatarColors.stableHex (P23, #465)

    func testStableHex_isTheSameForTheSameIdentifier() {
        XCTAssertEqual(AvatarColors.stableHex(for: "abc-123"), AvatarColors.stableHex(for: "abc-123"))
    }

    func testStableHex_isAlwaysAPaletteColor() {
        for id in ["", "a", "abc-123", "410FE041-5C4E-48DA-B4DE-04C15EA3DBAC:ABPerson", "Ω≈ç√"] {
            XCTAssertTrue(AvatarColors.palette.contains(AvatarColors.stableHex(for: id)), id)
        }
    }

    func testStableHex_spreadsAcrossThePalette() {
        let hexes = Set((0..<64).map { AvatarColors.stableHex(for: "contact-\($0)") })
        XCTAssertGreaterThanOrEqual(hexes.count, 6)
    }

    func testImportSelectedContacts_sameIdentifiersTwice_createsOnePersonEach() async {
        let summaries = [
            ContactSummary(identifier: "id-1", displayName: "Sample Person One", initials: "SO"),
            ContactSummary(identifier: "id-2", displayName: "Sample Person Two", initials: "ST")
        ]

        await sut.importSelectedContacts(summaries)
        await sut.importSelectedContacts(summaries)

        let people = personRepo.fetchAll()
        XCTAssertEqual(people.count, 2)
        XCTAssertEqual(Set(people.compactMap(\.cnIdentifier)), ["id-1", "id-2"])
    }

    func testImportSelectedContacts_assignsGroupFromGroupAssignments() async {
        let altCadenceId = UUID()
        let altCadence = Cadence(
            id: altCadenceId,
            name: "Weekly",
            frequencyDays: 7,
            warningDays: 2,
            colorHex: nil,
            isDefault: false,
            sortOrder: 1,
            createdAt: Date(),
            modifiedAt: Date()
        )
        try? cadenceRepo.save(altCadence)

        let summary = ContactSummary(identifier: "bob-456", displayName: "Bob Jones", initials: "BJ")

        await sut.importSelectedContacts([summary], groupAssignments: ["bob-456": altCadenceId])

        let person = personRepo.fetchAll().first
        XCTAssertEqual(person?.cadenceId, altCadenceId, "Should use the provided cadence assignment, not the default")
    }

    func testImportSelectedContacts_seedsTouchEventWhenLastTouchProvided() async {
        let summary = ContactSummary(identifier: "carol-789", displayName: "Carol White", initials: "CW")

        await sut.importSelectedContacts([summary], lastTouchSelections: ["carol-789": .thisWeek])

        let people = personRepo.fetchAll()
        XCTAssertEqual(people.count, 1)
        XCTAssertNotNil(people.first?.lastTouchAt, "lastTouchAt should be seeded for .thisWeek")

        let touchEvents = touchRepo.fetchAll(for: people.first!.id)
        XCTAssertEqual(touchEvents.count, 1, "A TouchEvent should be created when last touch is provided")
    }

    func testImportSelectedContacts_doesNotSeedTouchEventWhenCantRemember() async {
        let summary = ContactSummary(identifier: "dave-000", displayName: "Dave Brown", initials: "DB")

        await sut.importSelectedContacts([summary], lastTouchSelections: ["dave-000": .cantRemember])

        let people = personRepo.fetchAll()
        XCTAssertEqual(people.count, 1)
        XCTAssertNil(people.first?.lastTouchAt)

        let touchEvents = touchRepo.fetchAll(for: people.first!.id)
        XCTAssertEqual(touchEvents.count, 0, "No TouchEvent should be created when cantRemember is selected")
    }

    // MARK: - #395: staggered first due dates

    /// Formula: for the i-th (0-based) of n "Can't remember" people on a cadence of F days,
    /// due = startOfDay(today) + 1 + floor(i * F / n) days. For n = 4, F = 30 that is day 1, 8, 16, 23.
    func testImportSelectedContacts_fourCantRememberOnMonthly_dueOnDay1_8_16_23_fromTomorrow() async {
        let summaries = ["Ann", "Ben", "Cam", "Dee"].enumerated().map { i, name in
            ContactSummary(identifier: "stagger-\(i)", displayName: "\(name) Sample", initials: "S\(i)")
        }
        let now = Date()
        await sut.importSelectedContacts(summaries, lastTouchSelections: [:])

        let cal = Calendar.current
        let today = cal.startOfDay(for: now)
        let cadence = cadenceRepo.fetchAll().first!
        let calc = FrequencyCalculator(referenceDate: now)
        let people = personRepo.fetchAll().sorted { $0.sortOrder < $1.sortOrder }
        XCTAssertEqual(people.map(\.displayName), summaries.map(\.displayName), "Order follows the picker order")
        let offsets = people.map { calc.calendarDaysBetween(from: today, to: calc.effectiveDueDate(for: $0, in: [cadence])!) }
        XCTAssertEqual(offsets, [1, 8, 16, 23])
        XCTAssertTrue(people.allSatisfy { $0.lastTouchAt == nil })
    }

    func testImportSelectedContacts_stagger_nobodyOverdueOnDayZero_andOverdueQueryAgrees() async {
        let summaries = (0..<4).map { ContactSummary(identifier: "day0-\($0)", displayName: "P\($0) Sample", initials: "P\($0)") }
        let now = Date()
        await sut.importSelectedContacts(summaries, lastTouchSelections: [:])

        let cadence = cadenceRepo.fetchAll().first!
        let calc = FrequencyCalculator(referenceDate: now)
        for person in personRepo.fetchAll() {
            XCTAssertNotEqual(calc.status(for: person, in: [cadence]), .overdue)
            XCTAssertEqual(calc.daysOverdue(for: person, in: [cadence]), 0)
        }
        let overdueList = PersonStatusService(referenceDate: now)
            .overduePeople(personRepo.fetchTracked(includePaused: false), cadences: cadenceRepo.fetchAll())
        XCTAssertTrue(overdueList.isEmpty, "The overdue list (Home and the Overdue intent) must agree on day 0")
    }

    func testImportSelectedContacts_stagger_overdueListFlipsOnlyAfterDueDate() async {
        let summaries = (0..<2).map { ContactSummary(identifier: "flip-\($0)", displayName: "P\($0) Sample", initials: "P\($0)") }
        let now = Date()
        await sut.importSelectedContacts(summaries, lastTouchSelections: [:])
        // Offsets are 1 and 16. Two days out the first is overdue, the second is not.
        let later = Calendar.current.date(byAdding: .day, value: 2, to: now)!
        let overdue = PersonStatusService(referenceDate: later)
            .overduePeople(personRepo.fetchTracked(includePaused: false), cadences: cadenceRepo.fetchAll())
        XCTAssertEqual(overdue.map(\.displayName), ["P0 Sample"])
    }

    func testImportSelectedContacts_stagger_seededPeopleAreNotStaggered() async {
        let a = ContactSummary(identifier: "seed-a", displayName: "Seeded Sample", initials: "SS")
        let b = ContactSummary(identifier: "seed-b", displayName: "Unseeded Sample", initials: "US")
        let now = Date()
        await sut.importSelectedContacts([a, b], lastTouchSelections: ["seed-a": .thisWeek])

        let cadence = cadenceRepo.fetchAll().first!
        let calc = FrequencyCalculator(referenceDate: now)
        let today = Calendar.current.startOfDay(for: now)
        let unseeded = personRepo.fetchAll().first { $0.cnIdentifier == "seed-b" }!
        XCTAssertEqual(calc.calendarDaysBetween(from: today, to: calc.effectiveDueDate(for: unseeded, in: [cadence])!), 1, "A lone unseeded person is due tomorrow")
        let seeded = personRepo.fetchAll().first { $0.cnIdentifier == "seed-a" }!
        XCTAssertNotNil(seeded.lastTouchAt)
    }

    func testImportSelectedContacts_emptyInput_savesNothing() async {
        await sut.importSelectedContacts([])

        XCTAssertEqual(personRepo.fetchAll().count, 0)
    }

    func testImportSelectedContacts_setsCorrectSortOrder() async {
        let summaries = [
            ContactSummary(identifier: "a", displayName: "Alice", initials: "A"),
            ContactSummary(identifier: "b", displayName: "Bob", initials: "B"),
            ContactSummary(identifier: "c", displayName: "Carol", initials: "C"),
        ]

        await sut.importSelectedContacts(summaries)

        let people = personRepo.fetchAll().sorted { $0.sortOrder < $1.sortOrder }
        XCTAssertEqual(people.map { $0.sortOrder }, [0, 1, 2])
    }
}
