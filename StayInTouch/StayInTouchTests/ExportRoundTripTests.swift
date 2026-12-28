//
//  ExportRoundTripTests.swift
//  KeepInTouchTests
//
//  #546: the JSON export is the backup offered before "Erase all data", so
//  what a person has must survive export, erase and import. For people
//  already in the app, an import adds what is missing and never clears or
//  replaces what is there.
//

import CoreData
import XCTest
@testable import StayInTouch

@MainActor
final class ExportRoundTripTests: XCTestCase {

    /// The app's store as a new install has it, with export and import on top.
    private struct App {
        let eraser: StoreEraser
        let people: CoreDataPersonRepository
        let cadences: CoreDataCadenceRepository
        let groups: CoreDataGroupRepository
        let touches: CoreDataTouchEventRepository
        let exporter: DataExportService
        let importer: DataImportService

        init() throws {
            let context = CoreDataTestStack().container.newBackgroundContext()
            eraser = StoreEraser(context: context)
            people = CoreDataPersonRepository(context: context)
            cadences = CoreDataCadenceRepository(context: context)
            groups = CoreDataGroupRepository(context: context)
            touches = CoreDataTouchEventRepository(context: context)
            exporter = DataExportService(
                personRepository: people, cadenceRepository: cadences,
                groupRepository: groups, touchEventRepository: touches
            )
            importer = DataImportService(
                personRepository: people, cadenceRepository: cadences,
                groupRepository: groups, touchEventRepository: touches,
                backgroundWorkScheduler: CoreDataBackgroundWorkScheduler(contextFactory: { context })
            )
            try DefaultDataSeeder(context: context).seedIfNeeded()
        }
    }

    private var app: App!
    private var cadence: Cadence!
    private var group: StayInTouch.Group!

    /// Whole seconds: the file stores dates as ISO 8601 without fractions.
    private let now = Date(timeIntervalSince1970: Date().timeIntervalSince1970.rounded(.down))
    private func days(_ count: Double) -> Date { now.addingTimeInterval(count * 86_400) }

    override func setUp() async throws {
        try await super.setUp()
        app = try App()
        cadence = TestFactory.makeCadence(name: "Every ten days", frequencyDays: 10, isDefault: false)
        group = TestFactory.makeGroup(name: "Book Club")
        try app.cadences.save(cadence)
        try app.groups.save(group)
    }

    override func tearDown() async throws {
        app = nil
        try await super.tearDown()
    }

    // MARK: - Helpers

    /// Every optional set, every switch away from its default.
    private func fullPerson(id: UUID = UUID()) -> Person {
        Person(
            identity: Person.Identity(
                id: id, cnIdentifier: "contact-1", displayName: "Sample Person", nickname: "Sam",
                initials: "SP", avatarColor: "#FF6B6B"
            ),
            cadenceId: cadence.id,
            groupIds: [group.id],
            isPaused: true,
            isTracked: true,
            birthday: Birthday(month: 5, day: 14, year: 1990),
            touchState: Person.TouchState(
                lastTouchAt: days(-3), lastTouchMethod: .call, lastTouchNotes: "Talked about the move",
                nextTouchNotes: "Ask about the new place", snoozedUntil: days(9), customDueDate: days(12),
                cadenceAddedAt: days(-40)
            ),
            notifications: Person.NotificationConfig(
                notificationsMuted: true, customBreachTime: LocalTime(hour: 7, minute: 45),
                birthdayNotificationsEnabled: false, preferredMessenger: .signal
            ),
            metadata: Person.Metadata(
                contactUnavailable: false, isDemoData: false,
                createdAt: days(-90), modifiedAt: days(-3), sortOrder: 0
            )
        )
    }

    private func saveWithHistory(_ person: Person) throws {
        try app.people.save(person)
        try app.touches.batchSave([
            TestFactory.makeTouchEvent(
                personId: person.id, at: days(-20), method: .irl, notes: "Coffee", timeOfDay: .morning
            ),
            TestFactory.makeTouchEvent(
                personId: person.id, at: days(-3), method: .call, notes: "Talked about the move", timeOfDay: .evening
            )
        ])
    }

    /// A field added later is nil here until someone sets it, which fails the
    /// test and points at the export.
    private func assertEverythingIsSet<T>(_ value: T) {
        for child in Mirror(reflecting: value).children {
            let field = Mirror(reflecting: child.value)
            XCTAssertFalse(
                field.displayStyle == .optional && field.children.isEmpty,
                "Set \(T.self).\(child.label ?? "?") in this test, so the export is checked for it"
            )
        }
    }

    /// Export, "Erase all data", then import. `beforeImport` stands in for
    /// what someone does in between, such as onboarding.
    private func exportEraseImport(beforeImport: () throws -> Void = {}) async throws {
        let url = try XCTUnwrap(app.exporter.exportJSON().first)
        defer { try? FileManager.default.removeItem(at: url) }
        try app.eraser.eraseAll()
        XCTAssertTrue(app.people.fetchAll().isEmpty)
        try beforeImport()
        try await importFile(at: url)
    }

    private func importFile(at url: URL) async throws {
        let parsed = await app.importer.parseImportFile(url: url)
        _ = await app.importer.executeImport(try XCTUnwrap(parsed))
    }

    /// Imports a file holding one person, written by hand so a test can leave
    /// keys out, as files from older versions do.
    private func importPerson(id: UUID, _ fields: [String: Any]) async throws {
        let stamp = ISO8601DateFormatter().string(from: days(-90))
        var person: [String: Any] = [
            "id": id.uuidString, "displayName": "Sample Person", "groupIds": [String](), "groupNames": [String](),
            "isPaused": false, "createdAt": stamp, "modifiedAt": stamp
        ]
        person.merge(fields) { $1 }
        let file: [String: Any] = [
            "version": 3, "exportedAt": stamp, "cadences": [Any](), "groups": [Any](), "people": [person]
        ]
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("round-trip-\(UUID().uuidString).json")
        try JSONSerialization.data(withJSONObject: file).write(to: url)
        defer { try? FileManager.default.removeItem(at: url) }
        try await importFile(at: url)
    }

    private func text(_ date: Date) -> String { ISO8601DateFormatter().string(from: date) }

    /// By name: the frequency from `setUp` can sort before it.
    private func starterCadence() throws -> Cadence {
        try XCTUnwrap(app.cadences.fetchAll().first { $0.name == "Weekly" })
    }

    /// Someone already in the app, with nothing optional filled in.
    private func saveBarePerson(lastTouchAt: Date? = nil) throws -> Person {
        let cadenceId = try starterCadence().id
        var person = TestFactory.makePerson(name: "Sample Person", cadenceId: cadenceId, lastTouchAt: lastTouchAt)
        person.initials = "SP"
        try app.people.save(person)
        return person
    }

    // MARK: - Export, erase, import

    func testRoundTrip_everyFieldOfAPersonComesBack() async throws {
        let original = fullPerson()
        assertEverythingIsSet(original)
        try saveWithHistory(original)

        try await exportEraseImport()

        let restored = try XCTUnwrap(app.people.fetchAll().first)
        // What an import decides for itself; everything else must match.
        var expected = fullPerson(id: restored.id)
        expected.cnIdentifier = nil
        expected.avatarColor = restored.avatarColor
        expected.modifiedAt = restored.modifiedAt
        expected.cadenceId = try XCTUnwrap(app.cadences.fetchAll().first { $0.name == cadence.name }).id
        expected.groupIds = [try XCTUnwrap(app.groups.fetchAll().first { $0.name == group.name }).id]
        XCTAssertEqual(restored, expected)
    }

    func testRoundTrip_everyFieldOfAConnectionComesBack() async throws {
        let original = fullPerson()
        try saveWithHistory(original)

        let before = app.touches.fetchAll(for: original.id)
        try await exportEraseImport()

        let restored = try XCTUnwrap(app.people.fetchAll().first)
        let after = app.touches.fetchAll(for: restored.id)
        before.forEach(assertEverythingIsSet)
        // Fresh ids and timestamps; everything else must match.
        let expected = zip(before, after).map { was, now in
            TouchEvent(
                id: now.id, personId: restored.id, at: was.at, method: was.method, notes: was.notes,
                timeOfDay: was.timeOfDay, createdAt: now.createdAt, modifiedAt: now.modifiedAt
            )
        }
        XCTAssertEqual(before.count, 2)
        XCTAssertEqual(after, expected)
    }

    /// Two of a kind on one day, without notes: the log sheet's defaults, twice.
    func testRoundTrip_twoOfAKindOnOneDay_bothComeBack() async throws {
        let person = TestFactory.makePerson(name: "Sample Person", cadenceId: cadence.id)
        try app.people.save(person)
        let morning = Calendar.current.startOfDay(for: days(-2)).addingTimeInterval(9 * 3_600)
        try app.touches.batchSave([
            TestFactory.makeTouchEvent(personId: person.id, at: morning, method: .text, timeOfDay: .morning),
            TestFactory.makeTouchEvent(
                personId: person.id, at: morning.addingTimeInterval(10 * 3_600), method: .text, timeOfDay: .evening
            )
        ])
        let url = try XCTUnwrap(app.exporter.exportJSON().first)
        defer { try? FileManager.default.removeItem(at: url) }
        try app.eraser.eraseAll()

        let first = await app.importer.parseImportFile(url: url)
        XCTAssertEqual(first?.newTouchEventCount, 2, "The preview promises both")
        _ = await app.importer.executeImport(try XCTUnwrap(first))

        let restored = try XCTUnwrap(app.people.fetchAll().first)
        XCTAssertEqual(app.touches.fetchAll(for: restored.id).map(\.timeOfDay), [.evening, .morning])

        let second = await app.importer.parseImportFile(url: url)
        XCTAssertEqual(second?.newTouchEventCount, 0, "The same file again brings nothing new")
        _ = await app.importer.executeImport(try XCTUnwrap(second))
        XCTAssertEqual(app.touches.fetchAll(for: restored.id).count, 2)
    }

    func testRoundTrip_nothingLogged_keepsTheDueDate() async throws {
        var original = fullPerson()
        original.lastTouchAt = nil
        original.lastTouchMethod = nil
        original.lastTouchNotes = nil
        original.customDueDate = nil
        original.cadenceAddedAt = days(-8)
        try app.people.save(original)
        let calculator = FrequencyCalculator(referenceDate: now)
        let dueBefore = try XCTUnwrap(calculator.effectiveDueDate(for: original, in: app.cadences.fetchAll()))

        try await exportEraseImport()

        let restored = try XCTUnwrap(app.people.fetchAll().first)
        XCTAssertEqual(calculator.effectiveDueDate(for: restored, in: app.cadences.fetchAll()), dueBefore)
    }

    /// The reset moves the last contact's date without logging a connection.
    func testRoundTrip_afterResettingDates_keepsTheMethodAndNote() async throws {
        var original = fullPerson()
        original.lastTouchAt = now
        try saveWithHistory(original)

        try await exportEraseImport()

        let restored = try XCTUnwrap(app.people.fetchAll().first)
        XCTAssertEqual(restored.lastTouchAt, now)
        XCTAssertEqual(restored.lastTouchMethod, .call)
        XCTAssertEqual(restored.lastTouchNotes, "Talked about the move")
    }

    /// Sample people have no mark in the file, so a restore would make them real.
    func testRoundTrip_samplePeopleStayOut() async throws {
        let sample = TestFactory.makePerson(name: "Sample Contact", cadenceId: cadence.id, isDemoData: true)
        try app.people.batchSave([TestFactory.makePerson(name: "Real Person", cadenceId: cadence.id), sample])
        try app.touches.save(TestFactory.makeTouchEvent(personId: sample.id, at: days(-1), notes: "Sample note"))

        let csv = app.exporter.exportCSV()
        defer { csv.forEach { try? FileManager.default.removeItem(at: $0) } }
        XCTAssertEqual(csv.count, 2)
        let spreadsheets = try csv.map { try String(contentsOf: $0, encoding: .utf8) }.joined()
        XCTAssertTrue(spreadsheets.contains("Real Person"))
        XCTAssertFalse(spreadsheets.contains("Sample"))

        try await exportEraseImport()
        XCTAssertEqual(app.people.fetchAll().map(\.displayName), ["Real Person"])
    }

    /// A sample person is left out of the next backup and deleted with the
    /// sample data, so nobody real may be merged into one.
    func testImport_sampleWithTheSameName_isNotTheRealPerson() async throws {
        let real = TestFactory.makePerson(name: "James Allen", cadenceId: cadence.id)
        try app.people.save(real)
        try app.touches.save(TestFactory.makeTouchEvent(personId: real.id, at: days(-3), notes: "Coffee"))

        try await exportEraseImport {
            let starter = try starterCadence()
            try app.people.save(TestFactory.makePerson(name: "James Allen", cadenceId: starter.id, isDemoData: true))
        }

        let restored = app.people.fetchAll().filter { !$0.isDemoData }
        XCTAssertEqual(restored.map(\.displayName), ["James Allen"])
        XCTAssertEqual(restored.flatMap { app.touches.fetchAll(for: $0.id) }.map(\.notes), ["Coffee"])
    }

    /// A Contacts card can hold only a phone number. Someone added from one
    /// has no name, and their history must still come back, once.
    func testRoundTrip_personWithoutAName_comesBackWithTheirHistory() async throws {
        let nameless = TestFactory.makePerson(name: "", cadenceId: cadence.id)
        try app.people.save(nameless)
        try app.touches.save(TestFactory.makeTouchEvent(personId: nameless.id, at: days(-3), notes: "Coffee"))
        let url = try XCTUnwrap(app.exporter.exportJSON().first)
        defer { try? FileManager.default.removeItem(at: url) }
        try app.eraser.eraseAll()

        for _ in 1...2 {
            try await importFile(at: url)
            XCTAssertEqual(app.people.fetchAll().count, 1)
            let restored = try XCTUnwrap(app.people.fetchAll().first)
            XCTAssertEqual(app.touches.fetchAll(for: restored.id).map(\.notes), ["Coffee"])
        }
    }

    /// Everyone without a name shares the stand-in one, which must not make
    /// them the same person, nor add them again on a second import.
    func testRoundTrip_peopleWithoutANameStayApart() async throws {
        let first = TestFactory.makePerson(name: "", cadenceId: cadence.id)
        let second = TestFactory.makePerson(name: "", cadenceId: cadence.id)
        try app.people.save(first)
        try app.touches.save(TestFactory.makeTouchEvent(personId: first.id, at: days(-3), notes: "Coffee"))
        let older = try XCTUnwrap(app.exporter.exportJSON().first)
        defer { try? FileManager.default.removeItem(at: older) }
        let olderCopy = older.appendingPathExtension("older")
        try FileManager.default.moveItem(at: older, to: olderCopy)
        defer { try? FileManager.default.removeItem(at: olderCopy) }

        try app.people.save(second)
        try app.touches.save(TestFactory.makeTouchEvent(personId: second.id, at: days(-5), notes: "Lunch"))
        let newer = try XCTUnwrap(app.exporter.exportJSON().first)
        defer { try? FileManager.default.removeItem(at: newer) }
        try app.eraser.eraseAll()

        try await importFile(at: olderCopy)
        for _ in 1...2 {
            try await importFile(at: newer)
            let histories = app.people.fetchAll().map { app.touches.fetchAll(for: $0.id).map(\.notes) }
            XCTAssertEqual(histories.count, 2)
            XCTAssertTrue(histories.contains(["Coffee"]))
            XCTAssertTrue(histories.contains(["Lunch"]))
        }
    }

    /// Added together, a nameless person and Kate share a creation date and
    /// their first connection. That never makes them the same person (#574).
    func testImport_namelessPerson_neverLandsOnSomeoneAddedWithThem() async throws {
        let together = days(-20)
        func add(_ name: String, notes: String) throws {
            var person = TestFactory.makePerson(name: name, cadenceId: cadence.id)
            person.createdAt = together
            try app.people.save(person)
            try app.touches.save(TestFactory.makeTouchEvent(personId: person.id, at: together, method: .other))
            try app.touches.save(TestFactory.makeTouchEvent(personId: person.id, at: days(-3), notes: notes))
        }
        try add("Kate", notes: "Kate's coffee")
        try add("", notes: "Someone else's lunch")
        let url = try XCTUnwrap(app.exporter.exportJSON().first)
        defer { try? FileManager.default.removeItem(at: url) }
        try app.eraser.eraseAll()
        try await importFile(at: url)
        // "No name" goes, and Contacts gives Kate her full name.
        let nameless = try XCTUnwrap(app.people.fetchAll().first { $0.displayName == "No name" })
        try app.people.delete(id: nameless.id)
        var kate = try XCTUnwrap(app.people.fetchAll().first)
        kate.displayName = "Kate Smith"
        try app.people.save(kate)

        try await importFile(at: url)

        let kateNow = try XCTUnwrap(app.people.fetch(id: kate.id))
        XCTAssertEqual(kateNow.displayName, "Kate Smith")
        for person in app.people.fetchAll() {
            let notes = Set(app.touches.fetchAll(for: person.id).compactMap(\.notes))
            XCTAssertLessThanOrEqual(notes.count, 1, "two people's history on \(person.displayName)")
        }
        XCTAssertEqual(app.touches.fetchAll(for: kate.id).compactMap(\.notes), ["Kate's coffee"])
    }

    /// The same for two people without a name: a backup that holds one of them
    /// must not put them on the other.
    func testImport_oneNamelessPerson_neverLandsOnTheOther() async throws {
        let together = days(-20)
        func add(notes: String) throws -> Person {
            var person = TestFactory.makePerson(name: "", cadenceId: cadence.id)
            person.createdAt = together
            try app.people.save(person)
            try app.touches.save(TestFactory.makeTouchEvent(personId: person.id, at: together, method: .other))
            try app.touches.save(TestFactory.makeTouchEvent(personId: person.id, at: days(-3), notes: notes))
            return person
        }
        func export(as name: String) throws -> URL {
            let url = try XCTUnwrap(app.exporter.exportJSON().first)
            let copy = url.deletingLastPathComponent().appendingPathComponent("\(name)-\(UUID().uuidString).json")
            try FileManager.default.moveItem(at: url, to: copy)
            addTeardownBlock { try? FileManager.default.removeItem(at: copy) }
            return copy
        }
        let first = try add(notes: "Coffee")
        let onlyFirst = try export(as: "first")
        try app.people.delete(id: first.id)
        _ = try add(notes: "Lunch")
        let onlySecond = try export(as: "second")
        try app.eraser.eraseAll()

        try await importFile(at: onlyFirst)
        try await importFile(at: onlySecond)

        let histories = app.people.fetchAll().map { app.touches.fetchAll(for: $0.id).compactMap(\.notes) }
        XCTAssertEqual(Set(histories), [["Coffee"], ["Lunch"]])
        XCTAssertEqual(histories.count, 2)
    }

    // MARK: - People already in the app

    /// The card had no name at the export and has one now.
    func testImport_fileWithoutAName_keepsTheNameInTheApp() async throws {
        let stored = try saveBarePerson()

        try await importPerson(id: stored.id, [
            "displayName": "",
            "touchEvents": [["id": UUID().uuidString, "at": text(days(-3)), "method": "Call"]]
        ])

        let after = try XCTUnwrap(app.people.fetch(id: stored.id))
        XCTAssertEqual(after.displayName, "Sample Person")
        XCTAssertEqual(after.initials, "SP")
        XCTAssertEqual(app.touches.fetchAll(for: stored.id).count, 1)
    }

    func testImport_olderFile_clearsNothing() async throws {
        var stored = fullPerson()
        stored.cadenceId = try starterCadence().id
        stored.groupIds = []
        stored.isPaused = false
        try app.people.save(stored)

        try await importPerson(id: stored.id, [:])

        var after = try XCTUnwrap(app.people.fetch(id: stored.id))
        after.modifiedAt = stored.modifiedAt
        XCTAssertEqual(after, stored)
    }

    func testImport_fillsWhatIsEmpty() async throws {
        let stored = try saveBarePerson()

        try await importPerson(id: stored.id, [
            "nickname": "Sam", "nextTouchNotes": "Ask about the new place",
            "snoozedUntil": text(days(9)), "customDueDate": text(days(12)),
            "customBreachTime": #"{"hour":7,"minute":45}"#, "notificationsMuted": true, "preferredMessenger": "signal"
        ])

        let after = try XCTUnwrap(app.people.fetch(id: stored.id))
        XCTAssertEqual(after.nickname, "Sam")
        XCTAssertEqual(after.nextTouchNotes, "Ask about the new place")
        XCTAssertEqual(after.snoozedUntil, days(9))
        XCTAssertEqual(after.customDueDate, days(12))
        XCTAssertEqual(after.customBreachTime, LocalTime(hour: 7, minute: 45))
        XCTAssertTrue(after.notificationsMuted)
        XCTAssertEqual(after.preferredMessenger, .signal)
    }

    func testImport_doesNotReplaceWhatIsThere() async throws {
        var stored = try saveBarePerson()
        stored.nickname = "Sammy"
        stored.nextTouchNotes = "Written after the export"
        stored.snoozedUntil = days(2)
        stored.customDueDate = days(4)
        stored.customBreachTime = LocalTime(hour: 20, minute: 0)
        stored.preferredMessenger = .whatsapp
        stored.notificationsMuted = true
        try app.people.save(stored)

        try await importPerson(id: stored.id, [
            "nickname": "Sam", "nextTouchNotes": "Older note",
            "snoozedUntil": text(days(9)), "customDueDate": text(days(12)),
            "customBreachTime": #"{"hour":7,"minute":45}"#, "notificationsMuted": false, "preferredMessenger": "signal"
        ])

        var after = try XCTUnwrap(app.people.fetch(id: stored.id))
        after.modifiedAt = stored.modifiedAt
        XCTAssertEqual(after, stored)
    }

    func testImport_newerConnectionInTheApp_winsOverTheFile() async throws {
        var stored = try saveBarePerson(lastTouchAt: days(-1))
        stored.lastTouchMethod = .irl
        stored.lastTouchNotes = "Lunch"
        try app.people.save(stored)

        try await importPerson(id: stored.id, [
            "lastTouchAt": text(days(-30)), "snoozedUntil": text(days(9)), "customDueDate": text(days(-2)),
            "touchEvents": [["id": UUID().uuidString, "at": text(days(-30)), "method": "Call"]]
        ])

        let after = try XCTUnwrap(app.people.fetch(id: stored.id))
        XCTAssertEqual(after.lastTouchAt, days(-1))
        XCTAssertEqual(after.lastTouchMethod, .irl)
        XCTAssertEqual(after.lastTouchNotes, "Lunch")
        // Logging a connection ends a snooze and a custom due date, so the
        // ones from before it must not come back.
        XCTAssertNil(after.snoozedUntil)
        XCTAssertNil(after.customDueDate)
        XCTAssertEqual(app.touches.fetchAll(for: stored.id).count, 1, "The older connection joins the history")
    }

    /// The file stores whole seconds and the app doesn't, so the same
    /// connection must not count as a newer one.
    func testImport_sameConnection_stillFillsSnoozeAndDueDate() async throws {
        let stored = try saveBarePerson(lastTouchAt: days(-3).addingTimeInterval(0.5))

        try await importPerson(id: stored.id, [
            "lastTouchAt": text(days(-3)), "snoozedUntil": text(days(9)), "customDueDate": text(days(12))
        ])

        let after = try XCTUnwrap(app.people.fetch(id: stored.id))
        XCTAssertEqual(after.lastTouchAt, stored.lastTouchAt)
        XCTAssertEqual(after.snoozedUntil, days(9))
        XCTAssertEqual(after.customDueDate, days(12))
    }

    func testImport_newerConnectionInTheFile_bringsItsMethodAndNote() async throws {
        var stored = try saveBarePerson(lastTouchAt: days(-30))
        stored.lastTouchMethod = .irl
        stored.lastTouchNotes = "Lunch"
        try app.people.save(stored)

        try await importPerson(id: stored.id, [
            "lastTouchAt": text(days(-1)),
            "touchEvents": [
                ["id": UUID().uuidString, "at": text(days(-1)), "method": "Call", "notes": "Caught up"]
            ]
        ])

        let after = try XCTUnwrap(app.people.fetch(id: stored.id))
        XCTAssertEqual(after.lastTouchAt, days(-1))
        XCTAssertEqual(after.lastTouchMethod, .call)
        XCTAssertEqual(after.lastTouchNotes, "Caught up")
    }

    /// After an erase, onboarding adds people again before the import runs, on
    /// the default frequency and with their clock started that day.
    func testImport_movesSomeoneToTheirOldFrequency_withItsStartDate() async throws {
        var original = fullPerson()
        original.lastTouchAt = nil
        original.customDueDate = nil
        original.cadenceAddedAt = days(-8)
        try app.people.save(original)

        try await exportEraseImport { _ = try saveBarePerson() }

        let after = try XCTUnwrap(app.people.fetchAll().first)
        let moved = try XCTUnwrap(app.cadences.fetchAll().first { $0.name == cadence.name })
        XCTAssertEqual(app.people.fetchAll().count, 1, "Matched by name, not added twice")
        XCTAssertEqual(after.cadenceId, moved.id)
        XCTAssertEqual(after.cadenceAddedAt, days(-8))
    }

    /// The same, for someone onboarding puts back on the frequency they had.
    func testImport_someoneBackOnTheirOldFrequency_keepsTheirStartDate() async throws {
        var original = fullPerson()
        original.cadenceId = try starterCadence().id
        original.lastTouchAt = nil
        original.cadenceAddedAt = days(-5)
        try app.people.save(original)

        try await exportEraseImport { _ = try saveBarePerson() }

        let after = try XCTUnwrap(app.people.fetchAll().first)
        XCTAssertEqual(after.cadenceId, try starterCadence().id)
        XCTAssertEqual(after.cadenceAddedAt, days(-5))
    }

    /// What an import before #566 left: the later of two texts. Importing the
    /// file again brings back the other one, not a copy of the one that's there.
    func testImport_oneOfTwoOnADayIsHere_bringsTheOther() async throws {
        let stored = try saveBarePerson()
        let morning = Calendar.current.startOfDay(for: days(-2)).addingTimeInterval(9 * 3_600)
        let evening = morning.addingTimeInterval(10 * 3_600)
        try app.touches.save(
            TestFactory.makeTouchEvent(personId: stored.id, at: evening.addingTimeInterval(0.5), method: .text)
        )

        try await importPerson(id: stored.id, ["touchEvents": [
            ["id": UUID().uuidString, "at": text(evening), "method": "Text"],
            ["id": UUID().uuidString, "at": text(morning), "method": "Text"]
        ]])

        XCTAssertEqual(app.touches.fetchAll(for: stored.id).map(\.at), [evening.addingTimeInterval(0.5), morning])
    }

    /// Two texts on one day, then a note and another method added here. The file
    /// still has both as they were; a note only the file has does come in.
    func testImport_connectionsEditedSinceTheExport_areNotCopied() async throws {
        let stored = try saveBarePerson()
        let morning = Calendar.current.startOfDay(for: days(-2)).addingTimeInterval(9 * 3_600)
        let noon = morning.addingTimeInterval(3 * 3_600)
        let evening = morning.addingTimeInterval(10 * 3_600)
        var noted = TestFactory.makeTouchEvent(personId: stored.id, at: morning, method: .text, notes: "Lunch plans")
        var changed = TestFactory.makeTouchEvent(personId: stored.id, at: noon, method: .call)
        noted.modifiedAt = days(-1)
        changed.modifiedAt = days(-1)
        try app.touches.batchSave([
            noted, changed, TestFactory.makeTouchEvent(personId: stored.id, at: evening, method: .text)
        ])
        func inFile(_ at: Date, note: String? = nil) -> [String: Any] {
            var event: [String: Any] = ["id": UUID().uuidString, "at": text(at), "method": "Text"]
            event["notes"] = note
            return event
        }

        try await importPerson(id: stored.id, ["touchEvents": [inFile(morning), inFile(noon), inFile(evening)]])
        XCTAssertEqual(app.touches.fetchAll(for: stored.id).count, 3, "Nothing new")

        try await importPerson(id: stored.id, ["touchEvents": [inFile(evening, note: "Only in the file")]])
        XCTAssertEqual(
            app.touches.fetchAll(for: stored.id).compactMap(\.notes).sorted(), ["Lunch plans", "Only in the file"]
        )
    }

    /// A shortcut can log two connections for the same moment. The one here was
    /// never edited, so the file's isn't an older version of it.
    func testImport_anotherConnectionAtTheSameMoment_comesIn() async throws {
        let stored = try saveBarePerson()
        let midnight = Calendar.current.startOfDay(for: days(-2))
        try app.touches.save(TestFactory.makeTouchEvent(personId: stored.id, at: midnight, method: .call))

        let event = ["id": UUID().uuidString, "at": text(midnight), "method": "Text"]
        try await importPerson(id: stored.id, ["touchEvents": [event]])

        XCTAssertEqual(Set(app.touches.fetchAll(for: stored.id).map(\.method)), [.call, .text])
    }

    // MARK: - The file

    /// The oldest exports: a bare list of people, with the names from before #241.
    func testImport_oldestFormat_bringsBothConnectionsOfOneDay() async throws {
        let morning = Calendar.current.startOfDay(for: days(-2)).addingTimeInterval(9 * 3_600)
        let stamp = text(days(-90))
        let file: [[String: Any]] = [[
            "id": UUID().uuidString, "displayName": "Sample Person", "groupId": UUID().uuidString,
            "groupName": "Weekly", "tagIds": [String](), "tagNames": [String](), "isPaused": false,
            "createdAt": stamp, "modifiedAt": stamp,
            "touchEvents": [
                ["id": UUID().uuidString, "at": text(morning.addingTimeInterval(3_600)), "method": "Text"],
                ["id": UUID().uuidString, "at": text(morning), "method": "Text"]
            ]
        ]]
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("oldest-\(UUID().uuidString).json")
        try JSONSerialization.data(withJSONObject: file).write(to: url)
        defer { try? FileManager.default.removeItem(at: url) }

        try await importFile(at: url)

        let person = try XCTUnwrap(app.people.fetchAll().first)
        XCTAssertEqual(person.displayName, "Sample Person")
        XCTAssertEqual(app.touches.fetchAll(for: person.id).count, 2)
    }

    func testImport_unusableValues_areIgnored() async throws {
        try await importPerson(id: UUID(), [
            "customBreachTime": #"{"hour":99,"minute":-1}"#, "preferredMessenger": "Pigeon", "snoozedUntil": "soon",
            "touchEvents": [
                ["id": UUID().uuidString, "at": text(days(-1)), "method": "Call", "timeOfDay": "Brunch"]
            ]
        ])

        let person = try XCTUnwrap(app.people.fetchAll().first)
        XCTAssertNil(person.customBreachTime)
        XCTAssertNil(person.preferredMessenger)
        XCTAssertNil(person.snoozedUntil)
        let event = try XCTUnwrap(app.touches.fetchAll(for: person.id).first)
        XCTAssertEqual(event.method, .call)
        XCTAssertNil(event.timeOfDay)
    }

    func testImport_timeOfDayOfTheWrongType_keepsTheHistory() async throws {
        try await importPerson(id: UUID(), [
            "touchEvents": [
                ["id": UUID().uuidString, "at": text(days(-1)), "method": "Call", "timeOfDay": 5],
                ["id": UUID().uuidString, "at": text(days(-4)), "method": "Text", "timeOfDay": "Morning"]
            ]
        ])

        let person = try XCTUnwrap(app.people.fetchAll().first)
        XCTAssertEqual(app.touches.fetchAll(for: person.id).map(\.timeOfDay), [nil, .morning])
    }

    /// Keys are written into people's backups (I60), and phone numbers, emails
    /// and the Contacts identifier never are (I21, I34).
    func testExport_keysAndVersion() throws {
        try saveWithHistory(fullPerson())
        let url = try XCTUnwrap(app.exporter.exportJSON().first)
        defer { try? FileManager.default.removeItem(at: url) }

        let file = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
        let person = try XCTUnwrap((file["people"] as? [[String: Any]])?.first)
        let event = try XCTUnwrap((person["touchEvents"] as? [[String: Any]])?.first)

        XCTAssertEqual(file["version"] as? Int, 3)
        XCTAssertEqual(Set(person.keys), [
            "id", "displayName", "nickname", "cadenceId", "cadenceName", "cadenceAddedAt", "groupIds", "groupNames",
            "lastTouchAt", "nextTouchNotes", "isPaused", "snoozedUntil", "customDueDate", "customBreachTime",
            "notificationsMuted", "preferredMessenger", "birthday", "birthdayNotificationsEnabled",
            "createdAt", "modifiedAt", "touchEvents"
        ])
        XCTAssertEqual(Set(event.keys), ["id", "at", "method", "notes", "timeOfDay"])
    }

    // MARK: - A file that cannot be written

    /// A folder where the history file goes makes that write fail (#575).
    func testCSVExport_leavesNoFileWhenOneCannotBeWritten() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("export-\(UUID().uuidString)")
        addTeardownBlock { try? FileManager.default.removeItem(at: folder) }
        // File names carry the time to the second.
        let timestamps = ISO8601DateFormatter()
        for second in 0..<30 {
            let name = "keepintouch-history-\(timestamps.string(from: Date(timeIntervalSinceNow: Double(second)))).csv"
            try FileManager.default.createDirectory(
                at: folder.appendingPathComponent(name), withIntermediateDirectories: true
            )
        }
        var exporter = app.exporter
        exporter.folder = folder

        XCTAssertTrue(exporter.exportCSV().isEmpty)

        let left = try FileManager.default.contentsOfDirectory(atPath: folder.path)
        XCTAssertEqual(left.filter { $0.contains("contacts") }, [])
    }
}
